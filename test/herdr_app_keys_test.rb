#!/usr/bin/env ruby
require "minitest/autorun"
require "json"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# keys.json gives herdr-app an F13 leader: `f13 t` and its siblings, written once in the `global` section,
# which GPUI applies inside terminals too, so `f13 space` opens the `space-finder` mod there as well. The file
# must also work on Linux, where `cmd` is the Super key, and keep herdr-app's own defaults. The tests
# read the tracked file only; CI runs on Linux without herdr-app.
class HerdrAppKeysTest < Minitest::Test
  KEYS = File.expand_path("../herdr-app/.config/herdr-app/keys.json", __dir__)
  PACKAGES = File.expand_path("../packages.conf", __dir__)

  ARROWS = %w[left right up down].freeze

  # The intent's phase 3 key map, with the plan's design decisions applied.
  LEADER_MAP = {
    "f13 t" => "tab.new",
    "f13 n" => "tab.next",
    "f13 p" => "tab.prev",
    "f13 ]" => "space.next",
    "f13 [" => "space.prev",
    "f13 a c" => { "command" => "tab.new", "args" => { "argv" => [ "claude" ] } },
    "f13 a o" => { "command" => "tab.new", "args" => { "argv" => [ "codex" ] } },
    "f13 a n" => "agent.next",
    "f13 a p" => "agent.prev",
    "f13 v" => "pane.split:right",
    "f13 -" => "pane.split:down",
    "f13 x" => "pane.close",
    "f13 shift-x" => "tab.close",
    "f13 z" => "pane.zoom",
    "f13 b" => "layout.toggle:sidebar",
    "f13 space" => "mod.open:space-finder",
    "f13 shift-n" => "space.new",
    "f13 shift-w" => "space.rename",
    "f13 shift-t" => "tab.rename",
    "f13 shift-d" => "space.close",
    "f13 f" => { "command" => "pane.split", "args" => { "direction" => "right", "argv" => [ "herdr-app-follow", "yazi-column" ] } },
    "f13 shift-f" => { "command" => "tab.new", "args" => { "name" => "Files", "argv" => [ "yazi" ] } },
    "f13 g" => { "command" => "pane.split", "args" => { "direction" => "right", "argv" => [ "herdr-app-follow", "lazygit" ] } },
    "f13 shift-g" => { "command" => "tab.new", "args" => { "name" => "lazygit", "argv" => [ "lazygit" ] } },
    "f13 i" => { "command" => "pane.split", "args" => { "direction" => "right", "argv" => [ "herdr-app-issues" ] } },
    "f13 shift-i" => { "command" => "tab.new", "args" => { "name" => "issues", "argv" => [ "herdr-app-issues" ] } },
    "f13 /" => "terminal.search",
    "f13 shift-p" => "app.palette",
    "f13 ?" => "app.help",
    "f13 ," => "app.settings"
  }.merge(
    (1..9).to_h { |index| [ "f13 #{index}", "tab.select:#{index}" ] },
    (1..9).to_h { |index| [ "f13 shift-#{index}", "space.select:#{index}" ] },
    ARROWS.to_h { |direction| [ "f13 #{direction}", "pane.go:#{direction}" ] },
    ARROWS.to_h { |direction| [ "f13 shift-#{direction}", "pane.swap:#{direction}" ] }
  ).freeze

  # Each ctrl-alt-cmd chord with the leader key it repeats in one keypress.
  CHORD_TWINS = {
    "ctrl-alt-cmd-n" => "f13 n",
    "ctrl-alt-cmd-p" => "f13 p",
    "ctrl-alt-cmd-]" => "f13 ]",
    "ctrl-alt-cmd-[" => "f13 [",
    "ctrl-alt-cmd-a" => "f13 a n",
    "ctrl-alt-cmd-shift-a" => "f13 a p"
  }.merge(
    ARROWS.to_h { |direction| [ "ctrl-alt-cmd-#{direction}", "f13 #{direction}" ] },
    ARROWS.to_h { |direction| [ "ctrl-alt-cmd-shift-#{direction}", "f13 shift-#{direction}" ] }
  ).freeze

  # Each table spelling with the spelling the shifted character produces. macOS matches both to one
  # keypress; Linux needs both.
  SHIFTED_SPELLINGS = {
    "f13 shift-1" => "f13 !",
    "f13 shift-2" => "f13 @",
    "f13 shift-3" => "f13 #",
    "f13 shift-4" => "f13 $",
    "f13 shift-5" => "f13 %",
    "f13 shift-6" => "f13 ^",
    "f13 shift-7" => "f13 &",
    "f13 shift-8" => "f13 *",
    "f13 shift-9" => "f13 (",
    "f13 ?" => "f13 shift-/"
  }.freeze

  # herdr-app's own Linux defaults for the actions the leader map leaves out.
  LINUX_GLOBAL_DEFAULTS = {
    "ctrl-=" => "app.zoom_in",
    "ctrl-+" => "app.zoom_in",
    "ctrl--" => "app.zoom_out",
    "ctrl-0" => "app.zoom_reset",
    "ctrl-shift-l" => "layout.switch",
    "ctrl-shift-k" => "mod.open:picker"
  }.freeze

  # macOS app-menu actions with no Linux meaning.
  MACOS_ONLY_ACTIONS = %w[app.quit app.hide app.hide_others].freeze

  # keys.json on origin/main before this change (`git show origin/main:herdr-app/.config/herdr-app/keys.json`).
  ORIGINAL_BINDINGS = {
    "global" => {
      "cmd-q" => "app.quit",
      "cmd-h" => "app.hide",
      "cmd-alt-h" => "app.hide_others",
      "cmd-t" => "tab.new",
      "cmd-w" => "tab.close",
      "ctrl-tab" => "tab.next",
      "ctrl-shift-tab" => "tab.prev",
      "cmd-shift-]" => "tab.next",
      "cmd-shift-[" => "tab.prev",
      "cmd-alt-]" => "space.next",
      "cmd-alt-[" => "space.prev",
      "cmd-]" => "agent.next",
      "cmd-[" => "agent.prev",
      "cmd-shift-l" => "layout.switch",
      "cmd-n" => "space.new",
      "cmd-p" => "mod.open:picker",
      "cmd-shift-p" => "app.palette",
      "cmd-," => "app.settings",
      "cmd-d" => "pane.split:right",
      "cmd-shift-d" => "pane.split:down",
      "cmd-shift-w" => "pane.close",
      "cmd-shift-enter" => "pane.zoom",
      "cmd-alt-left" => "pane.go:left",
      "cmd-alt-right" => "pane.go:right",
      "cmd-alt-up" => "pane.go:up",
      "cmd-alt-down" => "pane.go:down",
      "cmd-alt-shift-left" => "pane.swap:left",
      "cmd-alt-shift-right" => "pane.swap:right",
      "cmd-alt-shift-up" => "pane.swap:up",
      "cmd-alt-shift-down" => "pane.swap:down",
      "f2" => "tab.rename",
      "shift-f2" => "space.rename",
      "cmd-/" => "app.help",
      "cmd-shift-/" => "app.help",
      "cmd-b" => "layout.toggle:sidebar",
      "cmd-=" => "app.zoom_in",
      "cmd-+" => "app.zoom_in",
      "cmd--" => "app.zoom_out",
      "cmd-0" => "app.zoom_reset"
    }.merge(
      (1..9).to_h { |index| [ "cmd-#{index}", "tab.select:#{index}" ] },
      (1..9).to_h { |index| [ "ctrl-#{index}", "space.select:#{index}" ] }
    ),
    "terminal" => {
      "cmd-f" => "terminal.search",
      "cmd-c" => "terminal.copy",
      "cmd-v" => "terminal.paste",
      "ctrl-v" => "terminal.paste_image",
      "alt-left" => "send:\eb",
      "alt-right" => "send:\ef",
      "alt-backspace" => "send:\u0017",
      "cmd-left" => "send:\u0001",
      "cmd-right" => "send:\u0005",
      "cmd-backspace" => "send:\u0015"
    }
  }.freeze

  # Command and argument names from `Herdr commands`, herdr-app 0.1.15 (2026-11-11).
  COMMANDS = {
    "space.new" => %w[name folder tab argv task machine],
    "space.close" => %w[id confirmed],
    "space.rename" => %w[id name],
    "space.move" => %w[id index],
    "tab.new" => %w[name space folder argv task mod props],
    "tab.close" => %w[id confirmed],
    "tab.rename" => %w[id name],
    "tab.move" => %w[id index],
    "pane.split" => %w[direction pane argv mod props],
    "pane.close" => %w[pane],
    "terminal.open" => %w[argv folder place name],
    "terminal.keep" => %w[terminal place],
    "terminal.park" => %w[terminal],
    "terminal.right_click" => %w[to terminal],
    "terminal.pin" => %w[terminal pinned],
    "terminal.kill" => %w[terminal],
    "space.select" => %w[index id],
    "space.next" => [],
    "space.prev" => [],
    "tab.select" => %w[index id],
    "tab.settle" => %w[id],
    "tab.unsettle" => %w[id],
    "tab.next" => [],
    "tab.prev" => [],
    "pane.zoom" => %w[pane],
    "pane.focus" => %w[pane terminal],
    "pane.go" => %w[direction],
    "pane.swap" => %w[direction pane target],
    "terminal.peek" => %w[terminal],
    "terminal.show" => %w[terminal pane],
    "terminal.copy" => [],
    "terminal.scroll" => %w[lines pages to terminal],
    "terminal.paste" => [],
    "terminal.paste_image" => [],
    "terminal.search" => [],
    "agent.focus" => %w[terminal],
    "agent.next" => [],
    "agent.prev" => [],
    "layout.switch" => %w[name],
    "layout.clone" => %w[name as],
    "mod.clone" => %w[name as],
    "layout.set" => %w[layout],
    "layout.toggle" => %w[id],
    "layout.show" => %w[id],
    "layout.hide" => %w[id],
    "layout.resize" => %w[id px weight],
    "layout.select" => %w[stack child],
    "layout.reset" => %w[name],
    "mod.open" => %w[name],
    "overlay.close" => %w[id],
    "app.help" => [],
    "app.welcome" => [],
    "app.whats_new" => [],
    "app.feedback" => %w[message from],
    "app.palette" => [],
    "app.settings" => %w[section],
    "app.check_updates" => [],
    "app.update_core" => [],
    "app.reset" => [],
    "app.theme" => %w[name],
    "app.zoom_in" => [],
    "app.zoom_out" => [],
    "app.zoom_reset" => [],
    "app.update" => [],
    "app.quit" => [],
    "app.hide" => [],
    "app.hide_others" => [],
    "app.show_all" => [],
    "window.close" => [],
    "window.minimize" => [],
    "window.maximize" => []
  }.freeze

  # herdr-app 0.1.15's shipped mods, for `<mod>.<command>` bindings.
  SHIPPED_MODS = %w[
    agents changes confirm files help machine-add menu new-menu pane peek picker prompt spaces tabs
    terminals-bar terminals-pane toast win98 workspace-chrome workspace-status worktree
  ].freeze

  # herdr-app 0.1.15's shipped layouts, for `layout:<name>` sections and `layout.switch:<name>` bindings.
  SHIPPED_LAYOUTS = %w[main terminals win98].freeze

  def test_the_leader_map_binds_every_row
    assert_equal(LEADER_MAP, section("global").slice(*LEADER_MAP.keys))
  end

  def test_no_binding_in_any_section_starts_with_the_old_semicolon_leader
    old = keys.values.grep(Hash).flat_map(&:keys).grep(/\A;(\s|\z)/)

    assert_empty(old, "a `; ` binding would hijack a typed `;` in terminals")
  end

  def test_the_worktree_key_splits_a_prompt_below_the_focused_pane
    binding = section("global")["f13 w n"]

    refute_nil(binding, "`f13 w n` is unbound")
    assert_equal("pane.split", binding["command"])
    assert_equal("down", binding.dig("args", "direction"))
    assert_equal(%w[sh -c], binding.dig("args", "argv")&.first(2))
  end

  def test_the_retired_leader_keys_stay_unbound
    retired = [ "f13 a", "f13 shift-a", "f13 w" ]

    assert_empty(terminal_bindings.keys & retired, "a leader category binds nothing itself")
    assert_equal("pane.close", terminal_bindings["f13 x"])
  end

  def test_the_freed_leader_keys_stay_unbound
    freed = [ "f13 shift-b" ]

    assert_empty(terminal_bindings.keys & freed, "a freed leader key binds nothing")
  end

  def test_no_key_is_both_a_binding_and_a_prefix
    [ terminal_bindings, *layout_sections.map { |name| section("global").merge(section(name)) } ].each do |effective|
      strokes = effective.keys.map { |key| key.split(" ") }
      prefixes = strokes.select { |stroke| strokes.any? { |other| other.size > stroke.size && other.first(stroke.size) == stroke } }

      assert_empty(prefixes.map { |stroke| stroke.join(" ") }, "bound and also the start of a longer sequence")
    end
  end

  def test_f13_l_switches_portrait_to_landscape
    assert_equal("layout.switch:landscape", section("layout:portrait").fetch("f13 l"))
    assert_equal([ "f13 f", "f13 g", "f13 i", "f13 l" ], section("layout:portrait").keys.sort)
  end

  def test_landscape_steps_spaces_in_folder_order_and_switches_to_portrait
    expected = {
      "alt-down" => "space-folders.next", "ctrl-shift-pagedown" => "space-folders.next", "f13 ]" => "space-folders.next",
      "cmd-alt-]" => "space-folders.next", "ctrl-alt-cmd-]" => "space-folders.next",
      "alt-up" => "space-folders.prev", "ctrl-shift-pageup" => "space-folders.prev", "f13 [" => "space-folders.prev",
      "cmd-alt-[" => "space-folders.prev", "ctrl-alt-cmd-[" => "space-folders.prev",
      "f13 l" => "layout.switch:portrait"
    }

    assert_equal(expected, section("layout:landscape"))
    refute(section("layout:landscape").keys.any? { |key| key.start_with?("ctrl-space") })
  end

  def test_every_layout_section_names_an_installed_layout
    allowed = SHIPPED_LAYOUTS + installed_layouts
    names = layout_sections.map { |name| name.delete_prefix("layout:") }
    switch_targets = all_actions.filter_map { |action| layout_switch_target(action) }

    assert_empty(names - allowed, "layout sections for a layout that is not installed")
    assert_empty(switch_targets - allowed, "layout.switch targets a layout that is not installed")
  end

  def test_the_chords_repeat_their_leader_twins
    twins = CHORD_TWINS.transform_values { |leader_key| LEADER_MAP.fetch(leader_key) }

    assert_equal(twins, section("global").slice(*CHORD_TWINS.keys))
  end

  def test_every_action_is_reachable_without_cmd
    assert_equal(LINUX_GLOBAL_DEFAULTS, section("global").slice(*LINUX_GLOBAL_DEFAULTS.keys))

    reachable = terminal_bindings.reject { |key, _action| uses_cmd?(key) }.values
    missing = cmd_actions.reject { |action| reachable.include?(action) }

    assert_empty(missing, "bound only under a cmd key, so Linux needs the Super key")
  end

  def test_object_bindings_name_real_commands_and_arguments
    objects = all_actions.grep(Hash)

    refute_empty(objects, "keys.json has no object bindings")
    objects.each { |action| assert_real_command_and_arguments(action) }
    all_actions.grep(String).each do |action|
      assert(known_string_action?(action), "unknown command in #{action.inspect}")
    end
  end

  #: -> void
  def test_every_opened_mod_exists
    opened = all_actions.grep(String).filter_map { |action| action.delete_prefix("mod.open:") if action.start_with?("mod.open:") }

    refute_empty(opened, "keys.json opens no mod")
    assert_empty(opened - mods - installed_mods, "mod.open names a mod that is neither shipped nor installed")
  end

  def test_the_leader_has_no_enter_binding
    refute(all_keys.any? { |key| key.match?(/\Af13 (shift-)?enter\z/) }, "`f13 enter` must stay unbound")
  end

  #: -> void
  def test_space_opens_the_space_finder_in_a_terminal
    refute(section("terminal").key?("f13 space"), "a terminal override hides the `space-finder` mod")
    assert_equal("mod.open:space-finder", terminal_bindings["f13 space"])
  end

  def test_terminal_copy_and_paste_work_without_super
    assert_equal(
      { "ctrl-shift-c" => "terminal.copy", "ctrl-shift-v" => "terminal.paste" },
      section("terminal").slice("ctrl-shift-c", "ctrl-shift-v")
    )
  end

  def test_portrait_layout_splits_the_follow_keys_down
    follow_keys = %w[f13\ f f13\ g f13\ i]

    follow_keys.each do |key|
      expected = section("global").fetch(key).then { |action| action.merge("args" => action["args"].merge("direction" => "down")) }

      assert_equal(expected, section("layout:portrait").fetch(key), key)
      assert_equal("right", section("global").dig(key, "args", "direction"), key)
    end
  end

  def test_shifted_keys_have_both_spellings
    global = section("global")

    SHIFTED_SPELLINGS.each do |table, other|
      action = LEADER_MAP.fetch(table)

      assert_equal([ action, action ], global.values_at(table, other), "#{table} and #{other}")
    end
  end

  def test_the_cmd_defaults_stay
    ORIGINAL_BINDINGS.each do |name, bindings|
      assert_equal(bindings, section(name).slice(*bindings.keys), name)
    end
  end

  private

  #: -> Hash[String, Hash[String, untyped]]
  def keys
    @keys ||= JSON.parse(File.read(KEYS))
  end

  #: (String) -> Hash[String, untyped]
  def section(name)
    keys.fetch(name, {})
  end

  # What a key does with a terminal focused: a terminal binding wins over a global one.
  #: -> Hash[String, untyped]
  def terminal_bindings
    section("global").merge(section("terminal"))
  end

  # The names of the layout:<name> sections: a key there wins over a global one while that layout shows.
  #: -> Array[String]
  def layout_sections
    keys.keys.grep(/\Alayout:/)
  end

  #: -> Array[String]
  def all_keys
    ([ "global", "terminal" ] + layout_sections).flat_map { |name| section(name).keys }
  end

  #: -> Array[untyped]
  def all_actions
    ([ "global", "terminal" ] + layout_sections).flat_map { |name| section(name).values }
  end

  # The actions bound under a cmd key, less the macOS app-menu ones and the `send:` of one control
  # byte, such as cmd-left's ctrl-a, which a Linux user types directly.
  #: -> Array[untyped]
  def cmd_actions
    (section("global").to_a + section("terminal").to_a)
      .select { |key, _action| uses_cmd?(key) }
      .map(&:last)
      .uniq
      .reject { |action| MACOS_ONLY_ACTIONS.include?(action) || typed_control_byte?(action) }
  end

  #: (String) -> bool
  def uses_cmd?(key)
    key.split(" ").any? { |stroke| stroke.match?(/(?:\A|-)cmd-/) }
  end

  #: (untyped) -> bool
  def typed_control_byte?(action)
    action.is_a?(String) && action.match?(/\Asend:[\u0000-\u001f]\z/)
  end

  #: (Hash[String, untyped]) -> void
  def assert_real_command_and_arguments(action)
    command = action["command"]

    assert_includes(COMMANDS.keys, command, "unknown command in #{action.inspect}")
    assert_empty(action.fetch("args", {}).keys - COMMANDS.fetch(command), "unknown argument in #{action.inspect}")
  end

  #: (String) -> bool
  def known_string_action?(action)
    command = action.split(":", 2).first
    return true if command == "send" || COMMANDS.key?(command)

    mod, name = command.split(".", 2)
    !name.nil? && (mods + installed_mods).include?(mod)
  end

  #: -> Array[String]
  def mods
    SHIPPED_MODS
  end

  # The layout a binding switches to, in the string form `layout.switch:<name>` or the object form
  # `{"command": "layout.switch", "args": {"name": <name>}}`; nil for any other binding.
  #: (untyped) -> String?
  def layout_switch_target(action)
    return action.delete_prefix("layout.switch:") if action.is_a?(String) && action.start_with?("layout.switch:")

    action.dig("args", "name") if action.is_a?(Hash) && action["command"] == "layout.switch"
  end

  # The names of the layouts that packages.conf installs (HERDR_APP_LAYOUTS, `<name>=<owner>/<repo>[@X.Y.Z][:<file>]`).
  #: -> Array[String]
  def installed_layouts
    stdout, status = Open3.capture2("bash", "-c", %(source "$0"; printf "%s\\n" "${HERDR_APP_LAYOUTS[@]}"), PACKAGES)
    assert_predicate(status, :success?, "packages.conf does not source")
    stdout.lines(chomp: true).map { |entry| entry.split("=", 2).first }
  end

  # The names of the third-party mods that packages.conf installs (HERDR_APP_MODS, `<name>=<owner>/<repo>:<path>`).
  #: -> Array[String]
  def installed_mods
    @installed_mods ||= read_installed_mods
  end

  # packages.conf, sourced in a fresh bash: once per test, through installed_mods.
  #: -> Array[String]
  def read_installed_mods
    stdout, status = Open3.capture2("bash", "-c", %(source "$0"; printf "%s\\n" "${HERDR_APP_MODS[@]}"), PACKAGES)
    assert_predicate(status, :success?, "packages.conf does not source")
    stdout.lines(chomp: true).map { |entry| entry.split("=", 2).first }
  end
