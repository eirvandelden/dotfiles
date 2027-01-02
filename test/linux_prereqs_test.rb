#!/usr/bin/env ruby
require "minitest/autorun"
require_relative "isolated_git"
require_relative "nix_install_harness"

# On SteamOS and Debian the installer uses Nix only: it installs Nix when /nix is missing, checks the
# daemon, and never runs a command that writes SteamOS's root partition. macOS keeps Homebrew.
class LinuxPrereqsTest < Minitest::Test
  include NixInstallHarness

  ROOT_PARTITION_COMMANDS = %w[pacman yay makepkg steamos-readonly].freeze

  def setup = setup_install_harness

  def teardown = teardown_install_harness

  def test_steamos_without_nix_runs_the_steam_deck_planner
    status, _out, err = run_prereqs(distro: "steamos")

    assert_predicate(status, :success?, err)
    assert_includes(calls, "curl --proto =https --tlsv1.2 -fsSL -o #{installer_path} https://install.determinate.systems/nix")
    assert_includes(calls, "installer install steam-deck --no-confirm")
    assert_includes(calls, "systemctl is-active --quiet nix-daemon.socket")
  end

  def test_debian_without_nix_runs_the_linux_planner
    link_tool("zsh")

    status, _out, err = run_prereqs(distro: "debian")

    assert_predicate(status, :success?, err)
    assert_includes(calls, "installer install linux --no-confirm")
    refute(calls.any? { |line| line.start_with?("apt-get") })
  end

  def test_arch_without_nix_runs_the_linux_planner
    status, = run_prereqs(distro: "arch")

    assert_predicate(status, :success?)
    assert_includes(calls, "installer install linux --no-confirm")
  end

  def test_nix_already_installed_skips_the_installer_and_checks_the_daemon
    nix_present!

    status, = run_prereqs(distro: "steamos")

    assert_predicate(status, :success?)
    assert_equal([ "systemctl is-active --quiet nix-daemon.socket" ], calls)
  end

  def test_a_stopped_daemon_names_the_systemctl_fix
    nix_present!
    service_inactive!

    status, _out, err = run_prereqs(distro: "steamos")

    refute_predicate(status, :success?)
    assert_includes(err, "sudo systemctl enable --now nix-daemon.socket")
  end

  def test_debian_without_zsh_stops_with_the_install_hint
    status, _out, err = run_prereqs(distro: "debian")

    refute_predicate(status, :success?)
    assert_includes(err, "install zsh and curl first")
  end

  def test_missing_curl_stops_before_the_installer
    FileUtils.rm_f(File.join(@bin, "curl"))

    status, _out, err = run_prereqs(distro: "steamos")

    refute_predicate(status, :success?)
    assert_includes(err, "install curl first")
  end

  def test_a_failing_installer_leaves_no_staging_file
    write_executable(File.join(@bin, "curl"), %(#!/bin/sh\nout=""\nwhile [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done\nprintf '#!/bin/sh\\nexit 1\\n' > "$out"\n))
    scratch = staging_directory

    status, _out, _err = run_function("ensure_nix")

    refute_predicate(status, :success?)
    assert_empty(Dir.children(scratch))
  end

  def test_a_failing_download_leaves_no_staging_file
    write_executable(File.join(@bin, "curl"), "#!/bin/sh\nexit 22\n")
    scratch = staging_directory

    status, _out, _err = run_function("ensure_nix")

    refute_predicate(status, :success?)
    assert_empty(Dir.children(scratch))
  end

  def test_no_linux_task_writes_the_root_partition
    nix_present!
    %w[10_update_os.sh 15_ensure_prereqs.sh 20_install_brew_packages.sh 21_install_nix_packages.sh].each do |task|
      status, _out, err = run_task(task)

      assert_predicate(status, :success?, "#{task}: #{err}")
    end

    assert_empty(calls.select { |line| line.match?(/\A(#{ROOT_PARTITION_COMMANDS.join("|")}|sudo) /) })
  end

  def test_no_install_source_runs_a_root_partition_command
    sources = Dir[File.join(REPO_ROOT, "install.sh"), File.join(REPO_ROOT, "install/**/*.sh")]
    pattern = /^\s*(?:sudo\s+)?(?:with_steamos_readonly_disabled|pacman|pacman-key|yay|makepkg|steamos-readonly)\b/

    offenders = sources.select { |path| File.read(path).match?(pattern) }

    assert_empty(offenders)
  end

  def test_steamos_update_points_to_the_updater_and_runs_no_pacman
    status, out, = run_task("10_update_os.sh")

    assert_predicate(status, :success?)
    assert_includes(out, "SteamOS updater")
    assert_empty(calls)
  end

  def test_plain_arch_update_names_pacman_not_the_steamos_updater
    status, out, = run_task("10_update_os.sh", distro: "arch")

    assert_predicate(status, :success?)
    assert_includes(out, "sudo pacman -Syu")
    refute_includes(out, "SteamOS updater")
    assert_empty(calls)
  end

  def test_other_pacman_distro_update_names_pacman_not_the_steamos_updater
    # Without apt-get, determine_os puts an unknown pacman distro in the SteamOS group.
    FileUtils.rm_f(File.join(@bin, "apt-get"))
    status, out, = run_task("10_update_os.sh", distro: "manjaro")

    assert_predicate(status, :success?)
    assert_includes(out, "sudo pacman -Syu")
    refute_includes(out, "SteamOS updater")
    assert_empty(calls)
  end

  def test_linux_brew_task_calls_no_brew
    status, out, = run_task("20_install_brew_packages.sh")

    assert_predicate(status, :success?)
    assert_includes(out, "not used on Linux")
    assert_empty(calls.grep(/\Abrew /))
  end

  def test_macos_brew_task_still_installs_brew_lists
    status, _out, err = run_task("20_install_brew_packages.sh", kernel: "Darwin", distro: "macos")

    assert_predicate(status, :success?, err)
    assert_includes(calls, "brew tap tkareine/chnode")
    assert_includes(calls, "brew list --formula -1 ripgrep")
    assert_includes(calls, "brew list --formula -1 firefox")
  end

  def test_gem_task_finds_rv_ruby_without_a_zsh_parent
    ruby_bin = File.join(@tmp, "rubies/bin")
    FileUtils.mkdir_p(ruby_bin)
    write_executable(File.join(ruby_bin, "gem"), %(#!/bin/sh\nprintf 'gem %s\\n' "$*" >> "#{@log}"\n[ "$1" = list ] && exit 1\nexit 0\n))
    write_executable(File.join(ruby_bin, "ruby"), "#!/bin/sh\necho ruby 4.0.10\n")
    write_executable(File.join(@bin, "rv"), %(#!/bin/sh\necho 'export PATH="#{ruby_bin}:$PATH"'\n))

    status, _out, err = run_task("40_install_default_ruby_gems.sh")

    assert_predicate(status, :success?, err)
    assert_includes(calls, "gem update --system")
  end

  private

  def run_prereqs(distro:)
    run_function("determine_os\nensure_prereqs", distro: distro)
  end

  # BSD mktemp ignores TMPDIR without a template, so a stub keeps the staging file in a folder the test reads.
  def staging_directory
    scratch = File.join(@tmp, "staging")
    FileUtils.mkdir_p(scratch)
    write_executable(File.join(@bin, "mktemp"), %(#!/bin/sh\nexec #{`command -v mktemp`.strip} "#{scratch}/installer.XXXXXX"\n))
    scratch
  end

  def installer_path = calls.find { |line| line.start_with?("curl ") }.split(" -o ").last.split.first

  def link_tool(name)
    FileUtils.ln_sf(`command -v #{name}`.strip, File.join(@bin, name))
  end
end
