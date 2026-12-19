#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# `markdown-pane` opens a markdown file in the herdr-app `files-md` mod pane beside yazi, and falls back to
# `markdown-read` (glow) when it cannot. herdr-app and glow are PATH stubs; jq is the real one, linked alone.
class YaziMarkdownPaneTest < Minitest::Test
  BIN = File.expand_path("../yazi/.config/yazi/bin", __dir__)
  OWN_PANE = "p0aa".freeze
  GLOW_STUB = "#!/bin/sh\nprintf '%s\\n' \"$@\" > \"$STUB_LOG/glow-args\"\n".freeze
  HERDR_STUB = <<~'SH'.freeze
    #!/bin/sh
    printf '%s\n' "$*" >> "$STUB_LOG/herdr-calls"
    case "$1 $2" in
      "ls "*) printf '%s\n' "${STUB_LS:-[]}" ;;
      "status "*) [ -n "$STUB_STATUS_FAIL" ] && exit 1; printf '{"layout":"%s"}\n' "$STUB_LAYOUT" ;;
      "do pane.close") exit "${STUB_CLOSE_STATUS:-0}" ;;
      "do pane.split")
        case "${STUB_SPLIT:-ok}" in
          ok) printf '{"pane":"p0bb"}\n' ;;
          nopane) printf '{}\n' ;;
          *) printf '{"error":"x"}\n'; exit 1 ;;
        esac ;;
    esac
  SH

  #: () -> void
  def setup
    @dir = Dir.mktmpdir("markdown-pane")
    @bin = File.join(@dir, "bin")
    @state = File.join(@dir, "state")
    FileUtils.mkdir_p(@bin)
    stub("glow", GLOW_STUB)
    stub("herdr-app", HERDR_STUB)
    stub("mermaid-show", "#!/bin/sh\nexit 1\n")
    %w[jq dirname mkdir cat printf grep].each { |tool| link_tool(tool) }
    @file = File.join(@dir, "note.md")
    File.write(@file, "# Note\n")
  end

  #: () -> void
  def teardown
    FileUtils.rm_rf(@dir)
  end

  #: () -> void
  def test_inside_herdr_app_the_file_opens_in_a_files_md_pane
    status = open_file

    assert_equal(0, status)
    split = split_requests.fetch(0)
    assert_equal("files-md", split["mod"])
    assert_equal(@file, split.dig("props", "file"))
    refute_path_exists(File.join(@dir, "glow-args"))
  end

  #: () -> void
  def test_the_right_layout_splits_right
    open_file(layout: "right")

    assert_equal("right", split_requests.fetch(0)["direction"])
  end

  #: () -> void
  def test_any_other_layout_splits_right
    open_file(layout: "tall")

    assert_equal("right", split_requests.fetch(0)["direction"])
  end

  #: () -> void
  def test_a_failed_status_splits_right
    open_file(env: { "STUB_STATUS_FAIL" => "1" })

    assert_equal("right", split_requests.fetch(0)["direction"])
  end

  #: () -> void
  def test_the_portrait_layout_splits_down
    open_file(layout: "portrait")

    assert_equal("down", split_requests.fetch(0)["direction"])
  end

  #: () -> void
  def test_the_split_targets_the_pane_of_the_own_terminal
    open_file(ls: [ { "terminal" => "t99", "pane" => "pother" }, { "terminal" => "t7", "pane" => OWN_PANE } ])

    assert_equal(OWN_PANE, split_requests.fetch(0)["pane"])
  end

  #: () -> void
  def test_a_terminal_herdr_app_does_not_list_goes_to_glow
    status = open_file(ls: [ { "terminal" => "t99", "pane" => "pother" } ])

    assert_equal(0, status)
    assert_empty(split_requests)
    assert_path_exists(File.join(@dir, "glow-args"))
  end

  #: () -> void
  def test_a_second_file_closes_the_earlier_pane_first
    open_file
    open_file

    calls = herdr_calls.grep(/\Ado pane\.(close|split)/).map { |call| call[/pane\.\w+/] }
    assert_equal(%w[pane.split pane.close pane.split], calls)
    assert_equal("p0bb", JSON.parse(herdr_calls.find { |call| call.start_with?("do pane.close") }.split(" ", 3).last)["pane"])
  end

  #: () -> void
  def test_a_failed_close_still_opens_the_new_pane
    open_file
    status = open_file(env: { "STUB_CLOSE_STATUS" => "1" })

    assert_equal(0, status)
    assert_equal(2, split_requests.size)
  end

  #: () -> void
  def test_a_failed_split_shows_the_file_in_glow
    status = open_file(env: { "STUB_SPLIT" => "fail" })

    assert_equal(0, status)
    assert_equal("-p\n#{@file}\n", File.read(File.join(@dir, "glow-args")))
  end

  #: () -> void
  def test_a_split_without_a_pane_address_shows_the_file_in_glow
    open_file(env: { "STUB_SPLIT" => "nopane" })

    assert_path_exists(File.join(@dir, "glow-args"))
    assert_empty(Dir.glob(File.join(@state, "**/*")).select { |path| File.file?(path) })
  end

  #: () -> void
  def test_outside_herdr_app_the_file_goes_to_glow
    open_file(env: { "HC_TERMINAL_ID" => nil })

    assert_path_exists(File.join(@dir, "glow-args"))
    refute_path_exists(File.join(@dir, "herdr-calls"))
  end

  #: () -> void
  def test_without_herdr_app_on_path_the_file_goes_to_glow
    FileUtils.rm(File.join(@bin, "herdr-app"))
    open_file

    assert_path_exists(File.join(@dir, "glow-args"))
  end

  #: () -> void
  def test_without_jq_the_file_goes_to_glow
    FileUtils.rm(File.join(@bin, "jq"))
    open_file

    assert_path_exists(File.join(@dir, "glow-args"))
    refute_path_exists(File.join(@dir, "herdr-calls"))
  end

  #: () -> void
  def test_a_path_with_quotes_and_spaces_reaches_the_mod_intact
    tricky = File.join(@dir, 'my "plan" ü.md')
    File.write(tricky, "# x\n")
    open_file(file: tricky)

    assert_equal(tricky, split_requests.fetch(0).dig("props", "file"))
  end

  #: () -> void
  def test_each_terminal_closes_only_its_own_pane
    open_file(terminal: "t7")
    open_file(terminal: "t8", ls: [ { "terminal" => "t8", "pane" => "p0cc" } ])

    refute(herdr_calls.any? { |call| call.start_with?("do pane.close") })
  end

  #: () -> void
  def test_the_same_terminal_in_two_cores_keeps_two_addresses
    open_file(env: { "HC_SESSION" => "one" }, ls: [ { "terminal" => "one/t7", "pane" => OWN_PANE } ])
    open_file(env: { "HC_SESSION" => "two" }, ls: [ { "terminal" => "two/t7", "pane" => OWN_PANE } ])

    refute(herdr_calls.any? { |call| call.start_with?("do pane.close") })
    assert_equal(%w[one.t7 two.t7], Dir.children(File.join(@state, "herdr-app/markdown-pane")).sort)
  end

  #: () -> void
  def test_an_empty_or_invalid_address_file_closes_nothing
    folder = File.join(@state, "herdr-app/markdown-pane")
    FileUtils.mkdir_p(folder)
    [ "", "\n", "not an address", "p0bb; rm", "{\"pane\":\"x\"}" ].each do |content|
      File.write(File.join(folder, "default.t7"), content)
      open_file
    end

    refute(herdr_calls.any? { |call| call.start_with?("do pane.close") })
  end

  private

  #: (?file: String, ?layout: String, ?terminal: String, ?ls: Array[Hash[String, String]]?, ?env: Hash[String, String?]) -> Integer
  def open_file(file: @file, layout: "right", terminal: "t7", ls: nil, env: {})
    ls ||= [ { "terminal" => terminal, "pane" => OWN_PANE } ]
    base = { "PATH" => @bin, "STUB_LOG" => @dir, "STUB_LAYOUT" => layout, "STUB_LS" => JSON.generate({ "spaces" => [ { "tabs" => [ { "terminals" => ls } ] } ] }),
             "HC_TERMINAL_ID" => terminal, "HC_SESSION" => "", "XDG_STATE_HOME" => @state,
             "MERMAID_SHOW" => File.join(@bin, "mermaid-show") }
    _, status = Open3.capture2e(base.merge(env), "/bin/sh", File.join(BIN, "markdown-pane"), file)
    status.exitstatus
  end

  #: () -> Array[String]
  def herdr_calls
    path = File.join(@dir, "herdr-calls")
    File.exist?(path) ? File.readlines(path, chomp: true) : []
  end

  #: () -> Array[Hash[String, untyped]]
  def split_requests
    herdr_calls.select { |call| call.start_with?("do pane.split") }.map { |call| JSON.parse(call.split(" ", 3).last) }
  end

  #: (String name, String body) -> String
  def stub(name, body)
    path = File.join(@bin, name)
    File.write(path, body)
    File.chmod(0o755, path)
    path
  end

  #: (String tool) -> void
  def link_tool(tool)
    source = %W[/opt/homebrew/bin/#{tool} /usr/bin/#{tool} /bin/#{tool}].find { |path| File.executable?(path) }
    File.symlink(source, File.join(@bin, tool))
  end
end
