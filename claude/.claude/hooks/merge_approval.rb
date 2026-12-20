# Gate for merging a campaign pull request. The consent guard calls it with every raw command. A
# campaign branch (Campaign::Ledger.campaign_branch?) merges only through one exact command:
#
#   [cd <path> && ]<path>/ship --approved-head <sha40>
#
# and that head must appear in an option Etienne ticked in an AskUserQuestion of this session: a
# tool_result without is_error, matched to its tool_use by id, whose structured answer holds the exact
# option label "Merge <owner>/<repo>#<n>@<sha12>". Worker reports, `!` output, summaries, question
# text and "Other" text never count. The deliver form `[cd <path> && ][<path>/]ship --no-merge`
# always passes. The gate parses no shell: any other command that names ship, gh pr merge or a gh
# api merge is refused when a directory it may run in is on a campaign branch.
require "json"
require "open3"
require_relative "../skills/campaign/scripts/ledger"

module MergeApproval
  PATH = %r{[A-Za-z0-9_./~-]+}
  EXACT = %r{\A(?:cd (#{PATH}) && )?#{PATH}/ship --approved-head ([0-9a-f]{40})\z}
  # The deliver form: ship refuses --approved-head with --no-merge and never merges with it.
  NO_MERGE = %r{\A(?:cd #{PATH} && )?(?:#{PATH}/)?ship --no-merge\z}
  SHIP_WORD = /(?<![A-Za-z0-9_-])ship(?![A-Za-z0-9_-])/
  GH_MERGE = /\bgh\s+pr\s+merge\b/
  GH_API = /\bgh\s+api\b/
  CD_TARGET = /(?<![A-Za-z0-9_-])(?:cd|pushd)(?:[ \t]+([^\s;&|()]+))?/
  PLAIN_PATH = /\A#{PATH}\z/
  # The repository a merge names, wherever it runs: gh pr merge -R/--repo, GH_REPO=, or any merge API path.
  REPO_FLAG = %r{(?:(?<![A-Za-z0-9_-])(?:-R|--repo)(?:=|\s+)|(?<![A-Za-z0-9_])GH_REPO=)["']?(?:[^\s"'/]+/)??([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)(?![A-Za-z0-9_.-])}
  API_MERGE = %r{repos/([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)/pulls/\d+/merge}
  # A pull request or repository URL, which gh pr merge and -R/--repo also take.
  GITHUB_URL = %r{github\.com/([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?)(?:\.git)?(?![A-Za-z0-9_.-])}i
  REFUSAL = "a campaign branch merges only through the exact command " \
            "`[cd <path> && ]<path>/ship --approved-head <sha40>`, after Etienne ticked that head. " \
            "Its deliver step runs only the exact command `[cd <path> && ][<path>/]ship --no-merge`, " \
            "alone, with nothing added.".freeze

  module_function

  # command is the raw command; directory is where it starts.
  #: (String command, String? transcript_path, ?directory: String) -> String?
  def reason(command, transcript_path, directory: Dir.pwd)
    return if command.strip.match?(NO_MERGE)

    exact = command.strip.match(EXACT)
    return exact_reason(exact, transcript_path, directory) if exact

    named_reason(command) || (other_reason(command, directory) if merge_text?(command))
  end

  # A merge that names a repository with an open entry in any campaign ledger, case ignored.
  #: (String command) -> String?
  def named_reason(command)
    named = command.scan(API_MERGE).flatten
    named += (command.scan(REPO_FLAG) + command.scan(GITHUB_URL) + inherited_repository).flatten if gh_merge?(command)
    open = named.empty? ? [] : open_campaign_repositories
    name = named.find { |repository| open.nil? || open.include?(repository.downcase.delete_suffix(".git")) }
    "#{name} has an open campaign entry: #{REFUSAL}" if name
  end

  # Every repository with an entry that is neither merged nor dropped, downcased; nil when a ledger
  # cannot be read, so the gate fails closed.
  #: -> Array[String]?
  def open_campaign_repositories
    Dir.glob(File.join(Campaign::Ledger.default_root, "*", "ledger.json")).flat_map do |file|
      JSON.parse(File.read(file))["entries"].reject { |entry| Campaign::Ledger::CLOSED.include?(entry["status"].to_sym) }
                                            .map { |entry| entry["name"].downcase }
    end
  rescue JSON::ParserError, SystemCallError, TypeError, NoMethodError
    nil
  end

  #: (MatchData exact, String? transcript_path, String directory) -> String?
  def exact_reason(exact, transcript_path, directory)
    target = exact[1] ? expand(exact[1], directory) : directory
    ticked_reason(exact[2], transcript_path, target) if campaign?(target)
  end

  #: (String command) -> bool
  def merge_text?(command)
    command.match?(SHIP_WORD) || gh_merge?(command)
  end

  # The GH_REPO the session inherited, which gh uses when the command names no repository.
  #: -> Array[String]
  def inherited_repository
    ENV.fetch("GH_REPO", "").scan(%r{(?:[^/\s]+/)??([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)\z}).flatten
  end

  # gh pr merge, or a gh api call on a merge path.
  #: (String command) -> bool
  def gh_merge?(command)
    command.match?(GH_MERGE) || (command.match?(GH_API) && command.include?("/merge"))
  end

  #: (String command, String directory) -> String?
  def other_reason(command, directory)
    targets = command.scan(CD_TARGET).map { |(target)| target || "~" }
    unresolved = targets.reject { |target| target.match?(PLAIN_PATH) }
    return unresolved_reason(unresolved.first) if unresolved.any? && campaign_exists?

    directories(targets, directory).any? { |path| campaign?(path) || names_campaign_branch?(command, path) } ? REFUSAL : nil
  end

  #: (String target) -> String
  def unresolved_reason(target)
    "cannot tell which directory `cd #{target}` names, and a campaign exists: write plain cd paths. #{REFUSAL}"
  end

  # The start directory, then each cd target, both after the targets before it and on its own.
  #: (Array[String] targets, String directory) -> Array[String]
  def directories(targets, directory)
    chained = targets.each_with_object([ directory ]) { |target, found| found << expand(target, found.last) }
    (chained + targets.map { |target| expand(target, directory) }).uniq
  end

  #: (String path, String directory) -> String
  def expand(path, directory)
    File.expand_path(path.sub(/\A~(?=\/|\z)/, Dir.home), directory)
  end

  #: -> bool
  def campaign_exists?
    Dir.glob(File.join(Campaign::Ledger.default_root, "*", "ledger.json")).any?
  end

  #: (String command, String directory) -> bool
  def names_campaign_branch?(command, directory)
    origin = git(directory, "remote", "get-url", "origin")
    origin ? command.split.any? { |word| Campaign::Ledger.campaign_branch?(origin, word) } : false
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

  private_class_method :exact_reason, :named_reason, :open_campaign_repositories, :merge_text?, :gh_merge?, :inherited_repository, :other_reason, :unresolved_reason, :directories, :expand,
                       :campaign_exists?, :names_campaign_branch?, :campaign?, :ticked_reason, :label_for, :pull_number,
                       :ticked_labels, :entry_labels, :parse, :ask_use?, :answered, :ticked, :git
end
