#!/usr/bin/env ruby
require "minitest/autorun"
require "json"
require_relative "isolated_git"

# The herdr-app themes: the Solunized blue pair this package owns. The portrait layout and its mods live in
# eirvandelden/herdr-portrait-layout; the landscape layout is jankeesvw/herdr-space-folders' main-folders.
class HerdrAppLookTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  PACKAGE = File.join(REPO_ROOT, "herdr-app/.config/herdr-app")
  GHOSTTY_THEMES = File.join(REPO_ROOT, "ghostty/.config/ghostty/themes")
  SOLUNIZED_DIR = ENV.fetch("SOLUNIZED_DIR", File.expand_path("~/Developer/solunized"))
  PERSONAL_PAIR = { "light" => "solunized-light-blue", "dark" => "solunized-dark-blue" }.freeze
  OWNED_THEMES = PERSONAL_PAIR.values.freeze

  def test_settings_leave_the_accent_to_the_theme
    settings = JSON.parse(File.read(File.join(PACKAGE, "settings.json")))

    refute(settings.key?("colors"), "settings.json colors override every theme's accent: #{settings['colors']}")
  end

  def test_settings_theme_names_existing_theme_files
    settings = JSON.parse(File.read(File.join(PACKAGE, "settings.json")))

    Hash(settings["theme"]).each_value { |name| assert_path_exists(theme_path(name)) }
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

  private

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
end
