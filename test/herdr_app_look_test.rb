#!/usr/bin/env ruby
require "minitest/autorun"
require "json"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# Phase 4 of herdr-app, the look: the sidebar on the right of the right layout, the Solunized blue themes
# and the herdr TUI's cards on a frame.
class HerdrAppLookTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  PACKAGE = File.join(REPO_ROOT, "herdr-app/.config/herdr-app")
  GHOSTTY_THEMES = File.join(REPO_ROOT, "ghostty/.config/ghostty/themes")
  SOLUNIZED_DIR = ENV.fetch("SOLUNIZED_DIR", File.expand_path("~/Developer/solunized"))
  SHIPPED_TABS = File.expand_path("~/.config/herdr-app/mods/tabs")
  PERSONAL_PAIR = { "light" => "solunized-light-blue", "dark" => "solunized-dark-blue" }.freeze
  OWNED_THEMES = PERSONAL_PAIR.values.freeze
  SHIPPED_PADDING_TERM = " - (sidebar?.hidden ? 0 : sidebar?.size?.px ?? 0)".freeze
  SHIPPED_PANEL_CODE = [
    "shared, ",
    "    try { this.panels = JSON.parse(localStorage.getItem(\"panels\") ?? \"{}\"); } catch { this.panels = {}; }\n    if (!this.panels || typeof this.panels !== \"object\" || Array.isArray(this.panels)) this.panels = {};\n",
    "  // The side panel is remembered per space: switching shows that space's choice\n  // (closed if it never had one), and opening or closing it records it.\n  syncPanel(space, panel, body, enabled) {\n    if (!space || !panel) return;\n    const now = panel.hidden ? null : body?.active ?? null;\n    if (space.id !== this.space) {\n      const first = this.space === undefined;\n      this.space = space.id; this.pending = null;\n      if (!(first && !(space.id in this.panels))) {\n        const stored = this.panels[space.id] ?? null, want = enabled.includes(stored) ? stored : null;\n        if (want !== now) {\n          this.pending = { want, until: Date.now() + 1000 };\n          if (want) { run(\"layout.select\", { stack: \"panel-body\", child: want }); run(\"layout.show\", { id: \"panel\" }); }\n          else run(\"layout.hide\", { id: \"panel\" });\n          return;\n        }\n      }\n    }\n    // Until the restore lands (or something else won), the old state isn't a choice.\n    if (this.pending) {\n      if (this.pending.want !== now && Date.now() < this.pending.until) return;\n      this.pending = null;\n    }\n    if (this.panels[space.id] === now) return;\n    this.panels[space.id] = now;\n    localStorage.setItem(\"panels\", JSON.stringify(this.panels));\n  }\n\n",
    "    const panel = find(root, \"panel\"), body = find(root, \"panel-body\");\n    const enabled = shared(\"workspace.panels\") ?? [\"files\", \"changes\"];\n    this.syncPanel(space, panel, body, enabled);\n    const panelButton = (id, label, icon) => {\n      const on = panel && !panel.hidden && body?.active === id;\n      return h_flex().id(`panel-${id}`).h(26).px(8).gap(5).flex_none().items_center().rounded(6)\n        .text_size(12).bg(on ? t.selected : t.chrome).text_color(on ? t.foreground : t.muted)\n        .hover(s => s.bg(t.hover)).on_mouse_down(\"left\", stop)\n        .on_click(() => {\n          if (on) run(\"layout.hide\", { id: \"panel\" });\n          else { run(\"layout.select\", { stack: \"panel-body\", child: id }); run(\"layout.show\", { id: \"panel\" }); }\n        }).child(svg(icon).size(14)).child(label);\n    };\n",
    "      .when(enabled.includes(\"files\"), el => el.child(panelButton(\"files\", \"Files\", \"mods/files/file.svg\")))\n      .when(enabled.includes(\"changes\"), el => el.child(panelButton(\"changes\", \"Changes\", \"mods/changes/changes.svg\")))\n"
  ].freeze
  CLONED_PADDING = "Math.max(10, (root.traffic_lights[0] + 64) / settings().zoom)".freeze

  def test_the_sidebar_is_the_last_child_of_the_root
    assert_equal(%w[work sidebar], layout.fetch("children").map { |child| child["id"] })
  end

  def test_the_sidebar_keeps_the_space_folders_and_agents_lists
    sidebar = find_node(layout, "sidebar")

    refute_nil(sidebar, "right.json has no sidebar")
    assert_equal(%w[agents space-folders], collect_mods(sidebar).intersection(%w[space-folders agents]).sort)
  end

  def test_the_golden_ratio_block_lives_in_the_work_column_not_the_sidebar
    work = find_node(layout, "work")

    assert_equal("golden-ratio", work.fetch("children").last["id"])
    assert_nil(find_node(find_node(layout, "sidebar"), "golden-ratio"))
  end

  def test_the_root_theme_is_the_blue_pair
    assert_equal(PERSONAL_PAIR, layout["theme"])
  end

  def test_the_tabs_bar_shows_the_cloned_tabs_mod
    assert_equal("tabs-right", find_node(layout, "tabs")&.dig("content", "mod"))
    refute_includes(collect_mods(layout), "tabs")
  end

  def test_panes_are_cards_on_the_frame
    assert_equal(cards_on_a_frame, pane_frame)
    assert_equal("canvas", layout["background"])
    OWNED_THEMES.each do |name|
      colors = owned_theme(name).fetch("colors")

      refute_equal(colors.fetch("canvas"), colors.fetch("background"), "#{name}: cards must stand out from the frame")
      refute_includes(colors.values_at("canvas", "background"), colors.fetch("border"), "#{name}: the border must show")
    end
  end

  def test_settings_leave_the_accent_to_the_theme
    settings = JSON.parse(File.read(File.join(PACKAGE, "settings.json")))

    refute(settings.key?("colors"), "settings.json colors override every theme's accent: #{settings['colors']}")
  end

  def test_each_owned_theme_has_a_theme_file
    OWNED_THEMES.each do |name|
      theme = owned_theme(name)

      assert_equal(16, theme.fetch("ansi").size, name)
      %w[background foreground selection cursor].each { |key| assert_match(/\A#\h{6}\z/, theme.fetch(key), name) }
      assert_kind_of(Hash, theme.fetch("colors"), name)
    end
  end

  def test_the_herdr_app_themes_match_ghosttys_solunized_colors
    OWNED_THEMES.each do |name|
      appearance = name[/\Asolunized-(light|dark)-/, 1]

      assert_equal(ghostty_terminal_colors(appearance), terminal_colors(owned_theme(name)), name)
    end
  end

  def test_the_themes_match_the_solunized_dist
    dist = File.join(SOLUNIZED_DIR, "dist", "herdr-app")
    skip("no Solunized checkout at #{dist}") unless File.directory?(dist)

    OWNED_THEMES.each do |name|
      expected = File.read(File.join(dist, "#{name}.json"))

      assert_equal(expected, File.read(theme_path(name)), "#{name} drifted from #{dist}")
    end
  end

  def test_the_cloned_tabs_mod_pads_without_the_sidebar_width
    source = mod_source("tabs-right", "main.js")

    assert_includes(source, CLONED_PADDING)
    refute_includes(source, "sidebar?.size?.px")
  end

  def test_the_cloned_tabs_mod_differs_from_tabs_only_in_the_padding
    shipped_main = File.join(SHIPPED_TABS, "main.js")
    skip("no shipped tabs mod at #{SHIPPED_TABS}") unless File.file?(shipped_main)
    shipped = File.read(shipped_main)

    assert_includes(shipped, SHIPPED_PADDING_TERM, "the shipped tabs mod changed its padding: re-clone it")
    assert_equal(cloned_main(shipped), mod_source("tabs-right", "main.js"))
    assert_clone_names_tabs_as_its_source
    shipped_assets.each do |path|
      assert_equal(File.binread(path), File.binread(File.join(mod_folder("tabs-right"), File.basename(path))), path)
    end
  end

  #: () -> void
  def test_the_cloned_tabs_mod_keeps_no_panel_state
    source = mod_source("tabs-right", "main.js")

    %w[panel-body syncPanel workspace.panels panelButton localStorage].each { |term| refute_includes(source, term) }
    refute_match(/\bshared\b/, source)
  end

  #: () -> void
  def test_the_work_body_holds_only_the_main_block
    assert_equal(%w[main], find_node(layout, "work-body").fetch("children").map { |child| child["id"] })
    assert_nil(find_node(layout, "panel"))
  end

  def test_herdr_app_accepts_the_cloned_tabs_mod
    assert_herdr_app_accepts("tabs-right")
  end

  private

  def layout
    @layout ||= JSON.parse(File.read(File.join(PACKAGE, "layouts/right.json")))
  end

  def find_node(node, id)
    case node
    when Hash
      return node if node["id"] == id

      node.each_value.lazy.filter_map { |child| find_node(child, id) }.first
    when Array then node.lazy.filter_map { |child| find_node(child, id) }.first
    end
  end

  def collect_mods(node)
    case node
    when Hash then [ node["mod"] ].grep(String) + node.each_value.flat_map { |child| collect_mods(child) }
    when Array then node.flat_map { |child| collect_mods(child) }
    else []
    end
  end

  def pane_frame
    pane = find_node(layout, "main").dig("content", "pane")
                                    .slice("background", "border", "focus", "radius", "gap", "lone")
    body = find_node(layout, "work-body").slice("padding", "gap")

    { "pane" => pane, "body" => body }
  end

  def cards_on_a_frame
    {
      "pane" => {
        "background" => "background", "border" => { "width" => 1, "color" => "border" },
        "focus" => { "width" => 1, "color" => "accent" }, "radius" => 10, "gap" => 8, "lone" => true
      },
      "body" => { "padding" => 8, "gap" => 8 }
    }
  end

  def theme_path(name)
    File.join(PACKAGE, "themes/#{name}.json")
  end

  def owned_theme(name)
    path = theme_path(name)
    flunk("no theme file #{path}") unless File.file?(path)

    JSON.parse(File.read(path))
  end

  def terminal_colors(theme)
    theme.slice("background", "foreground", "selection", "cursor").merge("ansi" => theme.fetch("ansi"))
         .transform_values { |value| value.is_a?(Array) ? value.map(&:downcase) : value.downcase }
  end

  # Ghostty's solunized theme, named as a herdr-app theme names its terminal colors.
  def ghostty_terminal_colors(appearance)
    settings = File.readlines(File.join(GHOSTTY_THEMES, "solunized-#{appearance}"), chomp: true)
                   .filter_map { |line| line.split(/\s*=\s*/, 2) if line.include?("=") }
    slots = settings.select { |key, _| key == "palette" }.to_h { |_, value| value.split("=", 2) }
    plain = settings.reject { |key, _| key == "palette" }.to_h

    {
      "background" => plain.fetch("background"), "foreground" => plain.fetch("foreground"),
      "selection" => plain.fetch("selection-background"), "cursor" => plain.fetch("cursor-color"),
      "ansi" => (0..15).map { |index| slots.fetch(index.to_s) }
    }.transform_values { |value| value.is_a?(Array) ? value.map(&:downcase) : value.downcase }
  end

  def mod_folder(mod)
    File.join(PACKAGE, "mods", mod)
  end

  def mod_source(mod, name)
    path = File.join(mod_folder(mod), name)
    flunk("no #{path}") unless File.file?(path)

    File.read(path)
  end

  # The shipped tabs main.js as `herdr-app do mod.clone` writes it (asset paths under mods/tabs-right/),
  # with two hand edits: the padding drops the sidebar-width term, and the Files and Changes panel code goes.
  def cloned_main(shipped)
    SHIPPED_PANEL_CODE.reduce(shipped.gsub("mods/tabs/", "mods/tabs-right/").sub(SHIPPED_PADDING_TERM, "")) do |source, code|
      source.sub(code, "")
    end
  end

  # mod.clone adds cloned_from to mod.json and changes nothing else in it.
  def assert_clone_names_tabs_as_its_source
    shipped = JSON.parse(File.read(File.join(SHIPPED_TABS, "mod.json")))
    clone = JSON.parse(mod_source("tabs-right", "mod.json"))

    assert_equal("tabs", clone.dig("cloned_from", "name"))
    assert_equal(shipped, clone.except("cloned_from"))
  end

  # Every file of the shipped tabs mod that the clone keeps unchanged: not main.js, not mod.json (the clone
  # names its source there), and nothing herdr-app generates.
  def shipped_assets
    names = Dir.children(SHIPPED_TABS).reject do |name|
      %w[main.js mod.json jsconfig.json].include?(name) || name.end_with?(".d.ts")
    end
    names.map { |name| File.join(SHIPPED_TABS, name) }
  end

  def assert_herdr_app_accepts(mod)
    skip("herdr-app is not installed") unless installed?("herdr-app")

    output, status = Dir.mktmpdir("hal", "/tmp") do |home|
      Open3.capture2e({ "HERDR_APP_HOME" => home }, "herdr-app", "check", mod_folder(mod))
    end

    assert(status.success?, output)
  end

  def installed?(command)
    system("command -v #{command} >/dev/null 2>&1")
  end
end
