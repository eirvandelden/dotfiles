# Gate for merging a campaign pull request. The consent guard calls it for every `ship` and
# `gh pr merge` in a command. A campaign branch (Campaign::Ledger.campaign_branch?) merges only
# through `ship --approved-head <sha40>`, and that head must appear in an option Etienne ticked in
# an AskUserQuestion of this session: a tool_result without is_error, matched to its tool_use by id,
# whose structured answer holds the exact option label "Merge <owner>/<repo>#<n>@<sha12>". Worker
# reports, `!` output, summaries, question text and "Other" text never count.
require "json"
require "open3"
require_relative "../skills/campaign/scripts/ledger"

module MergeApproval
  SHA = /\A\h{40}\z/
  OPERATOR_END = /(?:;|&&|\|\||\||&)\z/
  # Words that run the next word as a command; the consent guard uses the same list.
  COMMAND_PREFIXES = %w[env exec nice nohup sudo time timeout].freeze
  DURATION = /\A\d+(?:\.\d+)?[smhd]?\z/
  INTERPRETERS = %w[ruby bash sh zsh].freeze
  CD = /\A\(?(?:cd|pushd)\z/

  module_function

  # directory is where the command starts; each ship runs in the directory of the `cd` before it.
  #: (Array[String] words, String? transcript_path, ?directory: String) -> String?
  def reason(words, transcript_path, directory: Dir.pwd)
    ship_windows(words).filter_map { |index, window| ship_reason(window, transcript_path, directory_at(words, index, directory)) }.first ||
      merge_reason(words, directory_at(words, words.size, directory))
  end

  # Each ship call, as its index and the words after it up to the next shell operator.
  #: (Array[String] words) -> Array[[Integer, Array[String]]]
  def ship_windows(words)
    words.each_index.filter_map do |index|
      next unless ship_call?(words, index)

      [ index, words.drop(index + 1).slice_after { |word| word.match?(OPERATOR_END) }.first.to_a.map { |word| word.sub(OPERATOR_END, "") }.reject(&:empty?) ]
    end
  end

  # The directory after every `cd` or `pushd` target before the word at index.
  #: (Array[String] words, Integer index, String directory) -> String
  def directory_at(words, index, directory)
    targets = words.take(index).each_cons(2).filter_map { |word, target| target.sub(OPERATOR_END, "") if word.match?(CD) }
    targets.reject(&:empty?).reduce(directory) { |current, target| File.expand_path(target, current) }
  end

  # `ship` or a path that ends in /ship, in command position or as the script of an interpreter
  # such as `ruby` or `bash`. A path that cat, git diff or rubocop only names is no call.
  #: (Array[String] words, Integer index) -> bool
  def ship_call?(words, index)
    word = words[index]
    (word == "ship" || word.end_with?("/ship")) && (command_position?(words, index) || interpreter_script?(words, index))
  end

  # The word before, past any flags such as `-W0`, is an interpreter.
  #: (Array[String] words, Integer index) -> bool
  def interpreter_script?(words, index)
    previous = words.take(index).reverse.drop_while { |word| word.start_with?("-") }.first
    !!previous && INTERPRETERS.include?(File.basename(previous))
  end
  private_class_method :directory_at, :ship_call?, :interpreter_script?

  # Every word of the command before index is a prefix such as `sudo -u root` or `timeout 60`.
  #: (Array[String] words, Integer index) -> bool
  def command_position?(words, index)
    before = words.take(index).reverse.take_while { |word| !word.match?(OPERATOR_END) }.reverse
    before.each_with_index.all? { |word, position| prefix_word?(word, position.zero? ? nil : before[position - 1]) }
  end

  # A prefix command, an assignment, a flag, a duration, or the value after a flag.
  #: (String word, String? previous) -> bool
  def prefix_word?(word, previous)
    return true if COMMAND_PREFIXES.include?(word) || word == "command" || word.include?("=")

    !previous.nil? && (word.start_with?("-") || word.match?(DURATION) || previous.start_with?("-"))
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
end