end

# The `f13 w n` prompt: the exact argv from keys.json, run with a stub worktree-create under a temporary HOME
# and a logging stub herdr-app-pane on PATH, with the keys on stdin.
class HerdrAppWorktreePromptTest < Minitest::Test
  def setup
    @home = Dir.mktmpdir("prompt-home")
    @bin = File.join(@home, "bin")
    @create_log = File.join(@home, "create.log")
    @pane_log = File.join(@home, "pane.log")
    write_stub(File.join(@home, ".config/git/worktree-tools/worktree-create"), create_stub)
    write_stub(File.join(@bin, "herdr-app-pane"), %(#!/bin/sh\necho "$@" >> "#{@pane_log}"\n))
  end

  def teardown
    FileUtils.rm_rf(@home)
  end

  def test_worktree_prompt_exits_on_an_empty_name
    _, status = run_prompt("\n")

    assert_predicate(status, :success?)
    refute_path_exists(@create_log, "worktree-create ran for an empty name")
    assert_equal([ "close" ], logged(@pane_log))
  end

  def test_worktree_prompt_opens_the_change_space_with_focus
    output, status = run_prompt("12-agent-keys\n")

    assert_predicate(status, :success?, output)
    assert_equal([ "--no-space 12-agent-keys" ], logged(@create_log))
    assert_equal([ "open #{@home}/.worktrees/12-agent-keys --worktree --focus", "close" ], logged(@pane_log))
  end

  def test_worktree_prompt_waits_for_a_key_after_an_error
    Open3.popen2e(prompt_environment, *prompt_argv) do |stdin, output, waiter|
      stdin.write("broken\n")
      seen = read_until(output, "Press a key to close.")

      assert_match(/not a git repository/, seen)
      assert_nil(waiter.join(0.3), "the prompt closed without a key press")
      refute_path_exists(@pane_log, "the prompt closed before a key press")

      stdin.write("k")
      stdin.close
      assert_predicate(waiter.value, :success?)
    end
    assert_equal([ "close" ], logged(@pane_log))
  end

  private

  def prompt_argv
    binding = JSON.parse(File.read(HerdrAppKeysTest::KEYS)).dig("global", "f13 w n")
    refute_nil(binding, "`f13 w n` is unbound")
    binding.dig("args", "argv")
  end

  def prompt_environment
    { "HOME" => @home, "PATH" => "#{@bin}:#{ENV.fetch('PATH')}" }
  end

  def run_prompt(input)
    output, status = Open3.capture2e(prompt_environment, *prompt_argv, stdin_data: input)
    [ output, status ]
  end

  def logged(path)
    File.exist?(path) ? File.readlines(path, chomp: true) : []
  end

  def read_until(io, text)
    seen = +""
    until seen.include?(text)
      raise "no #{text.inspect} within 5 s, saw #{seen.inspect}" unless io.wait_readable(5)

      seen << io.readpartial(1024)
    end
    seen
  end

  def write_stub(path, body)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, body)
    File.chmod(0o755, path)
  end

  def create_stub
    <<~SH
      #!/bin/sh
      echo "$@" >> "#{@create_log}"
      if [ "$2" = broken ]; then echo "fatal: not a git repository" >&2; exit 1; fi
      echo "#{@home}/.worktrees/$2"
    SH
  end
end
