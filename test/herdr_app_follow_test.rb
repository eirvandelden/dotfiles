#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require_relative "git_fixture"
require_relative "herdr_app_harness"
require_relative "isolated_git"
require File.join(HerdrAppHarness::PANE_LIBRARY, "follow")

# herdr-app-follow runs a command in the worktree of the newest fresh worktree record among the agent terminals of
# its own tab, else in the pane's folder. The herdr-app and hc executables are stubs over a World
# (herdr_app_harness.rb); worktree-create runs for real against a temporary clone.
class HerdrAppFollowTest < Minitest::Test
  include HerdrAppHarness
  include HerdrAppHarness::Fixtures

  FOLLOW = File.join(HerdrAppHarness::REPO_ROOT, "herdr-app/.local/bin/herdr-app-follow")
  CREATE = File.join(HerdrAppHarness::REPO_ROOT, "git/.config/git/worktree-tools/worktree-create")
  # <root>/origin.git (bare, main) and <root>/repo (clone of it with .worktrees excluded).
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

  # A Window over fixed tab rows whose started_at deletes the record at doomed when it reaches the terminal
  # named by after, as a retirement that runs while Follow reads the tab would.
  class RetiringWindow
    def initialize(rows, doomed:, after:)
      @rows = rows
      @doomed = doomed
      @after = after
    end

    def tab_of(_terminal)
      @rows
    end

    def started_at(terminal)
      FileUtils.rm_f(@doomed) if terminal == @after
      Time.at(0)
    end
  end

  def setup
    @enclosing = ORIGIN_AND_CLONE.copy
    @repo = File.join(@enclosing, "repo")
    @worktree_a = make_worktree("a")
    @worktree_b = make_worktree("b")
    # Tab tb1: coordinator t10 (claude, p10), shell t11 (p11), and the launcher's own terminal t12 (p12), right of p10.
    world = default_world(cwd: @repo)
    add_terminal(world, terminal_row("t12", "p12"), terminal("t12", cwd: @repo))
    world[HerdrAppHarness::FOCUS_KEY] = "p12"
    herdr_app_setup(world)
  end

  def teardown
    herdr_app_teardown
    FileUtils.rm_rf(@enclosing)
  end

  def test_a_claude_agents_new_worktree_opens_beside_it
    _stdout, stderr, status = create("x", terminal: "t10")
    assert(status.success?, stderr)

    assert_equal(File.join(File.realpath(@repo), ".worktrees", "x"), follow)
  end

  def test_a_codex_agents_new_worktree_opens_beside_it
    work_world_with_codex_agent
    write_record("t20", @worktree_a, core: "default")
    _stdout, stderr, status = create("y", terminal: "t20", core: "work")
    assert(status.success?, stderr)

    assert_equal(File.join(File.realpath(@repo), ".worktrees", "y"), follow(own: "t12", core: "work"))
  end

  def test_the_newest_record_in_the_tab_wins
    add_second_agent
    write_record("t10", @worktree_a, mtime: Time.now - 60)
    write_record("t13", @worktree_b)

    assert_equal(@worktree_b, follow)
  end

  def test_a_shells_record_never_counts_beside_an_agent
    write_record("t10", @worktree_a, mtime: Time.now - 60)
    write_record("t11", @worktree_b)

    assert_equal(@worktree_a, follow)
  end

  def test_a_tab_without_records_runs_in_the_pane_folder
    assert_equal(pane_folder, follow)
  end

  def test_a_shells_record_in_a_tab_without_agents_runs_in_the_pane_folder
    herdr_app_world_change do |world|
      world["spaces"].first["tabs"].first["terminals"].reject! { |row| row["terminal"] == "t10" }
    end
    write_record("t11", @worktree_a)

    assert_equal(pane_folder, follow)
  end

  def test_a_record_older_than_its_terminal_runs_in_the_pane_folder
    herdr_app_world_change do |world|
      started = ((Time.now.to_f + 3600) * 1000).to_i
      world["terminals"]["t10"] = [ terminal("t10", cwd: @repo, status: agent, created_ms: started) ]
    end
    write_record("t10", @worktree_a)

    assert_equal(pane_folder, follow)
  end

  def test_a_record_of_a_terminal_without_a_start_time_runs_in_the_pane_folder
    herdr_app_world_change do |world|
      world["terminals"]["t10"] = [ terminal("t10", cwd: @repo, status: agent).except("created_ms") ]
    end
    write_record("t10", @worktree_a)

    assert_equal(pane_folder, follow)
  end

  def test_a_record_retired_while_the_tab_is_read_still_answers_a_folder
    write_record("t10", @worktree_a, mtime: Time.now - 60)
    write_record("t13", @worktree_b)
    rows = [ agent_row("t10", "p10"), agent_row("t13", "p13") ]
    window = RetiringWindow.new(rows, doomed: record_path("t10"), after: "t13")

    follow = HerdrAppPane::Follow.new(own: "t12", common_dir: File.join(@repo, ".git"), env: {}, window: window)

    assert_equal(@worktree_b, follow.folder)
  end

  def test_a_vanished_worktree_runs_in_the_pane_folder
    gone = File.join(@enclosing, "gone")
    FileUtils.mkdir_p(gone)
    write_record("t10", gone)
    FileUtils.rm_rf(gone)

    assert_equal(pane_folder, follow)
  end

  def test_an_unreadable_record_runs_in_the_pane_folder
    write_record("t10", @worktree_a)
    File.chmod(0o000, record_path("t10"))

    assert_equal(pane_folder, follow)
  end

  def test_outside_herdr_app_runs_in_the_pane_folder
    write_record("t10", @worktree_a)

    assert_equal(pane_folder, follow(own: nil))
  end

  def test_outside_git_runs_in_the_pane_folder
    write_record("t10", @worktree_a)
    elsewhere = File.realpath(Dir.mktmpdir("elsewhere"))

    assert_equal(elsewhere, follow(chdir: elsewhere))
  ensure
    FileUtils.rm_rf(elsewhere)
  end

  def test_a_refusal_runs_in_the_pane_folder
    herdr_app_world_change { |world| world["fail"] = { "herdr-app ls" => "herdr-app is not running" } }
    write_record("t10", @worktree_a)

    assert_equal(pane_folder, follow)
  end

  def test_it_moves_no_focus
    write_record("t10", @worktree_a)
    follow

    assert_equal("p12", herdr_app_world[HerdrAppHarness::FOCUS_KEY])
    assert_empty(herdr_app_actions("pane.go") + herdr_app_actions("pane.focus"))
  end

  def test_it_runs_the_command_with_its_arguments
    stdout, stderr, status = Open3.capture3(follow_env, FOLLOW, "echo", "a", "b", chdir: @repo)

    assert(status.success?, stderr)
    assert_equal("a b\n", stdout)
  end

  def test_it_needs_a_command
    _stdout, stderr, status = Open3.capture3(follow_env, FOLLOW, chdir: @repo)

    refute(status.success?)
    assert_match(/usage/, stderr)
  end

  private

  # What `pwd -P` prints when the launcher runs it.
  def follow(own: "t12", core: "default", chdir: @repo)
    stdout, stderr, status = Open3.capture3(follow_env(own: own, core: core), FOLLOW, "pwd", "-P", chdir: chdir)
    assert(status.success?, stderr)
    stdout.strip
  end

  # own: nil leaves HC_TERMINAL_ID unset, as outside herdr-app.
  def follow_env(own: "t12", core: "default")
    environment = herdr_app_env(own: own.to_s, core: core)
    own ? environment : environment.merge("HC_TERMINAL_ID" => nil)
  end

  def pane_folder
    File.realpath(@repo)
  end

  def create(name, terminal:, core: "default")
    environment = follow_env(own: terminal, core: core).merge("HOME" => @enclosing)
    Open3.capture3(environment, "ruby", CREATE, "--no-space", name, chdir: @repo)
  end

  def make_worktree(name)
    system("git", "-C", @repo, "worktree", "add", "--quiet", File.join(".worktrees", name), "-b", name, exception: true)
    File.realpath(File.join(@repo, ".worktrees", name))
  end

  def record_path(terminal, core: "default")
    File.join(@repo, ".git", "herdr-app", "worktree-#{core}.#{terminal}")
  end

  def write_record(terminal, worktree, core: "default", mtime: nil)
    path = record_path(terminal, core: core)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "#{worktree}\n")
    File.utime(mtime, mtime, path) if mtime
  end

  # A second agent t13 (pane p13) in the first tab.
  def add_second_agent
    herdr_app_world_change do |world|
      add_terminal(world, agent_row("t13", "p13"), terminal("t13", cwd: @repo, status: agent))
    end
  end

  # The work core of work_world: agent work/t20 (pane work/p20) is a codex, and the launcher's terminal is t12
  # (pane work/p12) in the same tab, right of it. The default core keeps its own t20.
  def work_world_with_codex_agent
    herdr_app_world_change do |world|
      work = work_world(cwd: @repo, work_cwd: @repo)
      tab = work["spaces"][1]["tabs"].first
      tab["terminals"].first["app"] = "codex"
      tab["terminals"] << terminal_row("work/t12", "work/p12")
      work["terminals"]["work/t20"] = [ terminal("t20", cwd: @repo, status: agent("done", app: "codex"), space: "sp3", tab: "tb3") ]
      work["terminals"]["work/t12"] = [ terminal("t12", cwd: @repo, space: "sp3", tab: "tb3") ]
      work[HerdrAppHarness::FOCUS_KEY] = "work/p12"
      world.replace(work)
    end
  end
end
