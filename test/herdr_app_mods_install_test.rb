#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# Task 55 clones the herdr-app mods that packages.conf lists (HERDR_APP_MODS), fast-forwards them and links each
# into the herdr-app home. These tests run the real script against a local bare repository
# (HERDR_APP_MODS_GIT_BASE) with a stub `herdr-app` first on PATH, in a temporary HOME.
class HerdrAppModsInstallTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  SCRIPT = File.join(REPO_ROOT, "install/tasks/55_install_herdr_app_mods.sh")
  ENTRY = "space-folders=jankeesvw/herdr-space-folders:mods/space-folders".freeze
  ISSUES_ENTRY = "issues=jankeesvw/herdr-issues:mods/issues".freeze
  UPSTREAMS = { "space-folders" => "herdr-space-folders", "issues" => "herdr-issues" }.freeze

  def setup
    @tmp = Dir.mktmpdir("mods-install")
    @bin = File.join(@tmp, "bin")
    FileUtils.mkdir_p(@bin)
    @base = File.join(@tmp, "github")
    @home = File.join(@tmp, "home")
    FileUtils.mkdir_p(@home)
    make_upstream
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_the_task_clones_and_links_a_missing_mod
    stdout, stderr, status = run_task

    assert_predicate(status, :success?, stderr)
    assert_path_exists(File.join(mods_dir, "jankeesvw/herdr-space-folders/mods/space-folders/mod.json"))
    assert_equal(File.join(mods_dir, "jankeesvw/herdr-space-folders/mods/space-folders"), File.readlink(link))
    assert_equal([ "check #{link}", "check #{link_for('issues')}" ], stub_calls)
    assert_equal(File.join(mods_dir, "jankeesvw/herdr-issues/mods/issues"), File.readlink(link_for("issues")))
    assert_match(/restart/, stdout + stderr)
  end

  def test_a_second_run_fast_forwards_and_keeps_the_link
    run_task
    before = File.readlink(link)
    push_upstream("mods/space-folders/extra.js", "// new")

    _stdout, stderr, status = run_task

    assert_predicate(status, :success?, stderr)
    assert_path_exists(File.join(link, "extra.js"))
    assert_equal(before, File.readlink(link))
  end

  def test_a_failed_check_fails_the_task
    _stdout, stderr, status = run_task(check_status: 1)

    refute_predicate(status, :success?)
    assert_match(/space-folders/, stderr)
    assert_match(/ctrl-shift-l/, stderr)
    refute_match(/ORIG_HEAD/, stderr)
  end

  def test_a_failed_check_after_a_pull_names_the_rollback
    run_task
    push_upstream("mods/space-folders/extra.js", "// new")

    _stdout, stderr, status = run_task(check_status: 1)

    refute_predicate(status, :success?)
    assert_match(/reset --hard ORIG_HEAD/, stderr)
  end

  def test_the_task_skips_the_check_without_herdr_app
    stdout, stderr, status = run_task(stub: false)

    assert_predicate(status, :success?, stderr)
    assert_match(/herdr-app is not installed/, stdout + stderr)
    assert_equal(File.join(mods_dir, "jankeesvw/herdr-space-folders/mods/space-folders"), File.readlink(link))
  end

  def test_the_task_refuses_a_foreign_path_at_the_link
    FileUtils.mkdir_p(link)
    File.write(File.join(link, "mine.js"), "// mine")

    _stdout, stderr, status = run_task

    refute_predicate(status, :success?)
    assert_match(/space-folders/, stderr)
    assert_path_exists(File.join(link, "mine.js"))
    refute(File.symlink?(link), "the foreign folder was replaced")
  end

  def test_the_task_refuses_a_link_that_points_elsewhere
    FileUtils.mkdir_p(File.dirname(link))
    File.symlink("/tmp", link)

    _stdout, _stderr, status = run_task

    refute_predicate(status, :success?)
    assert_equal("/tmp", File.readlink(link))
  end

  def test_packages_conf_lists_space_folders
    assert_includes(bash_array("HERDR_APP_MODS"), ENTRY)
  end

  def test_packages_conf_lists_issues
    assert_includes(bash_array("HERDR_APP_MODS"), ISSUES_ENTRY)
  end

  def test_install_sh_runs_the_task_after_stow
    lines = File.readlines(File.join(REPO_ROOT, "install.sh"))
    stow = lines.index { |line| line.include?(%(run_task "50_stow_all.sh")) }
    mods = lines.index { |line| line.include?(%(run_task "55_install_herdr_app_mods.sh")) }

    refute_nil(mods)
    assert_operator(mods, :>, stow)
  end

  def test_the_task_is_executable
    assert_path_exists(SCRIPT)
    assert_predicate(File.stat(SCRIPT), :executable?)
  end

  private

  def mods_dir = File.join(@tmp, "mods")
  def link = link_for("space-folders")
  def link_for(name) = File.join(@home, ".config/herdr-app/mods/#{name}")
  def log_path = File.join(@tmp, "herdr-app.log")

  def stub_calls
    File.exist?(log_path) ? File.readlines(log_path, chomp: true) : []
  end

  def run_task(check_status: 0, stub: true)
    File.write(File.join(@bin, "herdr-app"), "#!/bin/sh\necho \"$*\" >> \"$STUB_LOG\"\nexit \"$STUB_CHECK_STATUS\"\n") if stub
    FileUtils.chmod(0o755, File.join(@bin, "herdr-app")) if stub
    env = IsolatedGit::ENVIRONMENT.merge(
      "PATH" => [ (@bin if stub), "/usr/bin", "/bin" ].compact.join(":"), "HOME" => @home, "STUB_LOG" => log_path,
      "STUB_CHECK_STATUS" => check_status.to_s, "HERDR_APP_HOME" => nil,
      "HERDR_APP_MODS_GIT_BASE" => @base, "HERDR_APP_MODS_DIR" => mods_dir
    )
    Open3.capture3(env, "/bin/bash", SCRIPT)
  end

  def make_upstream
    UPSTREAMS.each { |mod, repository| make_upstream_for(mod, repository) }
  end

  def make_upstream_for(mod, repository)
    bare = File.join(@base, "jankeesvw/#{repository}")
    upstream_work = upstream_work(mod)
    FileUtils.mkdir_p(File.dirname(bare))
    git(@tmp, "init", "--quiet", "--initial-branch=main", upstream_work)
    FileUtils.mkdir_p(File.join(upstream_work, "mods/#{mod}"))
    File.write(File.join(upstream_work, "mods/#{mod}/mod.json"), "{}")
    git(upstream_work, "add", "-A")
    commit(upstream_work, "initial")
    git(@tmp, "clone", "--quiet", "--bare", upstream_work, bare)
    git(upstream_work, "remote", "add", "origin", bare)
    git(upstream_work, "fetch", "--quiet", "origin")
    git(upstream_work, "branch", "--set-upstream-to=origin/main", "main")
  end

  # Commits <path>, under mods/<mod>/, in that mod's upstream work folder and pushes it to its bare repository.
  def push_upstream(path, content)
    upstream_work = upstream_work(path[%r{\Amods/([^/]+)/}, 1])
    File.write(File.join(upstream_work, path), content)
    git(upstream_work, "add", "-A")
    commit(upstream_work, "more")
    git(upstream_work, "push", "--quiet", "origin", "main")
  end

  def upstream_work(mod) = File.join(@tmp, "upstream_work_#{mod}")

  def commit(directory, message)
    git(directory, "-c", "user.email=test@example.com", "-c", "user.name=Test", "-c", "commit.gpgsign=false",
        "commit", "--quiet", "-m", message)
  end

  def git(directory, *arguments)
    system(IsolatedGit::ENVIRONMENT, "git", "-C", directory, *arguments, out: File::NULL, exception: true)
  end

  def bash_array(name)
    stdout, stderr, status = Open3.capture3(
      "bash", "-c", %(source "$0"; printf "%s\\n" "${#{name}[@]}"), File.join(REPO_ROOT, "packages.conf")
    )
    raise stderr unless status.success?

    stdout.split("\n")
  end
end
