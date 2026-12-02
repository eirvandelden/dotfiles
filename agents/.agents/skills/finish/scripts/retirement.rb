require "json"
require "open3"
require "time"
$LOAD_PATH.unshift(File.expand_path("../../../../../git/.config/git/worktree-tools/lib", __dir__))
require "repository"
require "sweep"
require_relative "change_scope"

# One merged worktree that the finish step removes, with its branch and change space.
class Retirement
  class Refused < StandardError; end

  # The number of seconds in the environment variable name, or default. Raises Refused when it is not a number.
  #: (String name, String default) -> Float
  def self.seconds(name, default)
    value = ENV.fetch(name, default)
    Float(value)
  rescue ArgumentError
    raise Refused, "#{name} must be a number, got #{value.inspect}"
  end

  #: (worktree: String, ?notify: String?, ?delay: Float, ?wait: Float, ?scope: String?, ?caller_dir: String, ?repository: WorktreeTools::Repository, ?sweep: WorktreeTools::Sweep, ?detach: ^() -> void) -> void
  def initialize(worktree:, notify: nil, delay: Retirement.seconds("RETIRE_DELAY", "5"),
                 wait: Retirement.seconds("RETIRE_WAIT", "300"), scope: ChangeScope.current,
                 caller_dir: Dir.pwd, repository: WorktreeTools::Repository.new("retire", time_limit: 30),
                 sweep: WorktreeTools::Sweep.new("retire", time_limit: 30), detach: -> { Process.daemon(true) })
    @worktree = File.realpath(worktree)
    @notify = notify
    @delay = delay
    @wait = wait
    @scope = scope
    @caller_dir = File.realpath(caller_dir)
    @repository = repository
    @sweep = sweep
    @detach = detach
  end

  # Raises Refused when the change scope is not personal, Sweep#refusal names a reason or Sweep#write_blocker
  # names one (a read-only .git, as in the Codex sandbox). When the caller sits
  # inside the worktree: prints when it goes, detaches, logs started, runs `hc wait <caller> --timeout <wait>`
  # (herdr-app only, and only when the caller terminal runs an agent), sleeps the delay, retires it with
  # including_own under the repository lock and records the outcome. From outside the worktree it retires without including_own and prints the outcome.
  #: -> void
  def run
    raise Refused, "not a personal repository: the pull-hook sweep removes merged worktrees here" unless @scope == "personal"

    Dir.chdir(@repository.root)
    reason = @sweep.refusal(@worktree, default_branch: default_branch)
    raise Refused, reason if reason

    blocker = @sweep.write_blocker(@worktree)
    raise Refused, "#{blocker}; run retire outside the Codex sandbox" if blocker

    inside? ? retire_later : retire_now
  end

  private

  def retire_now
    outcome = @repository.exclusively(waiting_message: "retire: waiting for another sweep") { retire(false) }
    raise Refused, outcome if outcome

    puts("retire: removed #{name}")
  end

  def retire_later
    puts("retire: #{name} goes in #{@delay.to_i} s#{', once this agent stops working' if wait_for_agent?}")
    $stdout.flush
    @detach.call
    report.started(@worktree)
    wait_for_caller
    sleep(@delay)
    report.record(@worktree, @repository.exclusively { retire(true) })
  end

  def retire(including_own)
    @sweep.retire(@worktree, default_branch: default_branch, including_own: including_own)
  end

  def wait_for_caller
    Open3.capture2e(hc, "wait", ENV.fetch("HC_TERMINAL_ID"), "--timeout", @wait.ceil.to_s) if wait_for_agent?
  rescue SystemCallError
    nil
  end

  def wait_for_agent?
    terminal = ENV.fetch("HC_TERMINAL_ID", "")
    @wait_for_agent = !terminal.empty? && agent?(terminal) if @wait_for_agent.nil?
    @wait_for_agent
  end

  # hc wait returns only when the terminal stops working, so a shell would run to the full timeout. `hc get`
  # reports a status record only while an agent runs in the terminal.
  def agent?(terminal)
    output, status = Open3.capture2(hc, "get", terminal, "--json", err: File::NULL)
    status.success? && JSON.parse(output)["status"].is_a?(Hash)
  rescue JSON::ParserError, SystemCallError
    false
  end

  def hc
    ENV.fetch("HC_BIN", "hc")
  end

  def inside?
    @caller_dir == @worktree || @caller_dir.start_with?("#{@worktree}/")
  end

  def name
    File.basename(@worktree)
  end

  def default_branch
    @default_branch ||= @repository.default_branch
  end

  def report
    @report ||= RetireReport.new(log: File.join(@repository.common_dir, "finish-retire.log"), notify: @notify)
  end
end

# The late outcome of one retirement: one retire log line and, with a notify terminal, one hc send on a refusal.
class RetireReport
  #: (log: String, ?notify: String?) -> void
  def initialize(log:, notify: nil)
    @log = log
    @notify = notify
  end

  # Appends "<time> <worktree> started". Never raises.
  #: (String worktree) -> void
  def started(worktree)
    append("#{worktree} started")
  rescue SystemCallError
    nil
  end

  # Appends "<time> <worktree> removed|kept: <reason>"; sends one line to notify only when reason is not nil.
  # A failed send goes to the log. Never raises.
  #: (String worktree, String? reason) -> void
  def record(worktree, reason)
    append(reason ? "#{worktree} kept: #{reason}" : "#{worktree} removed")
    notify("retire: #{File.basename(worktree)} stays: #{reason}") if reason
  rescue SystemCallError
    nil
  end

  private

  def append(line)
    File.open(@log, "a") { |file| file.puts("#{Time.now.utc.iso8601} #{line}") }
  end

  def notify(line)
    return unless @notify

    _, status = Open3.capture2e(ENV.fetch("HC_BIN", "hc"), "send", @notify, line)
    append("could not send the refusal to #{@notify}") unless status.success?
  rescue SystemCallError
    append("could not send the refusal to #{@notify}")
  end
end
