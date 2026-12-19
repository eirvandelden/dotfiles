#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# `yazi-column` runs yazi with only the current column, built from the shared yazi config.
class YaziColumnTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  LAUNCHER = File.join(REPO_ROOT, "yazi/.local/bin/yazi-column")
  SHARED = File.join(REPO_ROOT, "yazi/.config/yazi/yazi.toml")
  PACKAGES = File.join(REPO_ROOT, "packages.conf")
  STUB = <<~SH.freeze
    #!/bin/sh
    printf '%s\\n' "$@" > "$STUB_LOG/args"
    ls -A "$YAZI_CONFIG_HOME" > "$STUB_LOG/listing"
    cat "$YAZI_CONFIG_HOME/yazi.toml" > "$STUB_LOG/yazi.toml" 2>/dev/null
    printf '%s\\n' "$YAZI_CONFIG_HOME" > "$STUB_LOG/home"
    exit "${STUB_STATUS:-0}"
  SH

  #: () -> void
  def test_the_column_config_is_the_shared_config_plus_one_ratio_line
    run_column(shared: "[mgr]\nshow_hidden = true\n\n[preview]\nwrap = \"yes\"\n")

    assert_equal("[mgr]\nratio = [0, 1, 0]\nshow_hidden = true\n\n[preview]\nwrap = \"yes\"\n", log("yazi.toml"))
  end

  #: () -> void
  def test_a_shared_config_without_mgr_gets_an_mgr_table
    run_column(shared: "[preview]\nwrap = \"yes\"\n")

    assert_equal("[preview]\nwrap = \"yes\"\n\n[mgr]\nratio = [0, 1, 0]\n", log("yazi.toml"))
  end

  #: () -> void
  def test_a_missing_shared_config_still_gives_one_column
    run_column(shared: nil)

    assert_equal("[mgr]\nratio = [0, 1, 0]\n", log("yazi.toml"))
  end

  #: () -> void
  def test_an_existing_mgr_ratio_is_replaced
    run_column(shared: "[mgr]\nratio = [1, 4, 3]\nshow_hidden = true\n")

    assert_equal("[mgr]\nratio = [0, 1, 0]\nshow_hidden = true\n", log("yazi.toml"))
  end

  #: () -> void
  def test_a_mgr_header_with_trailing_space_or_a_comment_gets_the_ratio
    run_column(shared: "[mgr]  # manager\nshow_hidden = true\n")

    assert_equal("[mgr]  # manager\nratio = [0, 1, 0]\nshow_hidden = true\n", log("yazi.toml"))
  end

  #: () -> void
  def test_yazi_column_honours_yazi_config_home
    alternate = File.join(@dir, "alt")
    FileUtils.mkdir_p(alternate)
    File.write(File.join(alternate, "yazi.toml"), "[mgr]\nsort_by = \"mtime\"\n")
    run_column(shared: "[mgr]\nshow_hidden = true\n", env: { "YAZI_CONFIG_HOME" => alternate })

    assert_equal("[mgr]\nratio = [0, 1, 0]\nsort_by = \"mtime\"\n", log("yazi.toml"))
  end

  #: () -> void
  def test_every_other_shared_entry_is_linked
    run_column(shared: "[mgr]\n", extra: { "theme.toml" => "", "keymap.toml" => "" })

    assert_equal(%w[keymap.toml theme.toml yazi.toml], log("listing").split)
  end

  #: () -> void
  def test_arguments_pass_to_yazi
    run_column(shared: "[mgr]\n", args: [ "/some dir", "--flag" ])

    assert_equal("/some dir\n--flag\n", log("args"))
  end

  #: () -> void
  def test_yazi_exit_status_passes_through
    status = run_column(shared: "[mgr]\n", env: { "STUB_STATUS" => "7" })

    assert_equal(7, status.exitstatus)
  end

  #: () -> void
  def test_the_column_config_is_removed_after_yazi_exits
    run_column(shared: "[mgr]\n")

    refute(File.exist?(log("home").chomp), "the column config outlived yazi")
  end

  #: () -> void
  def test_the_shared_config_leaves_the_ratio_to_yazi
    refute_match(/^\s*ratio\s*=/, shared_text)
  end

  #: () -> void
  def test_the_shared_config_writes_mgr_as_one_table_header
    assert_equal(1, shared_text.scan(/^\[mgr\]$/).size)
  end

  #: () -> void
  def test_the_shared_config_shows_hidden_files
    assert_match(/^\[mgr\]\nshow_hidden = true$/, shared_text)
  end

  #: () -> void
  def test_the_shared_config_wraps_the_preview
    assert_match(/^\[preview\]\nwrap = "yes"$/, shared_text)
  end

  #: () -> void
  def test_the_shared_config_lists_the_markdown_openers_in_order
    descs = shared_text.split(/^\[\[opener\.markdown\]\]\n/).drop(1).map { |block| block[/^desc = "(.*)"$/, 1] }

    assert_equal([ "Read in a Markdown pane", "Read with glow", "Open in browser" ], descs)
    assert_match(%r{^run = '"\$HOME/\.config/yazi/bin/markdown-pane" %s1'\nblock = true$}, shared_text)
  end

  #: () -> void
  def test_the_shared_config_offers_glow_through_markdown_read
    assert_match(%r{^\[\[opener\.markdown\]\]\nrun = '"\$HOME/\.config/yazi/bin/markdown-read" %s1'\nblock = true$},
                 shared_text)
    assert_match(/^\[\[open\.prepend_rules\]\]\nurl = "\*\.md"\nuse = "markdown"$/, shared_text)
  end

  #: () -> void
  def test_the_shared_config_offers_markdown_in_the_browser
    assert_match(%r{^run = '"\$HOME/\.config/yazi/bin/markdown-browse" %s1'\norphan = true$}, shared_text)
  end

  #: () -> void
  def test_the_shared_config_leaves_glow_its_word_wrap
    refute_match(/-w 0/, shared_text)
  end

  #: () -> void
  def test_the_shared_config_keeps_the_default_rules_for_other_files
    refute_match(/^\[open\]/, shared_text)
    refute_match(/^\[\[open\.rules\]\]/, shared_text)
    assert_equal(1, shared_text.scan(/^\[\[open\.prepend_rules\]\]$/).size)
  end

  #: () -> void
  def test_packages_conf_installs_and_stows_yazi
    assert_includes(packages_conf_list("BREW"), "yazi")
    assert_includes(packages_conf_list("STOW"), "yazi")
  end

  def setup
    @dir = Dir.mktmpdir("yazi-column-test")
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  private

  def shared_text
    File.read(SHARED)
  end

  def packages_conf_list(name)
    File.read(PACKAGES)[/^#{name}=\((.*?)^\)/m, 1].lines.map(&:strip).grep_v(/\A#|\A\z/)
  end

  def log(name)
    File.read(File.join(@dir, "log", name))
  end

  def run_column(shared:, args: [], env: {}, extra: {})
    config = File.join(@dir, "xdg/yazi")
    FileUtils.mkdir_p([ config, File.join(@dir, "bin"), File.join(@dir, "log") ])
    File.write(File.join(config, "yazi.toml"), shared) if shared
    extra.each { |name, text| File.write(File.join(config, name), text) }
    stub = File.join(@dir, "bin/yazi")
    File.write(stub, STUB)
    File.chmod(0o755, stub)
    environment = { "PATH" => "#{File.join(@dir, 'bin')}:#{ENV.fetch('PATH')}", "XDG_CONFIG_HOME" => File.join(@dir, "xdg"),
                    "STUB_LOG" => File.join(@dir, "log"), "TMPDIR" => @dir, "YAZI_CONFIG_HOME" => nil }
    _out, _err, status = Open3.capture3(environment.merge(env), LAUNCHER, *args)
    status
  end
end
