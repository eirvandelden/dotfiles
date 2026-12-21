#!/usr/bin/env ruby
require "minitest/autorun"
require "json"
require "open3"
require_relative "isolated_git"

# nix/packages.json is the one list of Linux packages: flake.nix reads it and these tests read it.
# CI has no Nix, so the Nix invariants (unfree, rv hashes, a pinned nixpkgs) are text checks here; a
# local `nix eval` and the Deck build prove them for real.
class NixPackagesTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  def test_every_brew_name_has_a_nix_package_or_a_reason
    missing = brew_names - list.fetch("shared").keys - list.fetch("brewOnly").keys

    assert_empty(missing, "BREW entries with no Nix package and no brewOnly reason")
    assert_empty(list.fetch("shared").keys & list.fetch("brewOnly").keys)
    list.fetch("brewOnly").each { |name, reason| refute_empty(reason.to_s.strip, "brewOnly #{name} needs a reason") }
  end

  def test_shared_set_holds_nothing_brew_lacks
    extra = list.fetch("shared").keys - brew_names

    assert_empty(extra, "shared entries that BREW does not list")
    assert_empty(list.fetch("brewOnly").keys - brew_names)
  end

  def test_the_linux_set_is_unique_and_not_in_the_shared_set
    linux = list.fetch("linux")

    assert_equal(linux.uniq, linux)
    assert_empty(linux & list.fetch("shared").values)
  end

  def test_only_claude_code_and_1password_cli_are_unfree
    assert_equal(%w[1password-cli claude-code], list.fetch("unfree").sort)
    assert_includes(flake, "allowUnfreePredicate")
    assert_includes(flake, "list.unfree")
  end

  def test_zsh_stays_out_of_the_flake
    names = list.fetch("shared").values + list.fetch("linux")

    refute_includes(names, "zsh")
    assert_includes(list.fetch("brewOnly").keys, "zsh")
  end

  def test_flake_lock_fixes_nixpkgs
    lock = JSON.parse(File.read(File.join(ROOT, "flake.lock")))
    locked = lock.fetch("nodes").fetch("nixpkgs").fetch("locked")

    assert_equal("NixOS", locked.fetch("owner"))
    assert_match(/\A\h{40}\z/, locked.fetch("rev"))
    assert_match(/\Asha256-/, locked.fetch("narHash"))
  end

  def test_rv_has_a_sha256_per_linux_system
    rv = File.read(File.join(ROOT, "nix/rv.nix"))

    %w[x86_64-linux aarch64-linux].each do |system|
      assert_match(/#{Regexp.escape(system)} = \{\s+arch = "[^"]+";\s+sha256 = "\h{64}";/m, rv)
      assert_includes(flake, system)
    end
  end

  def test_rv_comes_from_the_glibc_release
    rv = File.read(File.join(ROOT, "nix/rv.nix"))

    assert_includes(rv, "unknown-linux-gnu.tar.xz")
    refute_includes(rv, "linux-musl")
  end

  def test_the_flake_builds_one_environment_from_the_shared_and_linux_sets
    assert_includes(flake, "dotfiles = pkgs.buildEnv")
    assert_includes(flake, "builtins.attrValues list.shared ++ list.linux")
  end

  def test_packages_conf_drops_the_root_partition_lists
    conf = File.read(File.join(ROOT, "packages.conf"))

    %w[STEAMOS_PREREQ_PACKAGES STEAMOS_DEV_LIBS BREW_LINUX].each { |name| refute_match(/^#{name}=/, conf) }
    refute_match(/^AUR=/, conf)
    refute_match(/^APT=/, conf)
    assert_match(/^FLATPAK=/, conf)
  end

  private

  def list = @list ||= JSON.parse(File.read(File.join(ROOT, "nix/packages.json")))

  def flake = @flake ||= File.read(File.join(ROOT, "flake.nix"))

  def brew_names
    out, status = Open3.capture2("bash", "-c", %(source "#{File.join(ROOT, "packages.conf")}"; printf '%s\\n' "${BREW[@]}"))
    assert_predicate(status, :success?)
    out.lines(chomp: true).reject(&:empty?)
  end
end
