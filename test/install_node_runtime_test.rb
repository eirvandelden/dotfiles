#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# install_node_runtime links Homebrew's Node into ~/.nodes/node-<version>. These tests source the real
# install/utils.sh against a scratch $HOME, a fake `brew` and a `node-build` that fails when called.
class InstallNodeRuntimeTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  UTILS = File.join(REPO_ROOT, "install/utils.sh")

  def setup
    @tmp = File.realpath(Dir.mktmpdir("node-runtime"))
    @home = File.join(@tmp, "home")
    @keg = File.join(@tmp, "keg")
    @bin = File.join(@tmp, "bin")
    @calls = File.join(@tmp, "calls.log")
    [ File.join(@home, ".nodes"), File.join(@keg, "bin"), @bin ].each { |dir| FileUtils.mkdir_p(dir) }
    File.write(File.join(@home, ".node-version"), "26\n")
    write_script(File.join(@keg, "bin/node"), "echo v26.13.1")
    write_script(File.join(@bin, "node-build"), 'echo "node-build $*" >> "$CALLS"; exit 1')
    write_brew(installed: true, install_ok: true)
  end

  def teardown
    FileUtils.remove_entry(@tmp)
  end

  def test_links_brew_node_when_missing
    status, = run_install

    assert_predicate(status, :success?)
    assert_equal(@keg, File.realpath(prefix))
    assert_predicate(File.lstat(prefix), :symlink?)
  end

  def test_leaves_a_correct_link_alone
    File.symlink(@keg, prefix)
    before = File.lstat(prefix).ino

    status, out = run_install

    assert_predicate(status, :success?)
    assert_includes(out, "already installed")
    assert_equal(before, File.lstat(prefix).ino)
  end

  def test_never_calls_node_build
    run_install

    refute_includes(calls, "node-build")
    assert_equal([ "bin" ], Dir.children(@keg))
  end

  def test_installs_formula_before_linking
    write_brew(installed: false, install_ok: true)

    status, = run_install

    assert_predicate(status, :success?)
    assert_includes(calls, "brew install node")
    assert_equal(@keg, File.realpath(prefix))
  end

  def test_stops_when_brew_install_fails
    write_brew(installed: false, install_ok: false)

    status, = run_install

    refute_predicate(status, :success?)
    refute_path_exists(prefix)
  end

  def test_dies_when_brew_is_missing
    File.delete(File.join(@bin, "brew"))

    status, _out, err = run_install(path: "#{@bin}:/usr/bin:/bin")

    refute_predicate(status, :success?)
    assert_match(/brew/, err)
  end

  def test_refuses_a_real_directory
    FileUtils.mkdir_p(File.join(prefix, "bin"))

    status, _out, err = run_install

    refute_predicate(status, :success?)
    assert_includes(err, prefix)
    assert_predicate(File.lstat(prefix), :directory?)
    assert_empty(Dir.children(File.join(prefix, "bin")))
  end

  def test_refuses_a_link_elsewhere
    other = File.join(@tmp, "other")
    FileUtils.mkdir_p(other)
    File.symlink(other, prefix)

    status, _out, err = run_install

    refute_predicate(status, :success?)
    assert_includes(err, prefix)
    assert_equal(other, File.readlink(prefix))
  end

  def test_refuses_a_dangling_link
    File.symlink(File.join(@tmp, "gone"), prefix)

    status, _out, err = run_install

    refute_predicate(status, :success?)
    assert_includes(err, prefix)
    assert_equal(File.join(@tmp, "gone"), File.readlink(prefix))
  end

  def test_names_the_missing_formula_for_a_link_to_brews_prefix
    write_brew(installed: false, install_ok: true)
    File.symlink(@keg, prefix)
    FileUtils.rm_rf(@keg)

    status, _out, err = run_install

    refute_predicate(status, :success?)
    assert_includes(err, "brew install node")
    refute_includes(err, "not a link to brew's node")
    refute_includes(calls, "brew install")
  end

  def test_names_reinstall_for_a_link_to_brews_node_that_does_not_run
    write_script(File.join(@keg, "bin/node"), "exit 134")
    File.symlink(@keg, prefix)

    status, _out, err = run_install

    refute_predicate(status, :success?)
    assert_includes(err, "brew reinstall node")
    refute_includes(calls, "brew install")
    refute_includes(calls, "brew reinstall")
  end

  def test_refuses_a_version_brew_does_not_provide
    File.write(File.join(@home, ".node-version"), "24\n")
    other = File.join(@home, ".nodes/node-24")

    status, _out, err = run_install

    refute_predicate(status, :success?)
    refute_path_exists(other)
    assert_match(/24/, err)
    assert_match(/v26\.13\.1/, err)
  end

  def test_accepts_a_full_version_in_brews_major
    File.write(File.join(@home, ".node-version"), "26.13.1\n")

    status, = run_install

    assert_predicate(status, :success?)
    assert_equal(@keg, File.realpath(File.join(@home, ".nodes/node-26.13.1")))
  end

  def test_a_conflict_does_not_install_the_formula
    write_brew(installed: false, install_ok: true)
    FileUtils.mkdir_p(prefix)

    status, = run_install

    refute_predicate(status, :success?)
    refute_includes(calls, "brew install")
  end

  def test_refuses_a_link_to_brew_node_for_another_major
    File.write(File.join(@home, ".node-version"), "24\n")
    link = File.join(@home, ".nodes/node-24")
    File.symlink(@keg, link)

    status, out, err = run_install

    refute_predicate(status, :success?)
    refute_includes(out, "already installed")
    assert_match(/v26\.13\.1/, err)
  end

  def test_linux_accepts_the_node_of_the_nix_profile_and_never_calls_brew
    status, out, err = run_ensure(os: "SteamOS", path: "#{File.join(@keg, "bin")}:#{@bin}:/usr/bin:/bin")

    assert_predicate(status, :success?, err)
    assert_includes(out, "provided by the Nix profile: v26.13.1")
    refute_includes(calls, "brew")
    refute_path_exists(prefix)
  end

  def test_linux_refuses_a_wrong_major_and_names_the_package_list
    File.write(File.join(@home, ".node-version"), "24\n")

    status, _out, err = run_ensure(os: "Debian", path: "#{File.join(@keg, "bin")}:#{@bin}:/usr/bin:/bin")

    refute_predicate(status, :success?)
    assert_includes(err, "nix/packages.json")
    assert_includes(err, "26.13.1")
    refute_includes(calls, "brew")
  end

  def test_linux_without_node_names_the_nix_task
    status, _out, err = run_ensure(os: "SteamOS", path: "#{@bin}:/usr/bin:/bin")

    refute_predicate(status, :success?)
    assert_includes(err, "21_install_nix_packages.sh")
  end

  def test_macos_still_links_brews_node
    status, = run_ensure(os: "macOS", path: "#{@bin}:#{ENV.fetch("PATH")}")

    assert_predicate(status, :success?)
    assert_equal(@keg, File.realpath(prefix))
  end

  def test_linux_npm_prefix_is_under_home
    out, = Open3.capture2({ "HOME" => @home, "PATH" => ENV.fetch("PATH") }, "bash", "-c",
                          %(source "#{UTILS}"; npm_global_prefix))

    assert_equal("#{@home}/.local/share/npm\n", out)
  end

  def test_the_prefix_matches_the_one_paths_zsh_exports
    paths = File.read(File.join(REPO_ROOT, "zsh/.config/zsh/paths.zsh"))

    assert_includes(paths, "$HOME/.local/share/npm")
  end

  private

  def run_ensure(os:, path:)
    env = { "HOME" => @home, "PATH" => path, "OS" => os, "CALLS" => @calls, "KEG" => @keg, "STATE" => File.join(@tmp, "state") }
    script = %(source "#{UTILS}"; OS=#{os}; ensure_node_runtime "#{@home}/.node-version")
    out, err, status = Open3.capture3(env, "bash", "-c", script)
    [ status, out, err ]
  end

  def prefix = File.join(@home, ".nodes/node-26")

  def calls = File.exist?(@calls) ? File.read(@calls) : ""

  def run_install(path: "#{@bin}:#{ENV.fetch("PATH")}")
    env = { "HOME" => @home, "PATH" => path, "CALLS" => @calls, "KEG" => @keg, "STATE" => File.join(@tmp, "state") }
    script = %(source "#{UTILS}"; install_node_runtime "#{@home}/.node-version")
    out, err, status = Open3.capture3(env, "bash", "-c", script)
    [ status, out, err ]
  end

  def write_brew(installed:, install_ok:)
    FileUtils.rm_f(File.join(@tmp, "state"))
    FileUtils.touch(File.join(@tmp, "state")) if installed
    write_script(File.join(@bin, "brew"), <<~SH)
      case "$1 $2" in
        "--prefix node") echo "$KEG" ;;
        "list --formula") [ -e "$STATE" ] ;;
        "install node") echo "brew install node" >> "$CALLS"; #{install_ok ? 'touch "$STATE"' : "exit 1"} ;;
      esac
    SH
  end

  def write_script(path, body)
    File.write(path, "#!/bin/sh\n#{body}\n")
    File.chmod(0o755, path)
  end
end
