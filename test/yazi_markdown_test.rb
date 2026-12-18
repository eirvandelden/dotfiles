#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

load File.expand_path("../yazi/.config/yazi/bin/markdown-browse", __dir__)

# `markdown-read` shows markdown in glow with Mermaid as text; `markdown-browse` opens it in the browser.
class YaziMarkdownTest < Minitest::Test
  BIN = File.expand_path("../yazi/.config/yazi/bin", __dir__)
  GLOW_STUB = <<~SH.freeze
    #!/bin/sh
    printf '%s\\n' "$@" > "$STUB_LOG/glow-args"
    printf '%s' "$PAGER" > "$STUB_LOG/glow-pager"
    for last; do :; done
    cat "$last" > "$STUB_LOG/glow-input"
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

    assert_equal("-p\n-w\n0\n-\n", log("glow-args"))
    assert_equal("# Note\n\n```text\nflowchart LR\n  A --> B\n```\n", log("glow-input"))
  end

  #: () -> void
  def test_read_shows_the_file_itself_when_mermaid_show_fails
    read_with(mermaid_show: "#!/bin/sh\necho 'mermaid-show needs beautiful-mermaid' >&2\nexit 1\n")

    assert_equal("-p\n-w\n0\n#{@file}\n", log("glow-args"))
    assert_equal(File.read(@file), log("glow-input"))
  end

  #: () -> void
  def test_read_shows_the_file_itself_when_mermaid_show_is_missing
    read_with(mermaid_show: nil)

    assert_equal("-p\n-w\n0\n#{@file}\n", log("glow-args"))
  end

  #: () -> void
  def test_read_lets_less_wrap_to_the_pane_at_word_boundaries
    read_with(mermaid_show: "#!/bin/sh\ncat\n")

    assert_equal("less -R --wordwrap -+S", log("glow-pager"))
  end

  #: () -> void
  def test_the_fallback_also_lets_less_wrap_to_the_pane
    read_with(mermaid_show: nil)

    assert_equal("less -R --wordwrap -+S", log("glow-pager"))
  end

  #: () -> void
  def test_browse_opens_a_page_for_the_file
    status = browse([ @file ])

    assert_equal(0, status)
    assert_match(/<title>note\.md<\/title>/, File.read(opened_page))
  end

  #: () -> void
  def test_browse_names_the_page_after_the_file
    browse([ @file ])

    assert_equal("note.html", File.basename(opened_page))
  end

  #: () -> void
  def test_browse_writes_each_page_in_a_new_private_folder
    browse([ @file ])
    first = File.dirname(opened_page)
    browse([ @file ])

    refute_equal(first, File.dirname(opened_page))
    assert_equal(0o700, File.stat(first).mode & 0o777)
  end

  #: () -> void
  def test_browse_opens_a_file_that_is_not_utf8
    File.binwrite(@file, "# Caf\xE9\n")

    assert_equal(0, browse([ @file ]))
    assert_includes(File.read(opened_page), "Caf\uFFFD")
  end

  #: () -> void
  def test_browse_fails_when_the_opener_fails
    assert_equal(1, browse([ @file ], opener_status: 1))
  end

  #: () -> void
  def test_browse_refuses_a_missing_file
    _, err = capture_io { assert_equal(2, browse([ File.join(@dir, "gone.md") ])) }

    assert_match(/usage: markdown-browse/, err)
  end

  #: () -> void
  def test_the_page_holds_the_source_with_every_angle_bracket_escaped
    html = MarkdownBrowse.new([]).page("a </script> b", @file)

    assert_includes(html, 'marked.parse("a \u003c/script> b")')
  end

  #: () -> void
  def test_an_open_html_comment_in_the_source_cannot_reach_the_script_body
    html = MarkdownBrowse.new([]).page("<!-- then <script> and no close", @file)

    refute_includes(html, "<!--")
  end

  #: () -> void
  def test_the_page_resolves_links_from_the_file_folder
    html = MarkdownBrowse.new([]).page("", "/notes/my notes/a.md")

    assert_includes(html, '<base href="file:///notes/my%20notes/">')
  end

  #: () -> void
  def test_the_page_escapes_the_title
    html = MarkdownBrowse.new([]).page("", "/notes/<b>.md")

    assert_includes(html, "<title>&lt;b&gt;.md</title>")
  end

  #: () -> void
  def test_the_page_pins_its_scripts_to_a_major_version
    html = MarkdownBrowse.new([]).page("", @file)

    assert_includes(html, "npm/marked@15/")
    assert_includes(html, "npm/mermaid@11/")
  end

  private

  #: (mermaid_show: String?) -> void
  def read_with(mermaid_show:)
    path = mermaid_show ? stub("mermaid-show", mermaid_show) : File.join(@dir, "missing")
    env = { "PATH" => "#{@bin}:/usr/bin:/bin", "STUB_LOG" => @dir, "MERMAID_SHOW" => path }
    _, status = Open3.capture2e(env, File.join(BIN, "markdown-read"), @file)
    assert(status.success?, "markdown-read failed")
  end

  #: (Array[String] argv, ?opener_status: Integer) -> Integer
  def browse(argv, opener_status: 0)
    opener = stub("opener", "#!/bin/sh\nprintf '%s' \"$1\" > \"#{@dir}/opened\"\nexit #{opener_status}\n")
    MarkdownBrowse.new(argv, opener: opener, tmp: @dir).run
  end

  #: () -> String
  def opened_page
    log("opened")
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
