#!/usr/bin/env ruby
require "minitest/autorun"
require_relative "isolated_git"
require_relative "nix_install_harness"

# The Flatpak task counts an app installed system-wide as installed, so the system 1Password and Firefox
# on the Deck are not installed a second time.
class FlatpakInstallTest < Minitest::Test
  include NixInstallHarness

  TASK = "23_install_flatpak_packages.sh".freeze

  def setup
    setup_install_harness
    @system_apps = File.join(@tmp, "system-apps")
    @user_apps = File.join(@tmp, "user-apps")
    write_executable(File.join(@bin, "flatpak"), flatpak_stub)
  end

  def teardown = teardown_install_harness

  def test_a_system_installed_app_is_not_installed_again
    File.write(@system_apps, "org.mozilla.firefox\ndev.neovide.neovide\n")

    status, out, err = run_task(TASK)

    assert_predicate(status, :success?, err)
    assert_includes(out, "already installed: org.mozilla.firefox")
    assert_empty(calls.grep(/\Aflatpak install /))
  end

  def test_a_user_installed_app_is_not_installed_again
    File.write(@user_apps, "org.mozilla.firefox\ndev.neovide.neovide\n")

    status, = run_task(TASK)

    assert_predicate(status, :success?)
    assert_empty(calls.grep(/\Aflatpak install /))
  end

  def test_a_missing_app_is_installed_for_the_user
    File.write(@system_apps, "org.mozilla.firefox\n")

    status, _out, err = run_task(TASK)

    assert_predicate(status, :success?, err)
    assert_equal([ "flatpak install --user --noninteractive --or-update flathub dev.neovide.neovide" ],
                 calls.grep(/\Aflatpak install /))
  end

  def test_macos_skips_the_task
    status, out, = run_task(TASK, kernel: "Darwin")

    assert_predicate(status, :success?)
    assert_includes(out, "skipping")
    assert_empty(calls)
  end

  private

  def flatpak_stub
    <<~SH
      #!/bin/sh
      printf 'flatpak %s\\n' "$*" >> "#{@log}"
      case "$1" in
        info)
          list="#{@user_apps}"; [ "$2" = "--system" ] && list="#{@system_apps}"
          [ -f "$list" ] && grep -qx "$3" "$list" ;;
        remotes) echo flathub ;;
      esac
    SH
  end
end
