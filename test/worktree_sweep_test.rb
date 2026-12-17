#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "timeout"
require "tmpdir"
require_relative "git_fixture"
require_relative "herdr_app_harness"
require_relative "isolated_git"

# worktree-sweep removes merged worktrees of the repository it runs in. It shells out to git, gh
# (PR state) and, inside a herdr-app terminal, worktree-pane; gh is stubbed.
class WorktreeSweepTest < Minitest::Test
  SCRIPT = File.expand_path("../git/.config/git/worktree-tools/worktree-sweep", __dir__)
  # Guards against a hang, not a slow machine: a hanging stub waits ten minutes, and a full
  # parallel run on a loaded Mac can take a sweep past 20 seconds.
  DEADLINE = 60

  # <root>/origin.git (bare, main), <root>/seed (clone that pushed the first commit) and <root>/repo (clone
  # of the origin with .worktrees excluded).
  ORIGIN_AND_CLONE = GitFixture.new do |root|
    origin = File.join(root, "origin.git")
    git = lambda do |directory, *arguments|
      system("git", "-C", directory, "-c", "core.hooksPath=/dev/null", "-c", "user.email=test@example.com",
             "-c", "user.name=Test", *arguments, err: File::NULL, exception: true)
    end
    git.call(root, "init", "--quiet", "--bare", "--initial-branch=main", origin)
    git.call(root, "clone", "--quiet", origin, File.join(root, "seed"))
    File.write(File.join(root, "seed", "file-initial.txt"), "initial")
    git.call(File.join(root, "seed"), "add", "-A")
    git.call(File.join(root, "seed"), "commit", "--quiet", "-m", "initial")
    git.call(File.join(root, "seed"), "push", "--quiet", "origin", "main")
    git.call(root, "clone", "--quiet", origin, File.join(root, "repo"))
    File.write(File.join(root, "repo", ".git", "info", "exclude"), ".worktrees\n")
  end

  def setup
    @enclosing = ORIGIN_AND_CLONE.copy
    @stub_bin = File.join(@enclosing, "bin")
    FileUtils.mkdir_p(@stub_bin)
    install_gh_stub
    install_git_recorder
    @origin, @repo = origin_and_clone
  end

  def teardown
    stop_waiter
    stop_hanging_stubs if @missed_deadline
    FileUtils.rm_rf(@enclosing)
  end

  def test_removes_a_merged_clean_worktree_and_its_branch
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    _, stderr, status = run_script

    assert(status.success?, stderr)
    refute(File.directory?(merged))
    refute(branch?("merged-branch"))
  end

  def test_refusal_names_uncommitted_changes
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    File.write(File.join(merged, "notes.txt"), "keep me")
    write_gh_states("merged-branch" => "MERGED")

    assert_equal("it has uncommitted changes", sweep_answer("refusal", merged))
  end

  def test_refusal_names_a_detached_head
    merged = add_worktree("merged-branch")
    git(merged, "checkout", "--quiet", "--detach")

    assert_equal("its HEAD is detached", sweep_answer("refusal", merged))
  end

  def test_refusal_names_an_unmerged_pr
    open_branch = add_worktree("open-branch")
    commit(open_branch, "more work")
    write_gh_states("open-branch" => "OPEN")

    assert_equal("its pull request is not merged", sweep_answer("refusal", open_branch))
  end

  def test_refusal_names_a_head_that_differs_from_the_pr_head
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED@#{'0' * 40}")

    assert_equal("its HEAD differs from the PR head", sweep_answer("refusal", merged))
  end

  def test_refusal_names_the_main_checkout
    assert_equal("it is not a worktree under .worktrees/", sweep_answer("refusal", @repo))
  end

  def test_refusal_is_nil_at_the_pr_head
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    assert_nil(sweep_answer("refusal", merged))
  end

  def test_retire_removes_the_worktree_and_the_branch
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    assert_nil(sweep_answer("retire", merged))
    refute(File.directory?(merged))
    refute(branch?("merged-branch"))
  end

  def test_retire_answers_the_pane_close_reason_and_keeps_the_worktree
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")
    pane = File.join(@enclosing, "pane-stub")
    File.write(pane, "#!/bin/sh\necho 'herdr-app-pane: its space holds a working agent' >&2\nexit 1\n")
    FileUtils.chmod(0o755, pane)

    answer = sweep_answer("retire", merged, extra_env: { "HC_TERMINAL_ID" => "t10", "HERDR_APP_PANE" => pane })

    assert_match(/working agent/, answer)
    assert(File.directory?(merged))
    assert(branch?("merged-branch"))
  end

  def test_retire_passes_including_own_to_the_pane_close
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")
    log = File.join(@enclosing, "pane-args")
    pane = File.join(@enclosing, "pane-stub")
    File.write(pane, "#!/bin/sh\necho \"$@\" > #{log}\n")
    FileUtils.chmod(0o755, pane)

    assert_nil(sweep_answer("retire", merged, including_own: true,
                                              extra_env: { "HC_TERMINAL_ID" => "t10", "HERDR_APP_PANE" => pane }))
    assert_equal("close-at #{File.realpath(@repo)}/.worktrees/merged-branch --including-own", File.read(log).strip)
  end

  def test_retire_answers_a_failed_worktree_remove_and_keeps_the_branch
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    git(@repo, "worktree", "lock", merged)
    write_gh_states("merged-branch" => "MERGED")

    answer = sweep_answer("retire", merged)

    assert_match(/removal stopped: git worktree remove/, answer)
    assert(branch?("merged-branch"))
  end

  def test_retire_keeps_every_file_when_the_admin_directory_is_read_only
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")
    admin = File.join(@repo, ".git", "worktrees", "merged-branch")
    FileUtils.chmod(0o555, admin)

    answer = sweep_answer("retire", merged)

    assert_match(%r{cannot write .*worktrees/merged-branch\z}, answer)
    refute_match(/Codex sandbox/, answer)
    assert_equal("more work", File.read(File.join(merged, "file-more-work.txt")))
    assert_empty(git(merged, "status", "--porcelain"))
    assert(branch?("merged-branch"))
  ensure
    FileUtils.chmod(0o755, admin) if admin && File.directory?(admin)
  end

  def test_the_pull_sweep_keeps_a_merged_worktree_whose_admin_directory_is_read_only
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")
    admin = File.join(@repo, ".git", "worktrees", "merged-branch")
    FileUtils.chmod(0o555, admin)

    _, stderr, status = run_script

    assert(status.success?, stderr)
    assert_match(%r{cannot write .*worktrees/merged-branch, worktree kept}, stderr)
    refute_match(/retire/, stderr)
    assert_equal("more work", File.read(File.join(merged, "file-more-work.txt")))
    assert_empty(git(merged, "status", "--porcelain"))
    assert(branch?("merged-branch"))
  ensure
    FileUtils.chmod(0o755, admin) if admin && File.directory?(admin)
  end

  def test_keeps_a_merged_worktree_whose_head_differs_from_the_pr_head
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED@#{'0' * 40}")

    _, stderr, status = run_script

    assert(status.success?, stderr)
    assert(File.directory?(merged))
    assert(branch?("merged-branch"))
    assert_match(/HEAD differs from the PR head/, stderr)
  end

  def test_the_sweep_forgets_the_record_of_a_removed_worktree
    merged = add_worktree("merged-branch")
    write_gh_states("merged-branch" => "MERGED")
    record = write_record(merged, "t7")
    other = write_record(@repo, "t8")

    _, stderr, status = run_script

    assert(status.success?, stderr)
    refute(File.directory?(merged))
    refute_path_exists(record)
    assert_path_exists(other)
  end

  def test_the_sweep_removes_the_branch_when_a_record_cannot_be_deleted
    merged = add_worktree("merged-branch")
    write_gh_states("merged-branch" => "MERGED")
    record = write_record(merged, "t7")
    File.chmod(0o555, File.dirname(record))

    _, stderr, status = run_script

    assert(status.success?, stderr)
    refute(File.directory?(merged))
    refute(branch?("merged-branch"))
  ensure
    File.chmod(0o755, File.dirname(record))
  end

  def test_a_kept_worktree_keeps_its_record
    kept = add_worktree("open-branch")
    write_gh_states("open-branch" => "OPEN")
    record = write_record(kept, "t7")

    _, stderr, status = run_script

    assert(status.success?, stderr)
    assert(File.directory?(kept))
    assert_path_exists(record)
  end

  def test_sweep_keeps_a_worktree_whose_pane_close_failed
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")
    pane = File.join(@enclosing, "pane-stub")
    File.write(pane, "#!/bin/sh\necho 'herdr-app-pane: its space did not close' >&2\nexit 1\n")
    FileUtils.chmod(0o755, pane)

    _, stderr, status = run_script(extra_env: { "HC_TERMINAL_ID" => "t10", "HERDR_APP_PANE" => pane })

    assert(status.success?, stderr)
    assert(File.directory?(merged))
    assert(branch?("merged-branch"))
    assert_match(/pane close failed, worktree kept/, stderr)
  end

  def test_removes_a_merged_worktree_holding_only_untracked_change_artefacts
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_artefacts(merged)
    write_gh_states("merged-branch" => "MERGED")

    _, stderr, status = run_script

    assert(status.success?, stderr)
    refute(File.directory?(merged))
    refute(branch?("merged-branch"))
  end

  def test_removes_a_merged_worktree_with_artefacts_and_a_globally_ignored_file
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_artefacts(merged)
    File.write(File.join(merged, ".DS_Store"), "junk")
    config_home = File.join(@enclosing, "xdg")
    FileUtils.mkdir_p(File.join(config_home, "git"))
    File.write(File.join(config_home, "git", "ignore"), ".DS_Store\n")
    write_gh_states("merged-branch" => "MERGED")

    _, stderr, status = run_script(extra_env: { "XDG_CONFIG_HOME" => config_home })

    assert(status.success?, stderr)
    refute(File.directory?(merged))
  end

  def test_keeps_a_merged_worktree_with_a_modified_tracked_file
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_artefacts(merged)
    File.write(File.join(merged, "file-initial.txt"), "edited")
    write_gh_states("merged-branch" => "MERGED")

    run_script

    assert(File.directory?(merged))
    assert(branch?("merged-branch"))
  end

  def test_keeps_a_merged_worktree_with_an_untracked_file_outside_docs_changes
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_artefacts(merged)
    File.write(File.join(merged, "notes.txt"), "keep me")
    write_gh_states("merged-branch" => "MERGED")

    run_script

    assert(File.directory?(merged))
    assert_equal("keep me", File.read(File.join(merged, "notes.txt")))
  end

  def test_removes_a_branch_pushed_under_its_own_name_once_origin_main_contains_it
    pushed = add_worktree("pushed")
    commit(pushed, "pushed work")
    git(pushed, "push", "--quiet", "-u", "origin", "pushed")
    git(@repo, "push", "--quiet", "origin", "pushed:main")
    advance_origin_main

    _, stderr, status = run_script

    assert(status.success?, stderr)
    refute(File.directory?(pushed))
    refute(branch?("pushed"))
  end

  def test_keeps_a_never_pushed_branch_that_origin_main_moved_past
    never_pushed = add_worktree("never-pushed")
    advance_origin_main

    _, stderr, status = run_script

    assert(status.success?, stderr)
    assert(File.directory?(never_pushed))
    assert(branch?("never-pushed"))
  end

  def test_keeps_the_worktree_it_runs_in
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    _, stderr, status = run_script(chdir: merged)

    assert(status.success?, stderr)
    assert(File.directory?(merged))
  end

  def test_keeps_the_worktree_it_runs_in_from_one_of_its_subdirectories
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    FileUtils.mkdir_p(File.join(merged, "sub"))
    write_gh_states("merged-branch" => "MERGED")

    _, stderr, status = run_script(chdir: File.join(merged, "sub"))

    assert(status.success?, stderr)
    assert(File.directory?(merged))
  end

  def test_ignores_git_dir_and_git_index_file_from_a_hook_environment
    dirty = add_worktree("dirty-branch")
    commit(dirty, "more work")
    File.write(File.join(dirty, "scratch.txt"), "uncommitted")
    write_gh_states("dirty-branch" => "MERGED", "main" => "MERGED")
    hook_environment = {
      "GIT_DIR" => File.join(@repo, ".git"),
      "GIT_INDEX_FILE" => File.join(@repo, ".git", "index"),
      "GIT_WORK_TREE" => @repo
    }

    _, stderr, status = run_script(extra_env: hook_environment)

    assert(status.success?, stderr)
    assert(File.directory?(dirty), "a dirty worktree must survive; GIT_DIR made it look clean")
    assert_empty(git_calls.grep(/\Aworktree remove /), "the sweep tried to remove a worktree")
  end

  def test_fetches_the_default_branch_before_it_sweeps
    pushed = add_worktree("pushed")
    commit(pushed, "pushed work")
    git(pushed, "push", "--quiet", "-u", "origin", "pushed")
    merge_into_origin_main_from_elsewhere("pushed")
    advance_origin_main

    run_script

    assert(git_calls.any? { |call| call.match?(/\Afetch .*origin main\z/) }, git_calls.join("\n"))
    refute(File.directory?(pushed))
  end

  # A pull in the main checkout reads FETCH_HEAD between its fetch and its merge; a background
  # sweep that rewrote it there would make that pull merge origin/main instead of its upstream.
  def test_leaves_the_fetch_head_of_the_main_checkout_alone
    git(@repo, "fetch", "--quiet", "origin")
    fetch_head = File.join(@repo, ".git", "FETCH_HEAD")
    before = File.read(fetch_head)
    advance_origin_main

    run_script

    assert(git_calls.any? { |call| call.match?(/\Afetch .*origin main\z/) }, git_calls.join("\n"))
    assert_equal(before, File.read(fetch_head))
  end

  def test_still_sweeps_when_the_fetch_fails
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")
    git(@repo, "remote", "set-url", "origin", File.join(@enclosing, "gone.git"))

    _, stderr, status = run_script

    assert(status.success?, stderr)
    refute(File.directory?(merged))
  end

  # A background sweep holds the repository's lock; a call that never returns would keep it.
  def test_gives_up_on_a_gh_call_that_hangs
    pushed = add_worktree("pushed")
    commit(pushed, "pushed work")
    git(pushed, "push", "--quiet", "-u", "origin", "pushed")
    merge_into_origin_main_from_elsewhere("pushed")
    advance_origin_main
    FileUtils.touch(gh_hang_file)

    _, stderr, status = run_script_within_deadline(extra_env: time_limit_env)

    assert(status.success?, stderr)
    refute(File.directory?(pushed), "the ancestor rule still applies when gh gives no answer")
  end

  def test_gives_up_on_a_fetch_that_hangs
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")
    git(@repo, "remote", "set-url", "origin", "ssh://git.example.invalid/repo.git")
    install_hanging_ssh
    env = time_limit_env.merge("GIT_SSH_COMMAND" => File.join(@stub_bin, "hanging-ssh"))

    _, stderr, status = run_script_within_deadline(extra_env: env)

    assert(status.success?, stderr)
    refute(File.directory?(merged))
  end

  def test_stopping_hanging_stubs_spares_processes_outside_them
    install_hanging_ssh
    stub = Process.spawn(script_environment, File.join(@stub_bin, "hanging-ssh"), pgroup: true)
    bystander = Process.spawn("sleep", "30", pgroup: stub)

    stop_hanging_stubs

    assert_equal(stub, Process.wait(stub), "the stub should exit")
    assert_nil(exited_within(bystander, 1), "the bystander must keep running")
  ensure
    reap(bystander)
  end

  # teardown removes the folder right after the release; a stub that missed the release file
  # between two polls must still end instead of hanging for ten minutes.
  def test_hanging_stubs_end_once_their_folder_is_removed
    install_hanging_ssh
    FileUtils.touch(gh_hang_file)
    stubs = %w[hanging-ssh gh].map { |name| Process.spawn(script_environment, File.join(@stub_bin, name)) }
    wait_until("the stubs to start waiting") { %w[ssh gh].all? { |name| File.exist?("#{release_file}.#{name}-ready") } }

    FileUtils.rm_rf(@enclosing)

    # exited_within reaps a stub that ended, so only the ones left may still be signalled.
    stubs.reject! { |stub| exited_within(stub, 5) }
    assert_empty(stubs, "a stub kept hanging")
  ensure
    stubs&.each { |stub| reap(stub) }
  end

  def test_writes_nothing_to_stdout
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    stdout, = run_script

    assert_empty(stdout)
  end

  def test_the_default_branch_comes_from_origin_head
    git(@repo, "remote", "set-head", "origin", "main")
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    _, stderr, status = run_script

    assert(status.success?, stderr)
    refute(File.directory?(merged))
  end

  def test_refuses_outside_a_git_repository
    _, stderr, status = run_script(chdir: @enclosing)

    refute(status.success?)
    assert_match(/not inside a git repository/, stderr)
  end

  def test_waits_for_a_running_sweep_to_release_the_lock
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    with_lock_held do
      stdin, stdout, stderr, waiter = Open3.popen3(script_environment, "ruby", SCRIPT, chdir: @repo)
      [ stdin, stdout, stderr ].each(&:close)
      @waiter = waiter
      # Its last git call before it takes the lock finds the lock file's directory.
      wait_until("the sweep to reach the lock") { git_calls.any? { |call| call.include?("--git-common-dir") } }
      sleep 0.5
      assert(waiter.alive?, "the sweep must still be waiting")
      assert_empty(git_calls.grep(/\Afetch /), "the sweep must not fetch while the lock is held")
      assert(File.directory?(merged), "the sweep must wait while the lock is held")
    end

    wait_until("the waiting sweep to finish", deadline: 60) { !@waiter.alive? }
    refute(File.directory?(merged))
  end

  def test_with_detach_it_returns_before_the_sweep_finishes_and_prints_nothing
    merged = add_worktree("merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    with_lock_held do
      stdout, stderr, status = Timeout.timeout(DEADLINE) { run_script("--detach") }

      assert(status.success?, stderr)
      assert_empty(stdout)
      assert_empty(stderr)
      assert(File.directory?(merged), "the detached sweep must still be waiting for the lock")
    end

    wait_until("the detached sweep to remove the worktree", deadline: 60) { !File.exist?(merged) }
    wait_until("the detached sweep to release the lock") { lock_free? }
    refute(branch?("merged-branch"))
  end

  def test_with_detach_it_creates_the_lock_file_before_returning
    refute(File.exist?(lock_file))

    _, stderr, status = Timeout.timeout(DEADLINE) { run_script("--detach") }

    assert(status.success?, stderr)
    assert(File.exist?(lock_file), "the lock file must exist as soon as the hook command returns")
    wait_until("the detached sweep to release the lock", deadline: 60) { lock_free? }
  end

  private

  # A failed assertion inside the lock block releases the lock, and the waiting sweep would
  # carry on while teardown deletes its directories.
  def stop_waiter
    return unless @waiter&.alive?

    Process.kill("KILL", @waiter.pid)
    @waiter.join
  end

  def lock_free?
    File.open(lock_file, File::RDWR) do |file|
      return false unless file.flock(File::LOCK_EX | File::LOCK_NB)

      file.flock(File::LOCK_UN)
      true
    end
  end

  def lock_file
    File.join(@repo, ".git", "worktree-sweep.lock")
  end

  def with_lock_held
    File.open(lock_file, File::RDWR | File::CREAT) do |file|
      file.flock(File::LOCK_EX)
      yield
    end
  end

  def reap(pid)
    Process.kill("KILL", pid)
    Process.wait(pid)
  rescue Errno::ESRCH, Errno::ECHILD, TypeError
    nil
  end

  def exited_within(pid, seconds)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + seconds
    loop do
      return pid if Process.wait(pid, Process::WNOHANG)
      return nil if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.05
    end
  end

  def wait_until(what, deadline: DEADLINE)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + deadline
    until yield
      flunk("timed out waiting for #{what}") if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.05
    end
  end

  def advance_origin_main
    extra_clone = File.join(@enclosing, "advance-#{rand(1_000_000)}")
    hookless_git(@enclosing, "clone", "--quiet", @origin, extra_clone)
    commit(extra_clone, "origin moved on #{rand(1_000_000)}")
    hookless_git(extra_clone, "push", "--quiet", "origin", "main")
  end

  def merge_into_origin_main_from_elsewhere(branch)
    other = File.join(@enclosing, "merger-#{branch}")
    hookless_git(@enclosing, "clone", "--quiet", @origin, other)
    git(other, "merge", "--quiet", "--ff-only", "origin/#{branch}")
    hookless_git(other, "push", "--quiet", "origin", "main")
  end

  def write_record(worktree, terminal)
    path = File.join(@repo, ".git", "herdr-app", "worktree-default.#{terminal}")
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "#{File.realpath(worktree)}\n")
    path
  end

  def origin_and_clone
    [ File.join(@enclosing, "origin.git"), File.join(@enclosing, "repo") ]
  end

  def hookless_git(dir, *arguments)
    system("git", "-C", dir, "-c", "core.hooksPath=/dev/null", *arguments, err: File::NULL) ||
      raise("git #{arguments.join(' ')} failed")
  end

  def commit(dir, message)
    File.write(File.join(dir, "file-#{message.tr(' ', '-')}.txt"), message)
    git(dir, "add", "-A")
    git(dir, "commit", "--quiet", "-m", message)
  end

  def write_artefacts(worktree)
    folder = File.join(worktree, "docs", "changes", "my-change")
    FileUtils.mkdir_p(folder)
    %w[plan.md review.md].each { |name| File.write(File.join(folder, name), "# #{name}\n") }
  end

  def add_worktree(name)
    git(@repo, "worktree", "add", "--quiet", File.join(".worktrees", name), "-b", name, "origin/main")
    File.join(@repo, ".worktrees", name)
  end

  def branch?(name)
    _, status = Open3.capture2("git", "-C", @repo, "rev-parse", "--verify", "refs/heads/#{name}",
                               err: File::NULL)
    status.success?
  end

  def git(dir, *arguments)
    output, status = Open3.capture2e("git", "-C", dir, "-c", "core.hooksPath=/dev/null",
                                     "-c", "user.email=test@example.com", "-c", "user.name=Test",
                                     *arguments)
    raise("git #{arguments.join(' ')} failed: #{output}") unless status.success?

    output
  end

  # What Sweep#refusal or Sweep#retire answers for dir, run in the repository root in a child process.
  def sweep_answer(method, dir, including_own: false, extra_env: {})
    lib = File.expand_path("../git/.config/git/worktree-tools/lib", __dir__)
    keywords = method == "retire" ? ", including_own: #{including_own}" : ""
    code = "puts WorktreeTools::Sweep.new('test').#{method}(ARGV[0], default_branch: 'main'#{keywords}).inspect"
    output, error, status = Open3.capture3(script_environment(extra_env), "ruby", "-I", lib, "-rsweep", "-e", code,
                                           dir, chdir: @repo)
    flunk(error) unless status.success?

    output.strip == "nil" ? nil : JSON.parse(output.strip)
  end

  def write_gh_states(states)
    File.write(gh_states_file, states.map { |branch, state| "#{branch}=#{state}" }.join("\n"))
  end

  def gh_states_file
    File.join(@stub_bin, "gh-states.txt")
  end

  def gh_hang_file
    File.join(@stub_bin, "gh-hang")
  end

  def release_file
    File.join(@enclosing, "release-hanging-stubs")
  end

  # The hanging stubs run in the process group of the call that started them (git fetch, or gh),
  # which a missed deadline does not reach. They wait for the release file, so this sends no
  # signal: a stub that is already gone gets nothing, and no process outside the stubs can be hit.
  # A stub started after the release sees the file and exits at once, so git cannot start ssh again.
  # A stub also ends once the folder of the release file is gone, so teardown's removal right
  # after the release cannot leave one hanging.
  def stop_hanging_stubs
    FileUtils.touch(release_file)
  end

  def install_hanging_ssh
    write_stub("hanging-ssh", <<~'SH')
      #!/bin/sh
      : > "$RELEASE_HANGING_STUBS.ssh-ready"
      waited=0
      while [ ! -e "$RELEASE_HANGING_STUBS" ] && [ -d "${RELEASE_HANGING_STUBS%/*}" ] && [ "$waited" -lt 3000 ]; do
        sleep 0.2
        waited=$((waited + 1))
      done
    SH
  end

  def time_limit_env
    { "WORKTREE_TOOLS_TIME_LIMIT" => "3" }
  end

  def install_gh_stub
    write_gh_states({})
    write_stub("gh", <<~'RUBY')
      #!/usr/bin/env ruby
      if File.exist?(ENV["GH_STUB_HANG"].to_s)
        release = ENV.fetch("RELEASE_HANGING_STUBS")
        File.write("#{release}.gh-ready", "")
        3000.times do
          break if File.exist?(release) || !File.directory?(File.dirname(release))

          sleep 0.2
        end
        exit 1
      end
      states = File.exist?(ENV["GH_STUB_STATES"].to_s) ? File.readlines(ENV["GH_STUB_STATES"], chomp: true) : []
      line = states.find { |entry| entry.start_with?("#{ARGV[2]}=") }
      exit 1 unless line

      state, head = line.split("=", 2).last.split("@", 2)
      head ||= IO.popen([ "git", "rev-parse", "refs/heads/#{ARGV[2]}" ], err: File::NULL, &:read).strip
      puts %({"state":"#{state}","headRefOid":"#{head}"})
    RUBY
  end

  def install_git_recorder
    write_stub("git", <<~SH)
      #!/bin/sh
      printf '%s\\n' "$*" >> "$GIT_CALL_LOG"
      exec /usr/bin/git "$@"
    SH
  end

  def write_stub(name, body)
    path = File.join(@stub_bin, name)
    File.write(path, body)
    FileUtils.chmod(0o755, path)
  end

  def git_calls
    log = File.join(@enclosing, "git-calls.log")
    File.exist?(log) ? File.readlines(log, chomp: true) : []
  end

  def script_environment(extra_env = {})
    HerdrAppHarness::CLEARED_ENV.merge(
      "PATH" => "#{@stub_bin}:#{ENV.fetch('PATH')}",
      "HOME" => @enclosing,
      "GH_STUB_STATES" => gh_states_file,
      "GH_STUB_HANG" => gh_hang_file,
      "RELEASE_HANGING_STUBS" => release_file,
      "GIT_CALL_LOG" => File.join(@enclosing, "git-calls.log")
    ).merge(extra_env)
  end

  def run_script(*arguments, chdir: @repo, extra_env: {})
    Open3.capture3(script_environment(extra_env), "ruby", SCRIPT, *arguments, chdir: chdir)
  end

  # Kills the sweep and its children and fails when it does not finish in time, so a hang
  # cannot stall the suite.
  def run_script_within_deadline(extra_env: {})
    stdin, stdout, stderr, waiter = Open3.popen3(script_environment(extra_env), "ruby", SCRIPT,
                                                 chdir: @repo, pgroup: true)
    stdin.close
    unless waiter.join(DEADLINE)
      @missed_deadline = true
      Process.kill("KILL", -waiter.pid)
      flunk("worktree-sweep did not finish within #{DEADLINE} seconds")
    end
    [ stdout.read, stderr.read, waiter.value ]
  ensure
    [ stdout, stderr ].each { |io| io&.close }
  end
end
