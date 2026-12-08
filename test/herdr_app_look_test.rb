#!/usr/bin/env ruby
require "minitest/autorun"
require "json"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# Phase 4 of herdr-app, the look: the sidebar on the right of the right layout, the Solunized blue themes
# and the sheet: one rounded surface on the chrome.
class HerdrAppLookTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  PACKAGE = File.join(REPO_ROOT, "herdr-app/.config/herdr-app")
  GHOSTTY_THEMES = File.join(REPO_ROOT, "ghostty/.config/ghostty/themes")
  SOLUNIZED_DIR = ENV.fetch("SOLUNIZED_DIR", File.expand_path("~/Developer/solunized"))
  SHIPPED = File.expand_path("~/.config/herdr-app")
  SHIPPED_MAIN = File.join(SHIPPED, "layouts/main.json")
  SHIPPED_TABS = File.join(SHIPPED, "mods/tabs")
  SHIPPED_PANE = File.join(SHIPPED, "mods/pane")
  SHIPPED_SHEET_PANE = File.join(SHIPPED, "mods/sheet-pane")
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
  SHEET = {
    "background" => "background",
    "corners" => { "radii" => [ 11, 11, 11, 11 ], "outside" => "chrome" },
    "divider" => { "width" => 1, "color" => "border" }
  }.freeze
  MAIN_BLOCK = {
    "background" => "border",
    "content" => {
      "tab" => "active",
      "pane" => {
        "gap" => 1, "background" => "background", "border" => { "width" => 1, "color" => "background" },
        "focus" => { "width" => 1, "color" => "accent" }, "focus_lone" => false, "veil" => 0.15, "lone" => true,
        "header" => { "content" => { "mod" => "pane-right" }, "program_background" => true, "height" => 32 }
      }
    }
  }.freeze
  SHIPPED_TAB_BAR_LINE = ".border_b(1).border_color(t.border)".freeze
  MARGINS = %w[sheet-left-margin sheet-right-margin work-bottom].freeze
  SHIPPED_PANE_FILL = ".bg(t.background)\n".freeze
  SHIPPED_PANE_LINE = "      .when(!bottom, el => el.border_b(1))\n".freeze
  SHIPPED_PANE_READ = "    const t = theme();\n    const p = this.me();\n    if (!p) return div();\n".freeze
  PANE_READ = "    const p = this.me();\n    if (!p) return div();\n" \
              "    const background = p.program_background;\n" \
              "    const t = background ? programInk(theme(), background) : theme();\n".freeze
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

  #: () -> void
  def test_the_sheet_holds_the_ported_look
    assert_equal(SHEET, find_node(layout, "sheet").slice("background", "corners", "divider"))
    assert_equal(MAIN_BLOCK, find_node(layout, "main").slice("background", "content"))
  end

  #: () -> void
  def test_the_root_paints_chrome_with_main_terminal_padding
    assert_equal("chrome", layout["background"])
    assert_equal([ 6, 18 ], layout["terminal_padding"])
    refute(layout.key?("divider"), "the root divider between the work column and the sidebar must go")
  end

  #: () -> void
  def test_the_sheet_stands_out_from_the_chrome
    OWNED_THEMES.each do |name|
      colors = owned_theme(name).fetch("colors")

      refute_equal(colors.fetch("chrome"), colors.fetch("background"), "#{name}: the sheet must stand out from chrome")
      refute_includes(colors.values_at("background", "chrome"), colors.fetch("border"), "#{name}: the border must show")
    end
  end

  #: () -> void
  def test_the_work_column_order
    assert_equal(%w[tabs work-body work-bottom status golden-ratio], child_ids(find_node(layout, "work")))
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

  #: () -> void
  def test_the_cloned_tabs_mod_differs_from_tabs_only_in_the_hand_edits
    shipped_main = File.join(SHIPPED_TABS, "main.js")
    skip("no shipped tabs mod at #{SHIPPED_TABS}") unless File.file?(shipped_main)
    shipped = File.read(shipped_main)

    assert_includes(shipped, SHIPPED_PADDING_TERM, "the shipped tabs mod changed its padding: re-clone it")
    assert_includes(shipped, SHIPPED_TAB_BAR_LINE, "the shipped tabs mod changed its bar line: re-clone it")
    assert_equal(cloned_main(shipped), mod_source("tabs-right", "main.js"))
    assert_clone_names_its_source("tabs-right", SHIPPED_TABS, "tabs")
    assert_assets_equal_shipped("tabs-right", SHIPPED_TABS)
  end

  #: () -> void
  def test_the_cloned_tabs_mod_draws_no_line_under_the_bar
    refute_includes(mod_source("tabs-right", "main.js"), "border_b(")
  end

  #: () -> void
  def test_the_cloned_tabs_mod_keeps_no_panel_state
    source = mod_source("tabs-right", "main.js")

    %w[panel-body syncPanel workspace.panels panelButton localStorage].each { |term| refute_includes(source, term) }
    refute_match(/\bshared\b/, source)
  end

  #: () -> void
  def test_the_sheet_holds_only_the_main_block
    assert_equal(%w[sheet-left-margin sheet sheet-right-margin], child_ids(find_node(layout, "work-body")))
    assert_equal(%w[main], child_ids(find_node(layout, "sheet")))
    assert_nil(find_node(layout, "panel"))
  end

  #: () -> void
  def test_the_layout_mirrors_the_shipped_main_layout
    skip("no shipped main layout at #{SHIPPED_MAIN}") unless File.file?(SHIPPED_MAIN)

    assert_equal(main_with_the_mirror_edits(JSON.parse(File.read(SHIPPED_MAIN))), layout)
  end

  #: () -> void
  def test_the_layout_keeps_the_shipped_key_order
    skip("no shipped main layout at #{SHIPPED_MAIN}") unless File.file?(SHIPPED_MAIN)

    assert_same_key_order(JSON.parse(File.read(SHIPPED_MAIN)), layout, "root")
  end

  #: () -> void
  def test_sheet_margin_sets_the_three_margins
    option = layout.dig("options", "sheet_margin")
    patches = option.fetch("set")

    assert_equal(%w[0 4 8 12], option.fetch("choices").map { |choice| choice["value"] })
    assert_equal(%w[0 4 12], patches.keys)
    assert_equal(MARGINS.to_h { |id| [ id, { "hidden" => true } ] }, patches.fetch("0"))
    %w[4 12].each { |value| assert_equal(MARGINS.to_h { |id| [ id, { "size" => { "px" => value.to_i } } ] }, patches.fetch(value)) }
  end

  #: () -> void
  def test_the_authored_margins_match_the_default
    option = layout.dig("options", "sheet_margin")

    assert_equal("8", option.fetch("default"))
    MARGINS.each do |id|
      assert_equal({ "px" => 8 }, find_node(layout, id).fetch("size"), id)
      refute(find_node(layout, id).key?("hidden"), id)
    end
  end

  #: () -> void
  def test_pane_gaps_rounds_each_pane_instead_of_the_sheet
    patches = layout.dig("options", "pane_gaps", "set")

    assert_equal(%w[4 8 12], patches.keys)
    patches.each do |value, patch|
      assert_nil(patch.fetch("sheet").fetch("corners"), value)
      assert_equal(value.to_i, patch.dig("main", "content", "pane", "gap"), value)
      assert_equal([ 11, 11, 11, 11 ], patch.dig("main", "content", "pane", "corners", "radii"), value)
    end
  end

  #: () -> void
  def test_every_option_patch_names_one_existing_node
    patched_ids.each { |id| refute_nil(find_node(layout, id), "an option patches #{id}, which right.json lacks") }
    counts = node_ids(layout).tally
    patched_ids.each { |id| assert_equal(1, counts[id], "#{id} must occur exactly once in right.json") }
    assert_empty(counts.select { |_, count| count > 1 }.keys, "right.json repeats node ids")
  end

  #: () -> void
  def test_the_options_patch_disjoint_nodes
    by_option = layout.fetch("options").transform_values { |option| option.fetch("set").values.flat_map(&:keys).uniq }

    assert_equal(%w[pane_gaps sheet_margin], by_option.keys)
    assert_empty(by_option.values.reduce(:&))
  end

  #: () -> void
  def test_the_pane_headers_show_the_cloned_pane_mod
    header = find_node(layout, "main").dig("content", "pane", "header")

    assert_equal("pane-right", header.dig("content", "mod"))
    assert_equal(32, header["height"])
    assert(header["program_background"])
    refute_includes(collect_mods(layout), "pane")
  end

  #: () -> void
  def test_the_cloned_pane_mod_differs_from_pane_only_in_the_hand_edits
    skip("no shipped pane mod at #{SHIPPED_PANE}") unless File.file?(File.join(SHIPPED_PANE, "main.js"))
    skip("no shipped sheet-pane mod at #{SHIPPED_SHEET_PANE}") unless File.file?(File.join(SHIPPED_SHEET_PANE, "main.js"))

    assert_equal(cloned_pane(File.read(File.join(SHIPPED_PANE, "main.js"))), mod_source("pane-right", "main.js"))
    assert_equal(
      JSON.parse(File.read(File.join(SHIPPED_PANE, "mod.json"))).merge("cloned_from" => { "name" => "pane", "version" => "0.1.20" }),
      JSON.parse(mod_source("pane-right", "mod.json"))
    )
    assert_clone_names_its_source("pane-right", SHIPPED_PANE, "pane")
    assert_assets_equal_shipped("pane-right", SHIPPED_PANE)
  end

  #: () -> void
  def test_the_cloned_pane_mod_drops_its_fill_and_line_under_a_program
    source = mod_source("pane-right", "main.js")

    assert_includes(source, ".when(!background, el => el.bg(t.background))")
    refute_includes(source, ".bg(t.background)\n")
    refute_includes(source, "border_b(")
  end

  #: () -> void
  def test_herdr_app_accepts_the_cloned_pane_mod
    assert_herdr_app_accepts("pane-right")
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

  # The keys two matching objects share keep one relative order; array elements pair up by id. The sidebar is
  # authored here, not mirrored, so it is left out.
  def assert_same_key_order(shipped, ours, path)
    return if shipped.is_a?(Hash) && shipped["id"] == "sidebar"

    case [ shipped, ours ]
    in [ Hash, Hash ]
      shared = shipped.keys & ours.keys
      assert_equal(shipped.keys & shared, ours.keys & shared, "#{path}: key order differs from the shipped layout")
      shared.each { |key| assert_same_key_order(shipped[key], ours[key], "#{path}.#{key}") }
    in [ Array, Array ]
      shipped.each_with_index do |item, index|
        match = item.is_a?(Hash) && item["id"] ? ours.find { |other| other.is_a?(Hash) && other["id"] == item["id"] } : ours[index]
        assert_same_key_order(item, match, "#{path}[#{item.is_a?(Hash) ? item['id'] : index}]") if match
      end
    else nil
    end
  end

  def node_ids(node)
    case node
    when Hash then [ node["id"] ].compact + node.each_value.flat_map { |child| node_ids(child) }
    when Array then node.flat_map { |child| node_ids(child) }
    else []
    end
  end

  def patched_ids
    layout.fetch("options").values.flat_map { |option| option.fetch("set").values.flat_map(&:keys) }
  end

  # The nine mirror edits: shipped main.json 0.1.19 becomes right.json.
  def main_with_the_mirror_edits(shipped)
    root = Marshal.load(Marshal.dump(shipped))
    sidebar, work = root.fetch("children")
    body = find_node(work, "work-body")
    root["children"] = [ with_the_work_extras(work), find_node(layout, "sidebar") ]
    root.delete("preview")
    root.merge!(layout.slice("theme", "cloned_from"))
    root["options"] = root.fetch("options").slice("pane_gaps").merge(layout.dig("options").slice("sheet_margin"))
    root["options"]["pane_gaps"]["set"].each_value { |patch| patch.delete("panel") }
    sidebar.clear
    body["children"].first.delete("hidden")
    root
  end

  def with_the_work_extras(work)
    find_node(work, "tabs").merge!("content" => { "mod" => "tabs-right" }, "size" => { "px" => 42 })
    find_node(work, "sheet")["children"].reject! { |child| child["id"] == "panel" }
    find_node(work, "main").dig("content", "pane", "header", "content")["mod"] = "pane-right"
    work["children"] += %w[status golden-ratio].map { |id| find_node(layout, id) }
    work
  end

  # The shipped pane mod as `herdr-app do mod.clone` writes it (asset paths under mods/pane-right/), with
  # four hand edits: programInk (the shipped sheet-pane's), the pane read before the theme, no fill under a
  # program background, and no line beneath the header.
  def cloned_pane(shipped)
    ink = program_ink_source
    shipped.gsub("mods/pane/", "mods/pane-right/")
           .sub("export default class Pane", "#{ink}\nexport default class Pane")
           .sub(SHIPPED_PANE_READ, PANE_READ)
           .sub(SHIPPED_PANE_FILL.rstrip, ".when(!background, el => el.bg(t.background))")
           .sub(SHIPPED_PANE_LINE, "")
  end

  def program_ink_source
    source = File.read(File.join(SHIPPED_SHEET_PANE, "main.js"))
    source[/^function programInk.*?^}\n/m].sub("function programInk", "export function programInk")
  end

  def child_ids(node)
    node.fetch("children").map { |child| child["id"] }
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
  # with three hand edits: the padding drops the sidebar-width term, the Files and Changes panel code goes, and
  # the bar loses the line beneath it.
  def cloned_main(shipped)
    SHIPPED_PANEL_CODE.reduce(shipped.gsub("mods/tabs/", "mods/tabs-right/").sub(SHIPPED_PADDING_TERM, "")) do |source, code|
      source.sub(code, "")
    end.sub(SHIPPED_TAB_BAR_LINE, "")
  end

  # mod.clone adds cloned_from to mod.json and changes nothing else in it.
  def assert_clone_names_its_source(mod, shipped_folder, name)
    shipped = JSON.parse(File.read(File.join(shipped_folder, "mod.json")))
    clone = JSON.parse(mod_source(mod, "mod.json"))

    assert_equal(name, clone.dig("cloned_from", "name"))
    assert_equal(shipped, clone.except("cloned_from"))
  end

  # Every file of the shipped mod that the clone keeps unchanged: not main.js, not mod.json (the clone
  # names its source there), and nothing herdr-app generates.
  def assert_assets_equal_shipped(mod, shipped_folder)
    names = Dir.children(shipped_folder).reject do |name|
      %w[main.js mod.json jsconfig.json].include?(name) || name.end_with?(".d.ts")
    end
    names.each do |name|
      assert_equal(File.binread(File.join(shipped_folder, name)), File.binread(File.join(mod_folder(mod), name)), name)
    end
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
