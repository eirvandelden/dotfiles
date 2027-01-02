#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "shellwords"
require "tmpdir"
require_relative "isolated_git"

# Task 55 clones the herdr-app mods (HERDR_APP_MODS) and layouts (HERDR_APP_LAYOUTS) that packages.conf lists and
# links each into the herdr-app home. A pinned entry (@X.Y.Z) stays detached at its tag; an unpinned one is
# fast-forwarded. These tests run the real script against a local bare repository
# (HERDR_APP_MODS_GIT_BASE) with a stub `herdr-app` first on PATH, in a temporary HOME.
class HerdrAppModsInstallTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  SCRIPT = File.join(REPO_ROOT, "install/tasks/55_install_herdr_app_mods.sh")
  ENTRY = "space-folders=jankeesvw/herdr-space-folders:mods/space-folders".freeze
  FINDER_PIN = "space-finder=eirvandelden/herdr-space-finder@%s:mods/space-finder".freeze
  FINDER = "eirvandelden/herdr-space-finder".freeze
  PORTRAIT = "eirvandelden/herdr-portrait-layout".freeze
  FOLDERS = "jankeesvw/herdr-space-folders".freeze
  GOLDEN = "eirvandelden/herdr-golden-ratio".freeze
  UTILS = File.join(REPO_ROOT, "install/utils.sh")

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
    assert_equal(File.join(mods_dir, "eirvandelden/herdr-space-finder/mods/space-finder"), File.readlink(finder_link))
    portrait_mods = [ mod_link("folder-bar"), mod_link("pane-header"), mod_link("tabs-bottom") ]
    expected = ([ finder_link, link, link, golden_link ] + portrait_mods).map { |path| "check #{path}" }
    assert_equal(expected.sort, stub_calls.sort)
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

  def test_packages_conf_lists_space_finder
    assert_includes(bash_array("HERDR_APP_MODS"), "space-finder=eirvandelden/herdr-space-finder@0.10.0:mods/space-finder")
  end

  def test_packages_conf_lists_golden_ratio
    assert_includes(bash_array("HERDR_APP_MODS"), "golden-ratio=eirvandelden/herdr-golden-ratio@0.1.0:mods/golden-ratio")
  end

  def test_packages_conf_defines_herdr_app_layouts
    assert_equal([ "portrait=eirvandelden/herdr-portrait-layout", "landscape=jankeesvw/herdr-space-folders:main-folders" ],
                 bash_array("HERDR_APP_LAYOUTS"))
  end

  def test_a_fresh_install_links_the_portrait_and_landscape_layouts
    _stdout, stderr, status = run_task

    assert_predicate(status, :success?, stderr)
    clone = File.join(mods_dir, PORTRAIT)
    assert_equal(File.join(clone, "layouts/portrait.json"), File.readlink(layout_link("portrait")))
    assert_equal(File.join(mods_dir, FOLDERS, "layouts/main-folders.json"), File.readlink(layout_link("landscape")))
    %w[folder-bar pane-header tabs-bottom].each do |name|
      assert_equal(File.join(clone, "mods", name), File.readlink(mod_link(name)))
    end
    assert_equal(File.join(mods_dir, GOLDEN, "mods/golden-ratio"), File.readlink(golden_link))
    refute_path_exists(File.join(@home, ".config/herdr-app/layouts/right.json"))
    %w[tabs-right pane-right].each { |name| refute(File.symlink?(mod_link(name)), name) }
  end

  def test_a_layout_runs_the_check_on_each_mod_link
    run_task

    %w[folder-bar pane-header tabs-bottom].each do |name|
      assert_equal(1, stub_calls.count("check #{mod_link(name)}"), name)
    end
  end

  def test_a_layout_entry_with_a_file_links_that_file_under_the_layout_name
    _out, err, status = install_layouts("side=#{FOLDERS}:main-folders")

    assert_predicate(status, :success?, err)
    assert_equal(File.join(mods_dir, FOLDERS, "layouts/main-folders.json"), File.readlink(layout_link("side")))
  end

  def test_a_layout_entry_with_a_file_repoints_an_old_link
    FileUtils.mkdir_p(File.dirname(layout_link("landscape")))
    old = File.join(mods_dir, PORTRAIT, "layouts/landscape.json")
    FileUtils.mkdir_p(File.dirname(old))
    File.write(old, "{}")
    File.symlink(old, layout_link("landscape"))

    _out, err, status = install_layouts("landscape=#{FOLDERS}:main-folders")

    assert_predicate(status, :success?, err)
    assert_equal(File.join(mods_dir, FOLDERS, "layouts/main-folders.json"), File.readlink(layout_link("landscape")))
  end

  def test_a_layout_entry_with_a_missing_file_fails
    _out, err, status = install_layouts("landscape=#{FOLDERS}:absent")

    refute_predicate(status, :success?)
    assert_match(%r{#{FOLDERS}.*layouts/absent\.json}, err)
    refute(File.symlink?(layout_link("landscape")))
  end

  def test_a_layout_entry_with_a_bad_file_fails
    [ "landscape=#{FOLDERS}:", "landscape=#{FOLDERS}:a/b" ].each do |entry|
      _out, err, status = install_layouts(entry)

      refute_predicate(status, :success?, entry)
      assert_match(/expected <name>=<owner>\/<repo>/, err, entry)
    end
  end

  def test_a_pinned_layout_entry_with_a_file_clashes_with_an_unpinned_mod
    _out, err, status = run_functions("herdr_app_pins_agree #{Shellwords.escape(ENTRY)} landscape=#{FOLDERS}@0.1.0:main-folders")

    refute_predicate(status, :success?)
    assert_match(%r{#{FOLDERS}.*none.*0\.1\.0}, err)
  end

  def test_an_unpinned_layout_entry_with_a_file_agrees_with_an_unpinned_mod
    _out, err, status = run_functions("herdr_app_pins_agree #{Shellwords.escape(ENTRY)} landscape=#{FOLDERS}:main-folders")

    assert_predicate(status, :success?, err)
  end

  def test_a_pinned_layout_checks_out_its_tag_detached
    _out, err, status = install_layouts("landscape=#{PORTRAIT}@0.1.0")

    assert_predicate(status, :success?, err)
    assert_equal("0.1.0", describe(PORTRAIT))
    refute(attached?(PORTRAIT), "a pinned clone must stay detached")
    assert_equal(File.join(mods_dir, PORTRAIT, "layouts/landscape.json"), File.readlink(layout_link("landscape")))
  end

  def test_a_pinned_mod_checks_out_its_tag_detached
    run_task

    assert_equal("0.1.0", describe(GOLDEN))
    assert_equal(pins_for(FINDER).first, describe(FINDER))
    refute(attached?(GOLDEN), "a pinned clone must stay detached")
  end

  def test_a_pinned_mod_never_pulls
    run_task
    before = head(GOLDEN)
    push_upstream("mods/golden-ratio/extra.js", "// new", work: "golden_work")

    _stdout, stderr, status = run_task

    assert_predicate(status, :success?, stderr)
    assert_equal(before, head(GOLDEN))
    refute_path_exists(File.join(golden_link, "extra.js"))
  end

  def test_a_pinned_mod_at_its_tag_does_not_fetch
    run_task
    FileUtils.mv(File.join(@base, GOLDEN), File.join(@tmp, "unreachable"))

    _stdout, stderr, status = run_task

    assert_predicate(status, :success?, stderr)
  end

  def test_a_changed_pin_moves_the_clone_to_the_new_tag
    _out, err, status = install_mods(FINDER_PIN % "0.2.0")
    assert_predicate(status, :success?, err)

    _out, err, status = install_mods(FINDER_PIN % "0.1.0")

    assert_predicate(status, :success?, err)
    assert_equal("0.1.0", describe(FINDER))
  end

  def test_an_entry_that_loses_its_pin_returns_to_the_default_branch
    install_mods(FINDER_PIN % "0.1.0")

    _out, err, status = install_mods("space-finder=#{FINDER}:mods/space-finder")

    assert_predicate(status, :success?, err)
    assert(attached?(FINDER), "an unpinned clone sits on its branch")
    assert_equal(pins_for(FINDER).first, describe(FINDER))
  end

  def test_an_unknown_tag_fails_naming_repo_and_tag
    _out, err, status = install_mods(FINDER_PIN % "9.9.9")

    refute_predicate(status, :success?)
    assert_match(%r{#{FINDER} has no tag 9\.9\.9}, err)
  end

  def test_one_repo_with_two_pins_fails_before_any_clone
    _out, err, status = run_functions(
      "herdr_app_pins_agree #{Shellwords.escape(FINDER_PIN % '0.1.0')} landscape=#{FINDER}@0.2.0; install_herdr_app_mods x"
    )

    refute_predicate(status, :success?)
    assert_match(%r{#{FINDER}.*0\.1\.0.*0\.2\.0}, err)
    refute_path_exists(File.join(mods_dir, FINDER))
  end

  def test_a_failed_check_after_a_tag_move_names_the_previous_tag
    install_mods(FINDER_PIN % "0.1.0")

    _out, err, status = install_mods(FINDER_PIN % "0.2.0", check_status: 1)

    refute_predicate(status, :success?)
    assert_match(/Set the pin back to 0\.1\.0/, err)
    refute_match(/ORIG_HEAD/, err)
  end

  def test_a_failed_check_after_moving_off_a_branch_says_to_remove_the_pin
    push_upstream("CHANGELOG", "after 0.2.0", work: "finder_work")
    install_mods("space-finder=#{FINDER}:mods/space-finder")

    _out, err, status = install_mods(FINDER_PIN % "0.2.0", check_status: 1)

    refute_predicate(status, :success?)
    assert_includes(err, "Remove the pin from packages.conf and run the task again. If a restart")
    refute_match(/pin back|ORIG_HEAD|checkout/, err)
  end

  def test_a_failed_check_after_leaving_an_untagged_detached_commit_names_only_the_checkout
    2.times { |n| push_upstream("CHANGELOG", "change #{n}", work: "finder_work") }
    install_mods("space-finder=#{FINDER}:mods/space-finder")
    git(clone(FINDER), "checkout", "--quiet", "--detach", "HEAD~1")
    sha = head(FINDER)[0, 7]

    _out, err, status = install_mods("space-finder=#{FINDER}:mods/space-finder", check_status: 1)

    refute_predicate(status, :success?)
    assert_match(/Go back with: git -C #{Regexp.escape(clone(FINDER))} checkout #{sha}\w*\. If a restart/, err)
    refute_match(/ORIG_HEAD|pin/i, err)
  end

  def test_a_pin_bump_overwrites_a_moved_major_tag
    tag_major("0.1.0")
    install_mods(FINDER_PIN % "0.1.0")
    release_and_move_major("0.99.0")

    _out, err, status = install_mods(FINDER_PIN % "0.99.0")

    assert_predicate(status, :success?, err)
    release = capture(clone(FINDER), "rev-parse", "refs/tags/0.99.0^{commit}")
    assert_equal(release, head(FINDER))
    assert_equal(release, capture(clone(FINDER), "rev-parse", "refs/tags/0^{commit}"))
  end

  def test_a_failed_check_after_a_pin_bump_past_a_moved_major_tag_names_the_previous_release
    tag_major("0.1.0")
    install_mods(FINDER_PIN % "0.1.0")
    release_and_move_major("0.99.0")

    _out, err, status = install_mods(FINDER_PIN % "0.99.0", check_status: 1)

    refute_predicate(status, :success?)
    assert_match(/Set the pin back to 0\.1\.0 in packages\.conf/, err)
    refute_match(/did not move/, err)
  end

  def test_a_failed_check_after_leaving_the_major_tags_release_names_the_release
    release_and_move_major("0.99.0")
    install_mods(FINDER_PIN % "0.99.0")

    _out, err, status = install_mods(FINDER_PIN % "0.1.0", check_status: 1)

    refute_predicate(status, :success?)
    assert_match(/Set the pin back to 0\.99\.0 in packages\.conf/, err)
    refute_match(/Set the pin back to 0 in/, err)
  end

  def test_a_failed_check_without_a_move_names_no_rollback
    install_mods(FINDER_PIN % "0.2.0")

    _out, err, status = install_mods(FINDER_PIN % "0.2.0", check_status: 1)

    refute_predicate(status, :success?)
    assert_match(/did not move/, err)
    refute_match(/ORIG_HEAD|pin back/i, err)
  end

  def test_a_layout_without_its_json_fails_naming_repo_and_file
    _out, err, status = install_layouts("nope=#{FINDER}@0.2.0")

    refute_predicate(status, :success?)
    assert_match(%r{#{FINDER}.*layouts/nope\.json}, err)
    refute(File.symlink?(File.join(@home, ".config/herdr-app/layouts/nope.json")))
  end

  def test_a_layout_refuses_a_foreign_file_at_the_layout_link
    FileUtils.mkdir_p(File.dirname(layout_link("landscape")))
    File.write(layout_link("landscape"), "{}")

    _stdout, stderr, status = run_task

    refute_predicate(status, :success?)
    assert_match(/landscape\.json/, stderr)
    refute(File.symlink?(layout_link("landscape")), "the foreign file was replaced")
  end

  def test_a_layout_refuses_a_foreign_folder_at_a_mod_link
    FileUtils.mkdir_p(mod_link("folder-bar"))

    _stdout, stderr, status = run_task

    refute_predicate(status, :success?)
    assert_match(/folder-bar/, stderr)
    refute(File.symlink?(mod_link("folder-bar")), "the foreign folder was replaced")
    refute(File.symlink?(layout_link("portrait")), "the layout link came before the refusal")
  end

  def test_a_second_pinned_run_changes_nothing
    run_task
    before = snapshot([ GOLDEN, FINDER ])

    run_task

    assert_equal(before, snapshot([ GOLDEN, FINDER ]))
  end

  def test_a_second_layout_run_changes_nothing
    run_task
    before = snapshot([ PORTRAIT, FOLDERS ])

    run_task

    assert_equal(before, snapshot([ PORTRAIT, FOLDERS ]))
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
  def link = mod_link("space-folders")
  def finder_link = mod_link("space-finder")
  def golden_link = mod_link("golden-ratio")
  def mod_link(name) = File.join(@home, ".config/herdr-app/mods", name)
  def layout_link(name) = File.join(@home, ".config/herdr-app/layouts/#{name}.json")

  def clone(repository) = File.join(mods_dir, repository)
  def head(repository) = capture(clone(repository), "rev-parse", "HEAD")
  def describe(repository) = capture(clone(repository), "describe", "--tags", "--exact-match")
  def attached?(repository) = system(IsolatedGit::ENVIRONMENT, "git", "-C", clone(repository), "symbolic-ref", "-q", "HEAD", out: File::NULL)

  def snapshot(repositories)
    links = Dir.glob(File.join(@home, ".config/herdr-app/**/*"), File::FNM_DOTMATCH).select { |path| File.symlink?(path) }
    heads = repositories.map { |repository| [ head(repository), capture(clone(repository), "reflog") ] }
    [ links.to_h { |path| [ path, File.readlink(path) ] }, heads ]
  end

  def capture(directory, *arguments)
    stdout, = Open3.capture2(IsolatedGit::ENVIRONMENT, "git", "-C", directory, *arguments, err: File::NULL)
    stdout.strip
  end

  def install_mods(*entries, check_status: 0)
    run_functions("install_herdr_app_mods #{entries.shelljoin}", check_status: check_status)
  end

  def install_layouts(*entries, check_status: 0)
    run_functions("install_herdr_app_layouts #{entries.shelljoin}", check_status: check_status)
  end

  def run_functions(body, check_status: 0)
    write_stub
    Open3.capture3(task_env(check_status: check_status), "/bin/bash", "-c", %(set -euo pipefail; source "#{UTILS}"; #{body}))
  end

  def write_stub
    File.write(File.join(@bin, "herdr-app"), "#!/bin/sh\necho \"$*\" >> \"$STUB_LOG\"\nexit \"$STUB_CHECK_STATUS\"\n")
    FileUtils.chmod(0o755, File.join(@bin, "herdr-app"))
  end

  def task_env(check_status: 0, stub: true)
    IsolatedGit::ENVIRONMENT.merge(
      "PATH" => [ (@bin if stub), "/usr/bin", "/bin" ].compact.join(":"), "HOME" => @home, "STUB_LOG" => log_path,
      "STUB_CHECK_STATUS" => check_status.to_s, "HERDR_APP_HOME" => nil,
      "HERDR_APP_MODS_GIT_BASE" => @base, "HERDR_APP_MODS_DIR" => mods_dir
    )
  end
  def log_path = File.join(@tmp, "herdr-app.log")

  def stub_calls
    File.exist?(log_path) ? File.readlines(log_path, chomp: true) : []
  end

  def run_task(check_status: 0, stub: true)
    write_stub if stub
    Open3.capture3(task_env(check_status: check_status, stub: stub), "/bin/bash", SCRIPT)
  end

  def make_upstream
    make_bare(FOLDERS, %w[mods/space-folders/mod.json layouts/main-folders.json], work: "upstream_work")
    make_bare(FINDER, [ "mods/space-finder/mod.json" ], work: "finder_work", tags: %w[0.1.0 0.2.0])
    make_bare(GOLDEN, [ "mods/golden-ratio/mod.json" ], work: "golden_work")
    make_bare(PORTRAIT, %w[layouts/portrait.json layouts/landscape.json mods/folder-bar/mod.json mods/pane-header/mod.json
                           mods/tabs-bottom/mod.json], work: "portrait_work", tags: %w[0.1.0])
  end

  # Every pin that packages.conf names for a repository becomes a tag, so editing a pin never turns the suite red.
  def pins_for(repository)
    entries = bash_array("HERDR_APP_MODS") + bash_array("HERDR_APP_LAYOUTS")
    entries.filter_map { |entry| entry.split("=", 2).last.split(":").first.split("@", 2) }
           .select { |repo, pin| repo == repository && pin }.map(&:last)
  end

  def make_bare(repository, files, work:, tags: [])
    bare = File.join(@base, repository)
    upstream_work = File.join(@tmp, work)
    FileUtils.mkdir_p(File.dirname(bare))
    git(@tmp, "init", "--quiet", "--initial-branch=main", upstream_work)
    files.each do |file|
      FileUtils.mkdir_p(File.dirname(File.join(upstream_work, file)))
      File.write(File.join(upstream_work, file), "{}")
    end
    git(upstream_work, "add", "-A")
    commit(upstream_work, "initial")
    (tags + pins_for(repository)).uniq.sort_by { |tag| Gem::Version.new(tag) }.each { |tag| tag_release(upstream_work, tag) }
    git(@tmp, "clone", "--quiet", "--bare", upstream_work, bare)
    git(upstream_work, "remote", "add", "origin", bare)
    git(upstream_work, "fetch", "--quiet", "origin")
    git(upstream_work, "branch", "--set-upstream-to=origin/main", "main")
  end

  def tag_release(directory, tag)
    File.write(File.join(directory, "VERSION"), tag)
    git(directory, "add", "-A")
    commit(directory, "release #{tag}")
    git(directory, "tag", tag)
  end

  def push_upstream(path, content, work: "upstream_work")
    upstream_work = File.join(@tmp, work)
    File.write(File.join(upstream_work, path), content)
    git(upstream_work, "add", "-A")
    commit(upstream_work, "more")
    git(upstream_work, "push", "--quiet", "origin", "main")
  end

  def tag_major(release)
    work = File.join(@tmp, "finder_work")
    git(work, "tag", "0", release)
    git(work, "push", "--quiet", "origin", "refs/tags/0")
  end

  def release_and_move_major(release)
    work = File.join(@tmp, "finder_work")
    tag_release(work, release)
    git(work, "tag", "-f", "0")
    git(work, "push", "--quiet", "origin", "main", "refs/tags/#{release}", "+refs/tags/0:refs/tags/0")
  end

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
