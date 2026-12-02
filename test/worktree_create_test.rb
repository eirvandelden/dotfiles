#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require_relative "git_fixture"
require_relative "herdr_app_harness"
require_relative "isolated_git"

# worktree-create sweeps merged/gone worktrees, then creates a fresh one off origin's default
# branch. It shells out to git, gh (PR state) and, inside herdr, worktree-pane — all stubbed.
class WorktreeCreateTest < Minitest::Test
  SCRIPT = File.expand_path("../git/.config/git/worktree-tools/worktree-create", __dir__)
  # A job a non-interactive shell starts in the background inherits SIGINT as ignored, and a
  # shell cannot undo that for its children; Ruby can. A terminal leaves SIGINT at its default.
  RESTORE_SIGINT = 'trap("INT", "SYSTEM_DEFAULT"); exec("ruby", *ARGV)'.freeze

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
    @stub_bin = Dir.mktmpdir
    @state_home = Dir.mktmpdir
    @gh_stub_bin = Dir.mktmpdir
    install_gh_stub
    install_herdr_stub
    install_rex_stub
    install_git_recorder
    @origin, @repo = origin_and_clone
  end

  def teardown
    stop_waiter
    FileUtils.rm_rf([ @enclosing, @stub_bin, @gh_stub_bin, @state_home ])
  end

  def test_creates_a_worktree_off_the_default_branch_and_prints_its_path
    stdout, stderr, status = run_script("feature")

    assert(status.success?, stderr)
    path = stdout.strip
    assert_equal(File.join(File.realpath(@repo), ".worktrees", "feature"), path)
    assert(File.directory?(path))
    assert_equal("feature", git(path, "rev-parse", "--abbrev-ref", "HEAD").strip)
  end

  def test_inside_herdr_it_opens_a_pane_rooted_in_the_new_worktree
    run_script("feature")

    path = File.join(@repo, ".worktrees", "feature")
    assert_includes(herdr_calls,
                    "pane split --current --direction down --cwd #{File.realpath(path)} --no-focus")
  end

  def test_inside_herdr_it_records_the_new_worktree_for_the_calling_pane
    stdout, stderr, status = run_script("feature", herdr_pane_id: "w1:pA")

    assert(status.success?, stderr)
    assert_equal({ "terminal_id" => "term_stub", "path" => stdout.strip }, recorded("w1_pA"))
  end

  def test_the_terminal_id_comes_from_the_herdr_named_in_herdr_bin_path
    elsewhere = File.join(@enclosing, "elsewhere-herdr")
    File.write(elsewhere, <<~'STUB')
      #!/usr/bin/env ruby
      require "json"
      puts JSON.generate({ result: { pane: { terminal_id: "term_elsewhere" } } }) if ARGV[0..1] == [ "pane", "get" ]
    STUB
    FileUtils.chmod(0o755, elsewhere)

    stdout, stderr, status = run_script("feature", herdr_pane_id: "w1:pA", herdr_bin_path: elsewhere)

    assert(status.success?, stderr)
    assert_equal({ "terminal_id" => "term_elsewhere", "path" => stdout.strip }, recorded("w1_pA"))
  end

  def test_records_the_worktree_for_a_rex_block
    stdout, stderr, status = run_rex_script("feature")

    assert(status.success?, stderr)
    assert_equal({ "terminal_id" => "", "path" => stdout.strip }, recorded("rex_blkA"))
  end

  def test_herdr_wins_over_rex_when_recording_the_worktree
    stdout, stderr, status = run_rex_script("feature", herdr: true)

    assert(status.success?, stderr)
    assert_equal({ "terminal_id" => "term_stub", "path" => stdout.strip }, recorded("w1_pA"))
    refute(File.exist?(File.join(@state_home, "worktree-tools", "agent-worktrees", "rex_blkA")))
  end

  def test_a_record_that_cannot_be_written_still_prints_the_worktree_path_with_a_warning
    FileUtils.mkdir_p(File.join(@state_home, "worktree-tools", "agent-worktrees", "w1_pA"))

    stdout, stderr, status = run_script("feature", herdr_pane_id: "w1:pA")

    assert(status.success?, stderr)
    assert_equal(File.realpath(File.join(@repo, ".worktrees", "feature")), File.realpath(stdout.strip))
    assert_match(/worktree-create: .*record/, stderr)
  end

  def test_reusing_a_worktree_replaces_the_panes_record
    run_script("first", herdr_pane_id: "w1:pA")
    add_worktree("feature", from: "origin/main")

    stdout, stderr, status = run_script("feature", herdr_pane_id: "w1:pA")

    assert(status.success?, stderr)
    assert_equal(File.realpath(File.join(@repo, ".worktrees", "feature")), stdout.strip)
    assert_equal(stdout.strip, recorded("w1_pA").fetch("path"))
  end

  def test_no_pane_flag_still_records_the_worktree
    stdout, stderr, status = run_script("feature", extra_args: [ "--no-pane" ], herdr_pane_id: "w1:pA")

    assert(status.success?, stderr)
    assert_equal(stdout.strip, recorded("w1_pA").fetch("path"))
  end

  def test_outside_herdr_nothing_is_recorded
    _stdout, stderr, status = run_script("feature")

    assert(status.success?, stderr)
    assert_empty(Dir.glob(File.join(@state_home, "**", "*")).select { |entry| File.file?(entry) })
  end

  def test_no_pane_flag_skips_opening_a_pane
    run_script("feature", extra_args: [ "--no-pane" ])

    assert_empty(herdr_calls)
  end

  def test_no_space_flag_opens_no_pane_in_herdr
    run_script("feature", extra_args: [ "--no-space" ])

    assert_empty(herdr_calls)
  end

  def test_no_space_flag_still_records_the_worktree
    stdout, stderr, status = run_script("feature", extra_args: [ "--no-space" ], herdr_pane_id: "w1:pA")

    assert(status.success?, stderr)
    assert_equal(stdout.strip, recorded("w1_pA").fetch("path"))
  end

  def test_no_space_flag_is_recognised_before_the_name_too
    stdout, stderr, status = run_script("feature", extra_args: [ "--no-space" ], name_after_flag: true)

    assert(status.success?, stderr)
    assert_equal(File.join(File.realpath(@repo), ".worktrees", "feature"), stdout.strip)
    assert_empty(herdr_calls)
  end

  def test_no_space_wins_over_no_pane
    stdout, stderr, status = run_script("feature", extra_args: [ "--no-pane", "--no-space" ])

    assert(status.success?, stderr)
    assert_equal(File.join(File.realpath(@repo), ".worktrees", "feature"), stdout.strip)
    assert_empty(herdr_calls)
  end

  def test_sweep_closes_the_pane_rooted_in_a_merged_worktree_before_removing_it
    add_worktree("merged-branch", from: "origin/main")
    merged = File.join(@repo, ".worktrees", "merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    run_script("feature", pane_cwd: File.realpath(merged))

    refute(File.directory?(File.join(@repo, ".worktrees", "merged-branch")))
    refute(branch?(@repo, "merged-branch"))
    assert_includes(herdr_calls, "pane close w1:pQ")

    close_index = order_calls.index("herdr: pane close w1:pQ")
    remove_index = order_calls.index { |call| call.match?(/\Agit: (-c \S+ )?worktree remove/) }
    assert(close_index, order_calls.join("\n"))
    assert(remove_index, order_calls.join("\n"))
    assert_operator(close_index, :<, remove_index)
  end

  def test_a_dirty_worktree_is_kept
    add_worktree("dirty-branch", from: "origin/main")
    dirty = File.join(@repo, ".worktrees", "dirty-branch")
    commit(dirty, "more work")
    File.write(File.join(dirty, "scratch.txt"), "uncommitted")
    write_gh_states("dirty-branch" => "MERGED")

    run_script("feature")

    assert(File.directory?(dirty))
  end

  def test_a_worktree_with_an_open_pr_is_kept
    add_worktree("open-pr-branch", from: "origin/main")
    commit(File.join(@repo, ".worktrees", "open-pr-branch"), "more work")
    write_gh_states("open-pr-branch" => "OPEN")

    run_script("feature")

    assert(File.directory?(File.join(@repo, ".worktrees", "open-pr-branch")))
  end

  def test_a_fresh_worktree_with_no_pr_yet_is_kept
    add_worktree("fresh-branch", from: "origin/main")

    run_script("feature")

    assert(File.directory?(File.join(@repo, ".worktrees", "fresh-branch")))
  end

  def test_refuses_and_prints_nothing_when_git_worktree_add_fails
    git(@repo, "branch", "feature")

    stdout, stderr, status = run_script("feature")

    refute(status.success?)
    assert_empty(stdout)
    assert_match(/already exists|worktree add/i, stderr)
  end

  def test_prunes_a_manually_deleted_worktrees_administrative_files_so_the_path_can_be_reused
    add_worktree("feature", from: "origin/main", branch: "something-else")
    FileUtils.rm_rf(File.join(@repo, ".worktrees", "feature"))

    stdout, stderr, status = run_script("feature")

    assert(status.success?, stderr)
    assert(File.directory?(stdout.strip))
  end

  def test_a_pane_with_an_agent_is_named_on_stderr_during_the_sweep
    add_worktree("merged-branch", from: "origin/main")
    merged = File.join(@repo, ".worktrees", "merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")

    _, stderr, = run_script("feature", pane_cwd: File.realpath(merged), pane_agent: "claude")

    assert_match(/w1:pQ/, stderr)
  end

  def test_no_pane_flag_is_recognised_before_the_name_too
    stdout, stderr, status = run_script("feature", extra_args: [ "--no-pane" ], name_after_flag: true)

    assert(status.success?, stderr)
    assert_equal(File.join(File.realpath(@repo), ".worktrees", "feature"), stdout.strip)
    assert_empty(herdr_calls)
  end

  def test_creates_the_worktree_at_the_repository_root_even_when_run_from_a_subdirectory
    subdirectory = File.join(@repo, "sub")
    FileUtils.mkdir_p(subdirectory)

    stdout, stderr, status = run_script("feature", chdir: subdirectory)

    assert(status.success?, stderr)
    assert_equal(File.join(File.realpath(@repo), ".worktrees", "feature"), stdout.strip)
  end

  def test_refuses_an_empty_name
    _, stderr, status = run_script("")

    refute(status.success?)
    assert_match(/name/i, stderr)
  end

  def test_refuses_when_worktrees_is_not_ignored
    FileUtils.rm_f(File.join(@repo, ".git", "info", "exclude"))
    system("git", "-C", @repo, "config", "--unset-all", "core.excludesFile", err: File::NULL)

    _, stderr, status = run_script("feature")

    refute(status.success?)
    assert_match(/\.worktrees/, stderr)
  end

  def test_runs_worktree_init_when_the_alias_exists
    marker = File.join(@enclosing, "worktree-init-ran-in.txt")
    stub_script = File.join(@stub_bin, "record-worktree-init")
    File.write(stub_script, "#!/bin/sh\npwd > #{marker}\n")
    FileUtils.chmod(0o755, stub_script)
    system("git", "-C", @repo, "config", "alias.worktree-init", "!#{stub_script}") ||
      raise("git config failed")

    run_script("feature")

    assert_equal(File.realpath(File.join(@repo, ".worktrees", "feature")),
                 File.read(marker).strip)
  end

  def test_runs_nothing_when_the_alias_is_absent
    run_script("feature")

    refute(File.exist?(File.join(@enclosing, "worktree-init-ran-in.txt")))
  end

  def test_a_clean_worktree_on_a_detached_head_survives_the_sweep_even_when_origin_moved_on
    add_worktree("detached-branch", from: "origin/main")
    detached = File.join(@repo, ".worktrees", "detached-branch")
    commit(detached, "unique work")
    git(detached, "checkout", "--quiet", "--detach", "HEAD")
    advance_origin_main

    _, stderr, = run_script("feature")

    assert(File.directory?(detached))
    assert_match(/detached HEAD, left alone/, stderr)
  end

  def test_without_gh_on_path_worktree_create_still_succeeds
    add_worktree("clean-branch", from: "origin/main")

    stdout, stderr, status = run_script("feature", without_gh: true)

    assert(status.success?, stderr)
    assert(File.directory?(stdout.strip))
  end

  def test_creates_the_worktree_under_the_main_checkouts_worktrees_even_from_inside_a_linked_worktree
    add_worktree("caller-branch", from: "origin/main")
    caller_worktree = File.join(@repo, ".worktrees", "caller-branch")

    stdout, stderr, status = run_script("feature", chdir: caller_worktree)

    assert(status.success?, stderr)
    assert_equal(File.join(File.realpath(@repo), ".worktrees", "feature"), stdout.strip)
  end

  def test_creates_the_worktree_inside_a_submodule_checkout_not_its_git_directory
    submodule = add_submodule("child")

    stdout, stderr, status = run_script("feature", chdir: submodule, extra_args: [ "--no-pane" ])

    assert(status.success?, stderr)
    assert_equal(File.join(File.realpath(submodule), ".worktrees", "feature"), stdout.strip)
  end

  def test_creates_the_worktree_inside_a_submodules_checkout_even_from_one_of_its_own_linked_worktrees
    submodule = add_submodule("child")
    linked = File.join(submodule, ".worktrees", "one")
    git(submodule, "worktree", "add", "--quiet", File.join(".worktrees", "one"), "-b", "one", "origin/main")

    stdout, stderr, status = run_script("feature", chdir: linked, extra_args: [ "--no-pane" ])

    assert(status.success?, stderr)
    assert_equal(File.join(File.realpath(submodule), ".worktrees", "feature"), stdout.strip)
  end

  def test_reuses_an_existing_worktree_already_on_the_target_branch
    add_worktree("feature", from: "origin/main")
    existing = File.join(@repo, ".worktrees", "feature")

    stdout, stderr, status = run_script("feature")

    assert(status.success?, stderr)
    assert_equal(File.realpath(existing), stdout.strip)
    assert_match(/reusing existing worktree/, stderr)
    assert_empty(git_calls.grep(/\Aworktree add /))
    assert_includes(herdr_calls,
                    "pane split --current --direction down --cwd #{File.realpath(existing)} --no-focus")
  end

  def test_a_reused_worktree_is_not_swept_even_when_origin_moved_on
    add_worktree("foo", from: "origin/main")
    foo = File.join(@repo, ".worktrees", "foo")
    original_head = git(foo, "rev-parse", "HEAD").strip
    advance_origin_main

    stdout, stderr, status = run_script("foo", extra_args: [ "--no-pane" ])

    assert(status.success?, stderr)
    assert_match(/reusing existing worktree/, stderr)
    assert_equal(File.realpath(foo), stdout.strip)
    assert_equal(original_head, git(foo, "rev-parse", "HEAD").strip)
    assert_empty(git_calls.grep(/\A(-c \S+ )?worktree remove /))
    assert_empty(herdr_calls.grep(/\Apane close /))
  end

  def test_a_never_pushed_worktree_survives_the_sweep_after_origin_moved_on
    add_worktree("never-pushed", from: "origin/main")
    never_pushed = File.join(@repo, ".worktrees", "never-pushed")
    advance_origin_main

    _, stderr, status = run_script("feature")

    assert(status.success?, stderr)
    assert(File.directory?(never_pushed))
    assert(branch?(@repo, "never-pushed"))
  end

  def test_a_branch_pushed_under_its_own_name_goes_once_origin_holds_its_work
    add_worktree("pushed", from: "origin/main")
    pushed = File.join(@repo, ".worktrees", "pushed")
    commit(pushed, "pushed work")
    git(pushed, "push", "--quiet", "-u", "origin", "pushed")
    git(@repo, "push", "--quiet", "origin", "pushed:main")
    advance_origin_main

    _, stderr, status = run_script("feature")

    assert(status.success?, stderr)
    refute(File.directory?(pushed))
    refute(branch?(@repo, "pushed"))
  end

  def test_waits_for_a_running_sweep_before_it_fetches_or_creates
    lock = File.join(@repo, ".git", "worktree-sweep.lock")
    File.open(lock, File::RDWR | File::CREAT) do |file|
      file.flock(File::LOCK_EX)
      @waiter = waiter = Process.detach(Process.spawn(create_environment, "ruby", SCRIPT, "feature", "--no-pane",
                                                      chdir: @repo, out: File::NULL, err: File::NULL))
      # Its last git call before it takes the lock finds the lock file's directory.
      deadline = Time.now + 20
      sleep 0.05 until git_calls.any? { |call| call.include?("--git-common-dir") } || Time.now > deadline
      refute_operator(Time.now, :>, deadline, "worktree-create never reached the lock")
      sleep 0.5
      assert(waiter.alive?, "worktree-create must wait while a sweep holds the lock")
      refute(File.directory?(File.join(@repo, ".worktrees", "feature")))
      assert_empty(git_calls.grep(/\Afetch /), "worktree-create must not fetch while a sweep holds the lock")
    end

    deadline = Time.now + 60
    sleep 0.1 while @waiter.alive? && Time.now < deadline
    refute(@waiter.alive?, "worktree-create did not finish after the lock was released")
    assert(File.directory?(File.join(@repo, ".worktrees", "feature")))
  end

  def test_says_that_it_waits_for_a_running_sweep
    lock = File.join(@repo, ".git", "worktree-sweep.lock")
    stderr_log = File.join(@enclosing, "create-stderr.log")
    File.open(lock, File::RDWR | File::CREAT) do |file|
      file.flock(File::LOCK_EX)
      @waiter = Process.detach(Process.spawn(create_environment, "ruby", SCRIPT, "feature", "--no-pane",
                                             chdir: @repo, out: File::NULL, err: stderr_log))
      deadline = Time.now + 20
      sleep 0.05 until File.read(stderr_log).include?("waiting for a running worktree sweep") || Time.now > deadline
      assert_includes(File.read(stderr_log), "worktree-create: waiting for a running worktree sweep to finish")
    end

    deadline = Time.now + 60
    sleep 0.1 while @waiter.alive? && Time.now < deadline
    refute(@waiter.alive?, "worktree-create did not finish after the lock was released")
  end

  # Only the background sweep has a time limit: worktree-create's own fetch runs as long as it
  # takes, as before.
  def test_a_fetch_slower_than_the_sweep_time_limit_still_brings_origin_main_up_to_date
    advance_origin_main
    environment = create_environment.merge("GIT_FETCH_DELAY" => "2", "WORKTREE_TOOLS_TIME_LIMIT" => "1")

    stdout, stderr, status = Open3.capture3(environment, "ruby", SCRIPT, "feature", "--no-pane", chdir: @repo)

    assert(status.success?, stderr)
    assert_equal(git(@origin, "rev-parse", "main").strip, git(stdout.strip, "rev-parse", "HEAD").strip)
  end

  # A terminal sends Ctrl-C to its foreground process group; the fetch must be part of it.
  def test_ctrl_c_ends_it_during_a_fetch
    environment = create_environment.merge("GIT_FETCH_DELAY" => "30")
    pid = Process.spawn(environment, "ruby", "-e", RESTORE_SIGINT, SCRIPT, "feature", "--no-pane",
                        chdir: @repo, out: File::NULL, err: File::NULL, pgroup: true)
    @waiter = Process.detach(pid)
    deadline = Time.now + 20
    sleep 0.05 until git_calls.any? { |call| call.start_with?("fetch ") } || Time.now > deadline
    sleep 0.5
    Process.kill("INT", -pid)

    refute_nil(@waiter.join(10), "worktree-create kept running after Ctrl-C")
  ensure
    kill_group(pid) if @waiter&.alive?
  end

  def test_the_shebang_does_not_depend_on_rv_being_on_path
    assert_equal("#!/usr/bin/env ruby\n", File.readlines(SCRIPT).first)
  end

  def test_a_worktree_git_refuses_to_remove_prints_gits_error_and_continues
    add_worktree("merged-branch", from: "origin/main")
    merged = File.join(@repo, ".worktrees", "merged-branch")
    commit(merged, "more work")
    write_gh_states("merged-branch" => "MERGED")
    git(@repo, "worktree", "lock", File.join(".worktrees", "merged-branch"))

    stdout, stderr, status = run_script("feature")

    assert(status.success?, stderr)
    assert(File.directory?(merged))
    assert_match(/cannot remove a locked working tree/, stderr)
    assert(File.directory?(stdout.strip))
  end

  private

  def advance_origin_main
    extra_clone = File.join(@enclosing, "advance")
    hookless_git(@enclosing, "clone", "--quiet", @origin, extra_clone)
    commit(extra_clone, "origin moved on")
    hookless_git(extra_clone, "push", "--quiet", "origin", "main")
  end

  def origin_and_clone
    [ File.join(@enclosing, "origin.git"), File.join(@enclosing, "repo") ]
  end

  def hookless_git(dir, *arguments)
    system("git", "-C", dir, "-c", "core.hooksPath=/dev/null", *arguments) ||
      raise("git #{arguments.join(' ')} failed")
  end

  def commit(dir, message)
    File.write(File.join(dir, "file-#{message.tr(' ', '-')}.txt"), message)
    git(dir, "add", "-A")
    git(dir, "commit", "--quiet", "-m", message)
  end

  def add_worktree(name, from:, branch: name)
    git(@repo, "worktree", "add", "--quiet", File.join(".worktrees", name), "-b", branch, from)
  end

  def add_submodule(name)
    child_origin = File.join(@enclosing, "#{name}.git")
    FileUtils.mkdir_p(child_origin)
    hookless_git(child_origin, "init", "--quiet", "--bare", "--initial-branch=main")

    child_seed = File.join(@enclosing, "#{name}-seed")
    hookless_git(@enclosing, "clone", "--quiet", child_origin, child_seed)
    commit(child_seed, "#{name} initial")
    hookless_git(child_seed, "push", "--quiet", "origin", "main")

    git(@repo, "-c", "protocol.file.allow=always", "submodule", "add", "--quiet", child_origin, name)
    commit(@repo, "add #{name} submodule")

    submodule = File.join(@repo, name)
    submodule_git_dir = git(submodule, "rev-parse", "--absolute-git-dir").strip
    File.write(File.join(submodule_git_dir, "info", "exclude"), ".worktrees\n")
    submodule
  end

  def branch?(repo, name)
    _, status = Open3.capture2("git", "-C", repo, "rev-parse", "--verify", "refs/heads/#{name}", err: File::NULL)
    status.success?
  end

  def git(dir, *arguments)
    output, status = Open3.capture2("git", "-C", dir, "-c", "core.hooksPath=/dev/null",
                                     "-c", "user.email=test@example.com", "-c", "user.name=Test",
                                     *arguments)
    raise("git #{arguments.join(' ')} failed: #{output}") unless status.success?

    output
  end

  def write_gh_states(states)
    File.write(gh_states_file, states.map { |branch, state| "#{branch}=#{state}" }.join("\n"))
  end

  def gh_states_file
    @gh_states_file ||= File.join(@stub_bin, "gh-states.txt")
  end

  def install_gh_stub
    write_gh_states({})
    stub = File.join(@gh_stub_bin, "gh")
    File.write(stub, <<~'RUBY')
      #!/usr/bin/env ruby
      branch = ARGV[2]
      states = File.exist?(ENV["GH_STUB_STATES"].to_s) ? File.readlines(ENV["GH_STUB_STATES"], chomp: true) : []
      line = states.find { |entry| entry.start_with?("#{branch}=") }
      exit 1 unless line

      puts line.split("=", 2).last
    RUBY
    FileUtils.chmod(0o755, stub)
  end

  def install_git_recorder
    recorder = File.join(@stub_bin, "git")
    File.write(recorder, <<~SH)
      #!/bin/sh
      printf '%s\\n' "$*" >> "$GIT_CALL_LOG"
      printf 'git: %s\\n' "$*" >> "$ORDER_LOG"
      if [ "$1" = fetch ] && [ -n "$GIT_FETCH_DELAY" ]; then sleep "$GIT_FETCH_DELAY"; fi
      exec /usr/bin/git "$@"
    SH
    FileUtils.chmod(0o755, recorder)
  end

  def install_herdr_stub
    stub = File.join(@stub_bin, "herdr")
    File.write(stub, <<~'RUBY')
      #!/usr/bin/env ruby
      require "json"

      File.open(ENV.fetch("HERDR_CALL_LOG"), "a") { |file| file.puts(ARGV.join(" ")) }
      File.open(ENV.fetch("ORDER_LOG"), "a") { |file| file.puts("herdr: #{ARGV.join(' ')}") }

      case ARGV[0..1]
      when [ "pane", "list" ]
        cwd = ENV["HERDR_STUB_PANE_CWD"]
        status = ENV["HERDR_STUB_PANE_STATUS"] || "idle"
        agent = ENV["HERDR_STUB_PANE_AGENT"]
        panes = cwd ? [ { pane_id: "w1:pQ", cwd: cwd, agent: agent, agent_status: status } ] : []
        puts JSON.generate({ result: { panes: panes } })
      when [ "pane", "split" ]
        puts JSON.generate({ result: { pane: { pane_id: "w1:pV" } } })
      when [ "pane", "get" ]
        puts JSON.generate({ result: { pane: { pane_id: ARGV[2], terminal_id: "term_stub" } } })
      else
        puts JSON.generate({ result: {} })
      end
    RUBY
    FileUtils.chmod(0o755, stub)
  end

  def run_script(name, extra_args: [], pane_cwd: nil, pane_status: "idle", pane_agent: nil, chdir: @repo,
                 name_after_flag: false, without_gh: false, herdr_pane_id: nil, herdr_bin_path: nil)
    environment = create_environment(without_gh: without_gh).merge(
      "HERDR_PANE_ID" => herdr_pane_id,
      "HERDR_BIN_PATH" => herdr_bin_path,
      "HERDR_STUB_PANE_STATUS" => pane_status
    )
    environment["HERDR_STUB_PANE_CWD"] = pane_cwd if pane_cwd
    environment["HERDR_STUB_PANE_AGENT"] = pane_agent if pane_agent
    arguments = name_after_flag ? [ *extra_args, name ] : [ name, *extra_args ]
    Open3.capture3(environment, "ruby", SCRIPT, *arguments, chdir: chdir)
  end

  # A `rex` that logs its calls and answers `block ls` with no blocks and `split` with a new block.
  def install_rex_stub
    stub = File.join(@stub_bin, "rex")
    File.write(stub, <<~'RUBY')
      #!/usr/bin/env ruby
      require "json"

      File.open(ENV.fetch("REX_CALL_LOG"), "a") { |file| file.puts(ARGV.join(" ")) }
      if ARGV.first(2) == %w[block ls]
        puts JSON.generate(blocks: [])
      elsif ARGV.first == "split"
        puts JSON.generate(anchor_id: "blkA", block_ids: [ "blkV" ], split_ids: [ "s1" ], revision: 1)
      end
    RUBY
    FileUtils.chmod(0o755, stub)
  end

  # Runs worktree-create in a Rex block (REX_SESSION, REX_BLOCK). With herdr: true the block also
  # sits inside a herdr pane, so both environments are set.
  def run_rex_script(name, herdr: false)
    environment = create_environment.merge(
      "HERDR_ENV" => (herdr ? "1" : nil),
      "HERDR_PANE_ID" => (herdr ? "w1:pA" : nil),
      "REX_SESSION" => "S1",
      "REX_BLOCK" => "blkA",
      "REX_CALL_LOG" => File.join(@stub_bin, "rex-calls.log")
    )
    Open3.capture3(environment, "ruby", SCRIPT, name, chdir: @repo)
  end

  def create_environment(without_gh: false)
    HerdrAppHarness::CLEARED_ENV.merge(
      "XDG_STATE_HOME" => @state_home,
      "HERDR_PANE_ID" => nil,
      "HERDR_BIN_PATH" => nil,
      "PATH" => without_gh ? path_without_gh : "#{@stub_bin}:#{@gh_stub_bin}:#{ENV.fetch('PATH')}",
      "HERDR_CALL_LOG" => call_log,
      "GH_STUB_STATES" => gh_states_file,
      "HOME" => @enclosing,
      "HERDR_ENV" => "1",
      "GIT_CALL_LOG" => git_call_log,
      "ORDER_LOG" => order_log
    )
  end

  def recorded(pane_file_name)
    file = File.join(@state_home, "worktree-tools", "agent-worktrees", pane_file_name)
    assert(File.file?(file), "no record at #{file}")
    JSON.parse(File.read(file))
  end

  def path_without_gh
    dirs = ENV.fetch("PATH").split(File::PATH_SEPARATOR)
    dirs.unshift(@stub_bin)
    dirs.reject { |dir| File.executable?(File.join(dir, "gh")) }.join(File::PATH_SEPARATOR)
  end

  def call_log
    @call_log ||= File.join(@stub_bin, "calls.log")
  end

  def herdr_calls
    File.exist?(call_log) ? File.readlines(call_log, chomp: true) : []
  end

  def git_call_log
    @git_call_log ||= File.join(@stub_bin, "git-calls.log")
  end

  def kill_group(pid)
    Process.kill("KILL", -pid) if pid
  rescue Errno::ESRCH
    nil
  end

  # A failed assertion inside the lock block releases the lock, and the waiting process would
  # carry on while teardown deletes its directories.
  def stop_waiter
    return unless @waiter&.alive?

    Process.kill("KILL", @waiter.pid)
    @waiter.join
  end

  def git_calls
    File.exist?(git_call_log) ? File.readlines(git_call_log, chomp: true) : []
  end

  def order_log
    @order_log ||= File.join(@stub_bin, "order.log")
  end

  # herdr and git calls each land in their own log, so their positions can't be compared
  # directly; both stubs also append here, in the order the script actually invoked them.
  def order_calls
    File.exist?(order_log) ? File.readlines(order_log, chomp: true) : []
  end
end
