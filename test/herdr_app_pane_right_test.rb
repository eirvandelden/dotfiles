#!/usr/bin/env ruby
require "minitest/autorun"
require "json"
require "open3"
require_relative "herdr_app_mod_copy"
require_relative "isolated_git"

# Tests for the herdr-app pane-right mod's exported programInk: the header text colors that stay readable on
# a full-screen program's own background. It runs through `node` on a mod copy with host module stubs.
class HerdrAppPaneRightTest < Minitest::Test
  include HerdrAppModCopy

  THEME = { "foreground" => "#586e75", "border" => "#93a1a1", "accent" => "#268bd2" }.freeze

  #: () -> void
  def test_program_ink_writes_white_on_a_dark_program_background
    assert_equal("#ffffff", program_ink("#002b36").fetch("foreground"))
  end

  #: () -> void
  def test_program_ink_writes_black_on_a_light_program_background
    assert_equal("#000000", program_ink("#fdf6e3").fetch("foreground"))
  end

  #: () -> void
  def test_program_ink_keeps_the_theme_colors_it_does_not_replace
    assert_equal("#93a1a1", program_ink("#002b36").fetch("border"))
  end

  private

  def program_ink(background)
    with_mod_copy("pane-right") do |url|
      script = "const { programInk } = await import(process.argv[1]); " \
               "console.log(JSON.stringify(programInk(JSON.parse(process.argv[2]), process.argv[3])));"
      output, status = Open3.capture2e("node", "--input-type=module", "-e", script, url, JSON.generate(THEME), background)

      assert_predicate(status, :success?, output)
      JSON.parse(output)
    end
  end
end
