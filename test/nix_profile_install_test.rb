#!/usr/bin/env ruby
require "minitest/autorun"
require_relative "isolated_git"
require_relative "nix_install_harness"

# Task 21 adds the flake's package environment to the user's Nix profile on Linux, upgrades it on a
# rerun, and refuses a profile element that came from another checkout or a flake git does not track.
class NixProfileInstallTest < Minitest::Test
  include NixInstallHarness

  TASK = "21_install_nix_packages.sh".freeze

  def setup = setup_install_harness

  def teardown = teardown_install_harness

  def test_linux_machine_without_the_element_gets_it_added
    nix_present!

    status, out, err = run_task(TASK)

    assert_predicate(status, :success?, err)
    assert_includes(calls, "nix profile add #{REPO_ROOT}#dotfiles")
    assert_includes(out, "nix: adding the dotfiles package environment")
  end

  def test_second_run_upgrades_and_adds_nothing
    nix_present!
    profile_element!("git+file://#{REPO_ROOT}")

    status, = run_task(TASK)

    assert_predicate(status, :success?)
    assert_includes(calls, "nix profile upgrade dotfiles")
    refute(calls.any? { |line| line.start_with?("nix profile add") })
  end

  def test_element_from_another_checkout_stops_the_task
    nix_present!
    profile_element!("git+file:///gone/worktree")

    status, _out, err = run_task(TASK)

    refute_predicate(status, :success?)
    assert_includes(err, "/gone/worktree")
    assert_includes(err, REPO_ROOT)
    assert_includes(err, "nix profile remove dotfiles")
    refute(calls.any? { |line| line.start_with?("nix profile add", "nix profile upgrade", "nix profile remove") })
  end

  def test_an_untracked_flake_stops_the_task
    nix_present!
    foreign_flake_untracked!

    status, _out, err = run_task(TASK)

    refute_predicate(status, :success?)
    assert_includes(err, " add flake.nix")
    refute(calls.any? { |line| line.start_with?("nix profile add") })
  end

  def test_a_stopped_nix_daemon_stops_the_task
    nix_present!
    service_inactive!

    status, _out, err = run_task(TASK)

    refute_predicate(status, :success?)
    assert_includes(err, "sudo systemctl enable --now nix-daemon.socket")
  end

  def test_macos_skips_the_task
    status, out, = run_task(TASK, kernel: "Darwin")

    assert_predicate(status, :success?)
    assert_includes(out, "skipping")
    refute(calls.any? { |line| line.start_with?("nix ") })
  end

  def test_debian_takes_the_nix_path
    nix_present!

    status, = run_task(TASK, distro: "debian")

    assert_predicate(status, :success?)
    assert_includes(calls, "nix profile add #{REPO_ROOT}#dotfiles")
    refute(calls.any? { |line| line.match?(/\A(apt-get|brew) /) })
  end

  def test_nix_flake_tracked_refuses_an_untracked_flake_in_a_real_repository
    repo = File.join(@tmp, "repo")
    FileUtils.mkdir_p(File.join(repo, "nix"))
    %w[flake.nix flake.lock nix/packages.json nix/rv.nix].each { |name| File.write(File.join(repo, name), "{}") }
    env = IsolatedGit::ENVIRONMENT
    Open3.capture3(env, "git", "-C", repo, "init", "-q")

    status, _out, err = run_function("nix_flake_tracked #{repo}", real_git: true)

    refute_predicate(status, :success?)
    assert_includes(err, " add flake.nix")
  end

  def test_nix_flake_tracked_accepts_tracked_files_in_a_real_repository
    repo = File.join(@tmp, "repo")
    FileUtils.mkdir_p(File.join(repo, "nix"))
    %w[flake.nix flake.lock nix/packages.json nix/rv.nix].each { |name| File.write(File.join(repo, name), "{}") }
    Open3.capture3(IsolatedGit::ENVIRONMENT, "git", "-C", repo, "init", "-q")
    Open3.capture3(IsolatedGit::ENVIRONMENT, "git", "-C", repo, "add", ".")

    status, _out, err = run_function("nix_flake_tracked #{repo}", real_git: true)

    assert_predicate(status, :success?, err)
  end
end
