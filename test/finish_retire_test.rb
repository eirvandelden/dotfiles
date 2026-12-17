#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"
require_relative "git_fixture"
require_relative "isolated_git"
require_relative "../agents/.agents/skills/finish/scripts/retirement"

# `retire` removes the worktree, branch and change space of a merged change. It runs as a child process
# against a real clone with stub gh, hc and herdr-app-pane; RETIRE_DELAY is 0 unless a test sets it. One shared
# call log records every stub call in order.
class FinishRetireTest < Minitest::Test
  RETIRE = File.expand_path("../agents/.agents/skills/finish/scripts/retire", __dir__)
  PERSONAL_URL = "https://github.com/eirvandelden/example.git".freeze

  CLONE = GitFixture.new do |root|
    git = lambda do |directory, *arguments|
      system("git", "-C", directory, "-c", "core.hooksPath=/dev/null", "-c", "user.email=test@example.com",
             "-c", "user.name=Test", *arguments, err: File::NULL, exception: true)
    end
    origin = File.join(root, "origin.git")
    git.call(root, "init", "--quiet", "--bare", "--initial-branch=main", origin)
    git.call(root, "clone", "--quiet", origin, File.join(root, "repo"))
    File.write(File.join(root, "repo", "file.txt"), "initial")
    git.call(File.join(root, "repo"), "add", "-A")
    git.call(File.join(root, "repo"), "commit", "--quiet", "-m", "initial")
    git.call(File.join(root, "repo"), "push", "--quiet", "origin", "main")
    git.call(File.join(root, "repo"), "remote", "set-head", "origin", "main")
    File.write(File.join(root, "repo", ".git", "info", "exclude"), ".worktrees\n")
  end

  def setup
    @root = CLONE.copy
    @repo = File.join(@root, "repo")
    @bin = File.join(@root, "bin")
    @calls = File.join(@root, "calls.log")
    FileUtils.mkdir_p(@bin)
    git(@repo, "remote", "set-url", "origin", PERSONAL_URL)
    install_stubs
    @worktree = add_worktree("foo")
    write_pr("foo" => "MERGED")
  end

  def teardown
    FileUtils.rm_rf(@root)
  end

  def test_retires_a_merged_clean_worktree_its_branch_and_space
    _, stderr, status = retire(chdir: @worktree, env: herdr_app_env)

    assert(status.success?, stderr)
    wait_for_outcome
    refute(File.directory?(@worktree))
    refute(branch?("foo"))
    assert_includes(calls, "pane close-at #{@worktree} --including-own")
  end

  def test_retire_forgets_the_record_of_the_retired_worktree
    record = write_record(@worktree, "t7")
    other = write_record(@repo, "t8")

    _, stderr, status = retire(chdir: @worktree, env: herdr_app_env)

    assert(status.success?, stderr)
    wait_for_outcome
    refute_path_exists(record)
    assert_path_exists(other)
  end

  def test_prints_when_the_worktree_goes_and_returns_before_the_removal
    stdout, stderr, status = retire(chdir: @worktree, env: herdr_app_env.merge("RETIRE_DELAY" => "3"))

    assert(status.success?, stderr)
    assert_match(/foo goes in 3 s, once this agent stops working/, stdout)
    assert(File.directory?(@worktree))
    wait_for_outcome
  end

  def test_retires_the_named_worktree_from_the_main_checkout_without_waiting
    stdout, stderr, status = retire(@worktree, chdir: @repo, env: herdr_app_env)

    assert(status.success?, stderr)
    assert_match(/removed foo/, stdout)
    refute(File.directory?(@worktree))
    refute(branch?("foo"))
    assert_equal([ "pane close-at #{@worktree}" ], calls)
  end

  def test_synchronous_retire_never_closes_the_own_space
    retire(@worktree, chdir: @repo, env: herdr_app_env)

    refute_match(/--including-own/, calls.join)
  end

  def test_keeps_a_dirty_worktree_and_says_why
    File.write(File.join(@worktree, "notes.txt"), "keep me")

    _, stderr, status = retire(@worktree, chdir: @repo, env: herdr_app_env)

    assert_equal(1, status.exitstatus)
    assert_match(/retire: it has uncommitted changes/, stderr)
    assert(File.directory?(@worktree))
    assert(branch?("foo"))
    assert_empty(calls)
  end

  def test_refuses_a_dirty_worktree_before_it_detaches
    File.write(File.join(@worktree, "notes.txt"), "keep me")

    stdout, stderr, status = retire(chdir: @worktree, env: herdr_app_env)

    assert_equal(1, status.exitstatus)
    assert_empty(stdout)
    assert_match(/uncommitted changes/, stderr)
    refute(File.exist?(log_path))
  end

  def test_keeps_a_worktree_whose_head_differs_from_the_pr_head
    write_pr("foo" => "MERGED@#{'0' * 40}")

    _, stderr, status = retire(@worktree, chdir: @repo, env: herdr_app_env)

    assert_equal(1, status.exitstatus)
    assert_match(/HEAD differs from the PR head/, stderr)
    assert(File.directory?(@worktree))
    assert(branch?("foo"))
  end

  def test_refuses_an_unmerged_pr_and_removes_nothing
    write_pr("foo" => "OPEN")

    _, stderr, status = retire(@worktree, chdir: @repo, env: herdr_app_env)

    assert_equal(1, status.exitstatus)
    assert_match(/pull request is not merged/, stderr)
    assert(File.directory?(@worktree))
  end

  def test_refuses_a_work_repository_and_removes_nothing
    git(@repo, "remote", "set-url", "origin", "https://github.com/acme-corp/example.git")
    FileUtils.mkdir_p(File.join(@root, ".claude"))
    File.write(File.join(@root, ".claude", "consent-guard-allowed-remotes.txt"), "acme-corp/\n")

    _, stderr, status = retire(@worktree, chdir: @repo, env: herdr_app_env)

    assert_equal(1, status.exitstatus)
    assert_match(/not a personal repository/, stderr)
    assert(File.directory?(@worktree))
    assert(branch?("foo"))
  end

  def test_refuses_the_main_checkout
    _, stderr, status = retire(@repo, chdir: @repo, env: herdr_app_env)

    assert_equal(1, status.exitstatus)
    assert_match(/not a worktree under \.worktrees/, stderr)
    assert(File.directory?(@repo))
  end

  def test_retires_outside_herdr_app
    _, stderr, status = retire(chdir: @worktree, env: {})

    assert(status.success?, stderr)
    wait_for_outcome
    refute(File.directory?(@worktree))
    refute(branch?("foo"))
    assert_empty(calls.grep(/\Ahc wait/))
  end

  def test_waits_for_the_caller_with_hc_wait_before_the_delay
    retire(chdir: @worktree, env: herdr_app_env)
    wait_for_outcome

    assert_equal([ "hc wait t10 --timeout 300", "pane close-at #{@worktree} --including-own" ], calls)
  end

  def test_goes_straight_to_the_delay_when_the_caller_terminal_runs_no_agent
    retire(chdir: @worktree, env: herdr_app_env.merge("HC_GET_JSON" => '{"status":null}'))
    wait_for_outcome

    assert_equal([ "pane close-at #{@worktree} --including-own" ], calls)
  end

  def test_announces_no_agent_wait_when_the_caller_terminal_runs_no_agent
    stdout, = retire(chdir: @worktree, env: herdr_app_env.merge("HC_GET_JSON" => '{"status":null}', "RETIRE_DELAY" => "3"))
    wait_for_outcome

    assert_match(/\Aretire: foo goes in 3 s\n/, stdout)
  end

  def test_treats_a_missing_hc_as_a_shell_caller
    env = herdr_app_env.merge("HC_BIN" => File.join(@root, "no-such-hc"), "RETIRE_DELAY" => "1")
    stdout, stderr, status = retire(chdir: @worktree, env: env)

    assert(status.success?, stderr)
    assert_match(/\Aretire: foo goes in 1 s\n/, stdout)
    wait_for_outcome
    refute(File.directory?(@worktree))
  end

  def test_logs_started_before_the_delay
    retire(chdir: @worktree, env: herdr_app_env.merge("RETIRE_DELAY" => "3"))

    wait_until { File.exist?(log_path) && File.read(log_path).include?("started") }
    assert(File.directory?(@worktree))
    wait_for_outcome
  end

  def test_logs_a_late_refusal_and_sends_one_line_to_the_notify_terminal
    stub_pane_failure("herdr-app-pane: its space holds a working agent")

    retire("--notify", "t1m0", chdir: @worktree, env: herdr_app_env)
    wait_for_outcome

    assert_match(/#{Regexp.escape(@worktree)} kept: pane close failed: .*working agent/, File.read(log_path))
    sent = calls.grep(/\Ahc send/)
    assert_equal(1, sent.size)
    assert_match(/\Ahc send t1m0 retire: foo stays: .*working agent/, sent.first)
    assert(File.directory?(@worktree))
    assert(branch?("foo"))
  end

  def test_logs_a_late_refusal_without_notify
    stub_pane_failure("herdr-app-pane: its space holds a working agent")

    retire(chdir: @worktree, env: herdr_app_env)
    wait_for_outcome

    assert_match(/kept: /, File.read(log_path))
    assert_empty(calls.grep(/\Ahc send/))
  end

  def test_rechecks_after_the_delay_and_keeps_a_worktree_dirtied_meanwhile
    retire(chdir: @worktree, env: herdr_app_env.merge("RETIRE_DELAY" => "2"))
    File.write(File.join(@worktree, "notes.txt"), "late edit")

    wait_for_outcome

    assert_match(/kept: it has uncommitted changes/, File.read(log_path))
    assert(File.directory?(@worktree))
  end

  def test_waits_for_a_running_sweep_to_release_the_lock
    lock = File.open(File.join(@repo, ".git", "worktree-sweep.lock"), File::RDWR | File::CREAT)
    lock.flock(File::LOCK_EX)
    stdin, stdout, stderr, waiter = Open3.popen3(environment(herdr_app_env), RbConfig.ruby, RETIRE, @worktree,
                                                 chdir: @repo)
    stdin.close
    sleep(1)

    assert(waiter.alive?)
    assert(File.directory?(@worktree))
    lock.flock(File::LOCK_UN)
    assert(waiter.value.success?, stderr.read)
    refute(File.directory?(@worktree))
  ensure
    [ lock, stdout, stderr ].compact.each(&:close)
  end

  def test_the_report_appends_one_line_and_survives_a_failed_send
    log = File.join(@root, "report.log")
    broken = File.join(@root, "broken-hc")
    File.write(broken, "#!/bin/sh\nexit 1\n")
    FileUtils.chmod(0o755, broken)

    with_hc(broken) { RetireReport.new(log: log, notify: "t1m0").record("/x/foo", "dirty") }

    lines = File.readlines(log, chomp: true)
    assert_match(%r{ /x/foo kept: dirty\z}, lines.first)
    assert_match(/could not send the refusal to t1m0/, lines.last)
  end

  def test_the_report_sends_nothing_without_a_reason
    log = File.join(@root, "report.log")

    with_hc(File.join(@bin, "hc")) { RetireReport.new(log: log, notify: "t1m0").record("/x/foo", nil) }

    assert_match(%r{ /x/foo removed\n\z}, File.read(log))
    assert_empty(calls)
  end

  def test_the_report_survives_an_unwritable_log_when_it_starts
    log = File.join(@root, "missing-dir", "report.log")

    RetireReport.new(log: log).started("/x/foo")

    refute(File.exist?(log))
  end

  def test_a_non_numeric_delay_is_a_refusal_not_a_backtrace
    _, stderr, status = retire(@worktree, chdir: @repo, env: herdr_app_env.merge("RETIRE_DELAY" => "soon"))

    assert_equal(1, status.exitstatus)
    assert_match(/\Aretire: RETIRE_DELAY must be a number, got "soon"\n\z/, stderr)
  end

  def test_a_non_numeric_wait_is_a_refusal_not_a_backtrace
    _, stderr, status = retire(@worktree, chdir: @repo, env: herdr_app_env.merge("RETIRE_WAIT" => ""))

    assert_equal(1, status.exitstatus)
    assert_match(/\Aretire: RETIRE_WAIT must be a number/, stderr)
  end

  def test_refuses_before_it_detaches_when_the_admin_directory_is_read_only
    stdout, stderr, status = with_read_only_admin_dir { retire(chdir: @worktree, env: herdr_app_env) }

    assert_equal(1, status.exitstatus)
    assert_empty(stdout)
    assert_match(/\Aretire: cannot write .*worktrees\/foo; run retire outside the Codex sandbox\n\z/, stderr)
    assert_equal([ "initial", "work" ], %w[file.txt work.txt].map { |name| File.read(File.join(@worktree, name)) })
    refute(File.exist?(log_path))
    assert_empty(calls)
  end

  def test_retirement_closes_with_including_own_and_records_the_outcome_in_process
    sweeps = []
    sweep = Object.new
    sweep.define_singleton_method(:refusal) { |*, **| nil }
    sweep.define_singleton_method(:write_blocker) { |*| nil }
    sweep.define_singleton_method(:retire) { |dir, **options| sweeps << [ dir, options ] && nil }
    previous = Dir.pwd
    Dir.chdir(@repo)
    begin
      Retirement.new(worktree: @worktree, scope: "personal", delay: 0.0, wait: 1.0, caller_dir: @worktree,
                     sweep: sweep, detach: -> { nil }).run
    ensure
      Dir.chdir(previous)
    end

    assert_equal([ [ @worktree, { default_branch: "main", including_own: true } ] ], sweeps)
    assert_match(/#{Regexp.escape(@worktree)} started/, File.read(log_path))
    assert_match(/removed\n\z/, File.read(log_path))
  end

  private

  def write_record(worktree, terminal)
    path = File.join(@repo, ".git", "herdr-app", "worktree-default.#{terminal}")
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "#{File.realpath(worktree)}\n")
    path
  end

  def with_read_only_admin_dir
    admin = File.join(@repo, ".git", "worktrees", "foo")
    FileUtils.chmod(0o555, admin)
    yield
  ensure
    FileUtils.chmod(0o755, admin)
  end

  def retire(*arguments, chdir:, env:)
    Open3.capture3(environment(env), RbConfig.ruby, RETIRE, *arguments, chdir: chdir)
  end

  def environment(env)
    { "PATH" => "#{@bin}:#{ENV.fetch('PATH')}", "HOME" => @root, "RETIRE_DELAY" => "0", "RETIRE_CALLS" => @calls,
      "GH_STUB_PRS" => File.join(@root, "prs.txt"), "HC_TERMINAL_ID" => nil,
      "HERDR_APP_COORDINATOR" => nil }.merge(env)
  end

  def herdr_app_env
    { "HC_TERMINAL_ID" => "t10", "HC_BIN" => File.join(@bin, "hc"), "HERDR_APP_PANE" => File.join(@bin, "pane") }
  end

  def calls
    File.exist?(@calls) ? File.readlines(@calls, chomp: true) : []
  end

  def log_path
    File.join(@repo, ".git", "finish-retire.log")
  end

  def wait_for_outcome
    wait_until { File.exist?(log_path) && File.read(log_path).match?(/ (removed|kept: .*)\n\z/) }
  end

  def wait_until(seconds = 30)
    deadline = Time.now + seconds
    sleep(0.1) until yield || Time.now > deadline
    flunk("timed out") unless yield
  end

  def with_hc(path)
    previous = ENV.fetch("HC_BIN", nil)
    ENV["HC_BIN"] = path
    ENV["RETIRE_CALLS"] = @calls
    yield
  ensure
    ENV["HC_BIN"] = previous
    ENV.delete("RETIRE_CALLS")
  end

  def write_pr(states)
    File.write(File.join(@root, "prs.txt"), states.map { |branch, state| "#{branch}=#{state}" }.join("\n"))
  end

  def stub_pane_failure(message)
    write_stub("pane", "#!/bin/sh\necho \"pane $*\" >> \"$RETIRE_CALLS\"\necho '#{message}' >&2\nexit 1\n")
  end

  def install_stubs
    write_stub("pane", "#!/bin/sh\necho \"pane $*\" >> \"$RETIRE_CALLS\"\n")
    write_stub("hc", <<~'SH')
      #!/bin/sh
      WORKING='{"status":{"app":"claude-code","state":"working"}}'
      if [ "$1" = get ]; then
        echo "${HC_GET_JSON:-$WORKING}"
        exit 0
      fi
      echo "hc $*" >> "$RETIRE_CALLS"
    SH
    write_stub("gh", <<~'RUBY')
      #!/usr/bin/env ruby
      line = File.readlines(ENV["GH_STUB_PRS"], chomp: true).find { |entry| entry.start_with?("#{ARGV[2]}=") }
      exit 1 unless line

      state, head = line.split("=", 2).last.split("@", 2)
      head ||= IO.popen([ "git", "rev-parse", "refs/heads/#{ARGV[2]}" ], err: File::NULL, &:read).strip
      puts %({"state":"#{state}","headRefOid":"#{head}"})
    RUBY
  end

  def write_stub(name, body)
    path = File.join(@bin, name)
    File.write(path, body)
    FileUtils.chmod(0o755, path)
  end

  def add_worktree(name)
    git(@repo, "worktree", "add", "--quiet", File.join(".worktrees", name), "-b", name, "origin/main")
    path = File.join(File.realpath(@repo), ".worktrees", name)
    File.write(File.join(path, "work.txt"), "work")
    git(path, "add", "-A")
    git(path, "commit", "--quiet", "-m", "work")
    path
  end

  def branch?(name)
    _, status = Open3.capture2("git", "-C", @repo, "rev-parse", "--verify", "refs/heads/#{name}", err: File::NULL)
    status.success?
  end

  def git(dir, *arguments)
    output, status = Open3.capture2e("git", "-C", dir, "-c", "user.email=test@example.com", "-c", "user.name=Test",
                                     *arguments)
    raise("git #{arguments.join(' ')} failed: #{output}") unless status.success?

    output
  end
end
