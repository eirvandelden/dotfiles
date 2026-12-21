#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# On Linux, paths.zsh puts the Nix profile on PATH for every shell, interactive or not, keeps rv's Ruby
# ahead of it, and sets the npm prefix. macOS gains no Nix entry. The tests assign OSTYPE inside the
# script (zsh ignores it from the environment) and point HOME and NIX_DEFAULT_PROFILE at a scratch folder.
class ZshNixPathTest < Minitest::Test
  ZSH_DIR = File.expand_path("../zsh/.config/zsh", __dir__)

  def setup
    # A short root keeps the Unix socket path of the 1Password test under the 104-byte limit.
    @tmp = File.realpath(Dir.mktmpdir("zn", "/tmp"))
    @home = File.join(@tmp, "home")
    @default_profile = File.join(@tmp, "default-profile")
    @brew = File.join(@tmp, "homebrew")
    [ File.join(@home, ".nix-profile/bin"), File.join(@default_profile, "bin"), @brew, File.join(@home, ".config") ]
      .each { |dir| FileUtils.mkdir_p(dir) }
    FileUtils.ln_s(ZSH_DIR, File.join(@home, ".config/zsh")) # .zshenv resets ZDOTDIR to $HOME/.config/zsh
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_linux_non_interactive_zsh_finds_profile_tools
    stub(File.join(@home, ".nix-profile/bin/rg"), "echo rg")

    out = zsh("OSTYPE=linux-gnu", "command -v rg")

    assert_equal(File.join(@home, ".nix-profile/bin/rg"), out.strip)
  end

  def test_linux_finds_tools_of_the_default_profile_behind_the_user_profile
    stub(File.join(@default_profile, "bin/nix"), "echo nix")

    out = zsh("OSTYPE=linux-gnu", "command -v nix")

    assert_equal(File.join(@default_profile, "bin/nix"), out.strip)
    assert_operator(path_entries("OSTYPE=linux-gnu").index(File.join(@home, ".nix-profile/bin")), :<,
                    path_entries("OSTYPE=linux-gnu").index(File.join(@default_profile, "bin")))
  end

  def test_macos_path_gains_no_nix_entry
    entries = path_entries("OSTYPE=darwin24.0")

    refute(entries.any? { |entry| entry.include?(".nix-profile") || entry.start_with?(@default_profile) })
    refute(entries.any? { |entry| entry.include?(".local/share/npm") })
  end

  def test_linux_without_a_nix_folder_adds_no_missing_entries
    FileUtils.rm_rf(File.join(@home, ".nix-profile"))
    FileUtils.rm_rf(@default_profile)

    entries = path_entries("OSTYPE=linux-gnu")

    refute(entries.any? { |entry| entry.include?(".nix-profile") || entry.start_with?(@default_profile) })
  end

  def test_rv_stays_ahead_of_the_profile
    ruby_bin = File.join(@tmp, "ruby/bin")
    FileUtils.mkdir_p(ruby_bin)
    stub(File.join(@home, ".nix-profile/bin/rv"), %(echo 'path=("#{ruby_bin}" $path)'))

    entries = path_entries("OSTYPE=linux-gnu")

    assert_operator(entries.index(ruby_bin), :<, entries.index(File.join(@home, ".nix-profile/bin")))
  end

  def test_interactive_linux_shell_keeps_rv_ahead_after_the_nix_hook
    ruby_bin = File.join(@tmp, "ruby/bin")
    FileUtils.mkdir_p(ruby_bin)
    stub(File.join(@home, ".nix-profile/bin/rv"), rv_stub(ruby_bin))
    hook = %(path=("#{File.join(@home, ".nix-profile/bin")}" "${path[@]}")) # what /etc/zsh/zshrc does

    out = zsh("OSTYPE=linux-gnu", "#{hook}\nsource #{ZSH_DIR}/environment.zsh\nprint -rl -- $path")
    entries = out.lines(chomp: true)

    assert_operator(entries.index(ruby_bin), :<, entries.index(File.join(@home, ".nix-profile/bin")))
  end

  def test_linux_npm_prefix_matches_npm_global_prefix
    utils = File.expand_path("../install/utils.sh", __dir__)
    expected, = Open3.capture2({ "HOME" => @home, "PATH" => "/usr/bin:/bin" }, "bash", "-c", %(source "#{utils}"; npm_global_prefix))

    assert_equal(expected.strip, zsh("OSTYPE=linux-gnu", "print -r -- $NPM_CONFIG_PREFIX").strip)
    assert_includes(path_entries("OSTYPE=linux-gnu"), "#{expected.strip}/bin")
  end

  def test_no_homebrew_ssl_cert_file_without_a_prefix
    out = zsh("OSTYPE=linux-gnu", "print -r -- ${SSL_CERT_FILE:-unset}", brew: nil)

    refute_equal("/etc/openssl@3/cert.pem", out.strip)
  end

  def test_the_ssl_cert_file_follows_the_prefix
    out = zsh("OSTYPE=darwin24.0", "print -r -- $SSL_CERT_FILE")

    assert_equal("#{@brew}/etc/openssl@3/cert.pem", out.strip)
  end

  def test_autosuggestions_load_from_the_nix_profile
    plugin_dir = File.join(@home, ".nix-profile/share/zsh-autosuggestions")
    FileUtils.mkdir_p(plugin_dir)
    File.write(File.join(plugin_dir, "zsh-autosuggestions.zsh"), "SUGGESTIONS_FROM=profile\n")
    stub(File.join(@home, ".nix-profile/bin/fzf"), "echo ''")

    out = zsh("OSTYPE=linux-gnu", "source #{ZSH_DIR}/plugins.zsh\nprint -r -- $SUGGESTIONS_FROM", brew: @tmp)

    assert_equal("profile", out.lines.last.strip)
  end

  def test_node_build_definitions_are_macos_only
    linux = zsh("OSTYPE=linux-gnu", "source #{ZSH_DIR}/.zshenv\nprint -r -- ${NODE_BUILD_DEFINITIONS:-unset}")
    darwin = zsh("OSTYPE=darwin24.0", "source #{ZSH_DIR}/.zshenv\nprint -r -- ${NODE_BUILD_DEFINITIONS:-unset}")

    assert_equal("unset", linux.lines.last.strip)
    assert_includes(darwin, "node-build")
  end

  def test_linux_environment_sets_no_homebrew_build_flags
    out = zsh("OSTYPE=linux-gnu", "source #{ZSH_DIR}/environment.zsh\nprint -r -- \"${CPPFLAGS:-unset}|${OPENSSL_DIR:-unset}\"",
              brew: nil)

    assert_equal("unset|unset", out.lines.last.strip)
  end

  def test_linux_environment_points_ssh_at_the_1password_socket_when_it_exists
    socket_dir = File.join(@home, ".1password")
    FileUtils.mkdir_p(socket_dir)
    system("python3", "-c", "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1])", File.join(socket_dir, "agent.sock"))

    out = zsh("OSTYPE=linux-gnu", "source #{ZSH_DIR}/environment.zsh\nprint -r -- ${SSH_AUTH_SOCK:-unset}")

    assert_equal(File.join(socket_dir, "agent.sock"), out.lines.last.strip)
  end

  private

  def rv_stub(ruby_bin)
    <<~SH
      case "$2" in
        env) echo 'path=("#{ruby_bin}" $path)' ;;
        init) echo 'path=("#{ruby_bin}" $path)' ;;
        completions) echo '' ;;
      esac
    SH
  end

  def stub(path, body)
    File.write(path, "#!/bin/sh\n#{body}\n")
    FileUtils.chmod(0o755, path)
  end

  def path_entries(ostype) = zsh(ostype, "print -rl -- $path").lines(chomp: true)

  # Runs `body` after paths.zsh. `brew:` is the HOMEBREW_PREFIX: a scratch folder (so the host's Homebrew
  # never shows up), or nil to leave it unset.
  def zsh(ostype, body, brew: @brew)
    script = "#{ostype}\ntypeset -gU path\nsource #{ZSH_DIR}/paths.zsh\n#{body}"
    env = { "HOME" => @home, "NIX_DEFAULT_PROFILE" => @default_profile, "PATH" => "/usr/bin:/bin", "TERM" => "dumb",
            "ZDOTDIR" => File.join(@home, ".config/zsh") }
    env["HOMEBREW_PREFIX"] = brew if brew
    out, err, = Open3.capture3(env, "zsh", "-f", "-c", script, unsetenv_others: true)

    assert_equal("", err)
    out
  end
end
