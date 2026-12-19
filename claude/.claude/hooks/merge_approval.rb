# Gate for merging a campaign pull request. The consent guard calls it for every `ship` and
# `gh pr merge` in a command. A campaign branch (Campaign::Ledger.campaign_branch?) merges only
# through `ship --approved-head <sha40>`, and that head must appear in an option Etienne ticked in
# an AskUserQuestion of this session: a tool_result without is_error, matched to its tool_use by id,
# whose structured answer holds the exact option label "Merge <owner>/<repo>#<n>@<sha12>". Worker
# reports, `!` output, summaries, question text and "Other" text never count.
require "json"
require "open3"
require "shellwords"
require_relative "../skills/campaign/scripts/ledger"

module MergeApproval
  SHA = /\A\h{40}\z/
  # Words that run the next word as a command; the consent guard uses the same list.
  COMMAND_PREFIXES = %w[env exec nice nohup sudo time timeout].freeze
  DURATION = /\A\d+(?:\.\d+)?[smhd]?\z/
  # Words that start a new command; the consent guard uses the same two lists.
  SHELL_KEYWORDS = %w[! { do elif else if then until while].freeze
  SEPARATORS = %w[; & | ( ) `].freeze
  COMMAND_ENDS = (SEPARATORS + SHELL_KEYWORDS + %w[} fi done for case esac]).freeze
  # Split out of a word without whitespace: ( ) ` anywhere, so `$(ship` ends a command, and
  # ; & | { } only at its edges, so `x;` does but quoted `a|ship` does not.
  SUBSTITUTION = /([()`])/
  EDGE = /\A([;&|{}]*)(.*?)([;&|{}]*)\z/m
  # Shells whose -c script the gate opens; the consent guard uses the same list.
  SHELLS = %w[sh bash zsh dash ksh].freeze
  ENV_ASSIGNMENT = /\A\w+=/
  SCRIPT_FLAG = /\A-[A-Za-z]*c[A-Za-z]*\z/
  # Commands that only read a file they name. git stays out: an alias can run a shell.
  # less is out too: LESSOPEN='|cmd' less x runs a command.
  READ_ONLY = %w[cat head tail grep rg wc ls file stat diff rubocop shellcheck echo printf].freeze
  CD = /\A(?:cd|pushd)\z/

  module_function

  # directory is where the command starts; each ship runs in the directory of the `cd` before it.
  #: (Array[String] words, String? transcript_path, ?directory: String) -> String?
  def reason(words, transcript_path, directory: Dir.pwd)
    words = tokens(opened(words))
    windows(words).filter_map { |index, window| ship_reason(window, transcript_path, directory_at(words, index, directory)) }.first ||
      merge_reason(words, directory_at(words, words.size, directory))
  end

  # Each ship call, as its index in the words, with every nested shell script opened and split at
  # every command boundary, and the rest of its command. Fails closed: every `ship` or path that
  # ends in /ship counts, unless its command is read-only, such as `cat` or `grep`. A quoted word
  # with whitespace never runs as a command, so it never counts.
  #: (Array[String] words) -> Array[[Integer, Array[String]]]
  def ship_windows(words) = windows(tokens(opened(words)))

  #: (Array[String] words) -> Array[[Integer, Array[String]]]
  def windows(words)
    commands(words).flat_map do |command|
      next [] if READ_ONLY.include?(command_word(command.map(&:first)))

      command.each_with_index.filter_map do |(word, index), position|
        [ index, command.drop(position + 1).map(&:first) ] if ship_word?(word)
      end
    end
  end

  #: (String word) -> bool
  def ship_word?(word)
    (word == "ship" || word.end_with?("/ship")) && !word.match?(/\s/)
  end

  # The words, then the words of each `sh -c` script and of each assignment's value, such as
  # LESSOPEN='|cmd', which the command may run: each as a command of its own.
  #: (Array[String] words) -> Array[String]
  def opened(words)
    words + words.each_with_index.flat_map { |word, index| nested_script(word, words.drop(index + 1)) }
  end

  #: (String word, Array[String] rest) -> Array[String]
  def nested_script(word, rest)
    script = word.sub(ENV_ASSIGNMENT, "") if word.match?(ENV_ASSIGNMENT)
    script ||= shell_script(word, rest)
    script ? [ ";", *opened(script_words(script)) ] : []
  end

  #: (String word, Array[String] rest) -> String?
  def shell_script(word, rest)
    return unless SHELLS.include?(File.basename(word))

    flag = rest.index { |argument| argument.match?(SCRIPT_FLAG) }
    rest[flag + 1] if flag
  end

  # A script's words with every operator a word of its own, quoted or not: inside a nested script
  # the gate fails closed.
  #: (String script) -> Array[String]
  def script_words(script)
    spaced = script.gsub(/(&&|\|\||[;&|\n])/) { " #{Regexp.last_match(1).tr("\n", ";")} " }
    Shellwords.split(spaced)
  rescue ArgumentError
    spaced.split
  end

  #: (Array[String] words) -> Array[String]
  def tokens(words)
    words.flat_map { |word| word.match?(/\s/) ? [ word ] : split_word(word) }
  end

  #: (String word) -> Array[String]
  def split_word(word)
    word.split(SUBSTITUTION).reject(&:empty?).flat_map do |piece|
      leading, middle, trailing = piece.match(EDGE).captures
      [ *leading.chars, middle, *trailing.chars ].reject(&:empty?)
    end
  end

  # The commands, each as its words with their index, without the words that end or start one.
  #: (Array[String] words) -> Array[Array[[String, Integer]]]
  def commands(words)
    words.each_with_index.chunk { |word, _index| COMMAND_ENDS.include?(word) ? :_separator : true }.map(&:last)
  end

  # The first word after leading assignments and prefixes such as `sudo -u root` or `timeout 60`.
  #: (Array[String] command) -> String?
  def command_word(command)
    index = 0
    index += 1 while index < command.size && prefix_word?(command[index], index.zero? ? nil : command[index - 1])
    command[index]
  end

  # A prefix command, an assignment, a flag, a duration, or the value after a flag.
  #: (String word, String? previous) -> bool
  def prefix_word?(word, previous)
    return true if COMMAND_PREFIXES.include?(word) || word == "command" || word.include?("=")

    !previous.nil? && (word.start_with?("-") || word.match?(DURATION) || previous.start_with?("-"))
  end

  # The directory after every `cd` or `pushd` target before the word at index.
  #: (Array[String] words, Integer index, String directory) -> String
  def directory_at(words, index, directory)
    targets = words.take(index).each_cons(2).filter_map { |word, target| target if word.match?(CD) && !COMMAND_ENDS.include?(target) }
    targets.reduce(directory) { |current, target| File.expand_path(target, current) }
  end

  #: (Array[String] window, String? transcript_path, String directory) -> String?
  def ship_reason(window, transcript_path, directory)
    return "--approved-head=<sha> is refused: write --approved-head <sha40> as two words." if window.any? { |word| word.start_with?("--approved-head=") }

    index = window.index("--approved-head")
    return plain_ship_reason(directory) unless index

    head = window[index + 1].to_s
    return "--approved-head needs a whole 40-hex head." unless head.match?(SHA)

    ticked_reason(head, transcript_path, directory)
  end

  #: (String directory) -> String?
  def plain_ship_reason(directory)
    return unless campaign?(directory)

    "this branch belongs to a campaign: it merges only with ship --approved-head <sha40>, after Etienne ticked it."
  end

  #: (Array[String] words, String directory) -> String?
  def merge_reason(words, directory)
    return unless words.each_cons(2).include?([ "pr", "merge" ]) && words.any? { |word| word.match?(%r{(?:\A|/)gh\z}) }
    return unless campaign?(directory) || named_campaign_branch?(words, directory)

    "a campaign branch merges only through ship --approved-head <sha40>, never gh pr merge."
  end

  #: (Array[String] words, String directory) -> bool
  def named_campaign_branch?(words, directory)
    origin = git(directory, "remote", "get-url", "origin")
    origin ? words.any? { |word| Campaign::Ledger.campaign_branch?(origin, word) } : false
  end

  #: (String directory) -> bool
  def campaign?(directory)
    origin = git(directory, "remote", "get-url", "origin")
    branch = git(directory, "rev-parse", "--abbrev-ref", "HEAD")
    !!(origin && branch && Campaign::Ledger.campaign_branch?(origin, branch))
  end

  #: (String head, String? transcript_path, String directory) -> String?
  def ticked_reason(head, transcript_path, directory)
    return "no transcript: only an AskUserQuestion tick in a Claude session approves a merge." unless transcript_path && File.file?(transcript_path)

    label = label_for(head, directory)
    return "cannot read the repository, branch or pull request for #{head[0, 12]}." unless label

    ticked_labels(transcript_path).include?(label) ? nil : "no ticked option \"#{label}\" in this session: ask Etienne with AskUserQuestion."
  rescue SystemCallError, JSON::ParserError
    "the transcript cannot be read."
  end

  #: (String head, String directory) -> String?
  def label_for(head, directory)
    origin = git(directory, "remote", "get-url", "origin")
    branch = git(directory, "rev-parse", "--abbrev-ref", "HEAD")
    match = origin&.match(Campaign::Ledger::ORIGIN)
    number = branch && pull_number(directory, branch)
    "Merge #{match[1]}/#{match[2]}##{number}@#{head[0, 12]}" if match && number
  end

  #: (String directory, String branch) -> String?
  def pull_number(directory, branch)
    stdout, _error, status = Open3.capture3("gh", "pr", "list", "--head", branch, "--state", "open", "--json", "number", chdir: directory)
    JSON.parse(stdout).first&.fetch("number")&.to_s if status.success?
  rescue SystemCallError, JSON::ParserError
    nil
  end

  # The exact option labels Etienne ticked, from structured answers only.
  #: (String path) -> Array[String]
  def ticked_labels(path)
    asked = {}
    File.foreach(path).flat_map do |line|
      entry_labels(parse(line), asked)
    end
  end

  #: (Hash[String, untyped]? entry, Hash[String, untyped] asked) -> Array[String]
  def entry_labels(entry, asked)
    blocks = entry&.dig("message", "content")
    return [] unless blocks.is_a?(Array)

    blocks.each { |block| asked[block["id"]] = block.dig("input", "questions") if ask_use?(block) }
    blocks.flat_map { |block| answered(block, entry["toolUseResult"], asked) }
  end

  #: (String line) -> Hash[String, untyped]?
  def parse(line)
    JSON.parse(line)
  rescue JSON::ParserError
    nil
  end

  #: (untyped block) -> bool
  def ask_use?(block)
    block.is_a?(Hash) && block["type"] == "tool_use" && block["name"] == "AskUserQuestion"
  end

  #: (untyped block, untyped result, Hash[String, untyped] asked) -> Array[String]
  def answered(block, result, asked)
    return [] unless block.is_a?(Hash) && block["type"] == "tool_result" && !block["is_error"]

    questions = asked[block["tool_use_id"]]
    return [] unless questions && result.is_a?(Hash) && result["answers"].is_a?(Hash)

    questions.flat_map { |question| ticked(question, result["answers"][question["question"]]) }
  end

  #: (Hash[String, untyped] question, String? answer) -> Array[String]
  def ticked(question, answer)
    labels = question["options"].map { |option| option["label"] }
    answer.to_s.split(", ").select { |value| labels.include?(value) }
  end

  #: (String directory, *String arguments) -> String?
  def git(directory, *arguments)
    stdout, _error, status = Open3.capture3("git", "-C", directory, *arguments)
    stdout.strip if status.success?
  rescue SystemCallError
    nil
  end

  private_class_method :windows, :ship_word?, :opened, :nested_script, :shell_script, :script_words, :split_word, :tokens, :commands, :command_word, :prefix_word?, :directory_at, :ship_reason, :plain_ship_reason,
                       :merge_reason, :named_campaign_branch?, :campaign?, :ticked_reason, :label_for, :pull_number,
                       :ticked_labels, :entry_labels, :parse, :ask_use?, :answered, :ticked, :git
end
