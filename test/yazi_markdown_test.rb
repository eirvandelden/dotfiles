#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# `markdown-read` shows markdown in glow with Mermaid as text.
class YaziMarkdownTest < Minitest::Test
  BIN = File.expand_path("../yazi/.config/yazi/bin", __dir__)
  GLOW_STUB = <<~SH.freeze
    #!/bin/sh
    printf '%s\\n' "$@" > "$STUB_LOG/glow-args"
    cat "${2:--}" > "$STUB_LOG/glow-input"
  SH

  #: () -> void
  def setup
    @dir = Dir.mktmpdir("yazi-markdown")
    @bin = File.join(@dir, "bin")
    FileUtils.mkdir_p(@bin)
    stub("glow", GLOW_STUB)
    @file = File.join(@dir, "note.md")
    File.write(@file, "# Note\n\n```mermaid\nflowchart LR\n  A --> B\n```\n")
  end

  #: () -> void
  def teardown
    FileUtils.rm_rf(@dir)
  end

  #: () -> void
  def test_read_pipes_the_rendered_markdown_into_glow
    read_with(mermaid_show: "#!/bin/sh\nsed 's/mermaid/text/'\n")

    assert_equal("-p\n-\n", log("glow-args"))
    assert_equal("# Note\n\n```text\nflowchart LR\n  A --> B\n```\n", log("glow-input"))
  end

  #: () -> void
  def test_read_shows_the_file_itself_when_mermaid_show_fails
    read_with(mermaid_show: "#!/bin/sh\necho 'mermaid-show needs beautiful-mermaid' >&2\nexit 1\n")

    assert_equal("-p\n#{@file}\n", log("glow-args"))
    assert_equal(File.read(@file), log("glow-input"))
  end

  #: () -> void
  def test_read_shows_the_file_itself_when_mermaid_show_is_missing
    read_with(mermaid_show: nil)

    assert_equal("-p\n#{@file}\n", log("glow-args"))
  end

  private

  #: (mermaid_show: String?) -> void
  def read_with(mermaid_show:)
    path = mermaid_show ? stub("mermaid-show", mermaid_show) : File.join(@dir, "missing")
    env = { "PATH" => "#{@bin}:/usr/bin:/bin", "STUB_LOG" => @dir, "MERMAID_SHOW" => path }
    _, status = Open3.capture2e(env, File.join(BIN, "markdown-read"), @file)
    assert(status.success?, "markdown-read failed")
  end

  #: (String name, String body) -> String
  def stub(name, body)
    path = File.join(@bin, name)
    File.write(path, body)
    File.chmod(0o755, path)
    path
  end

  #: (String name) -> String
  def log(name)
    File.read(File.join(@dir, name))
  end
end
