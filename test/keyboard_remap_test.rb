#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# `keyboard-remap` maps Caps Lock to F13 with hidutil on the built-in keyboard and the Jomaa only.
# A stub hidutil on PATH logs each argument on its own line, and ends each call with "--end--".
class KeyboardRemapTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  SCRIPT = File.join(REPO_ROOT, "keyboard-remap/.local/bin/keyboard-remap")
  PLIST = File.join(REPO_ROOT, "keyboard-remap/Library/LaunchAgents/family.vandelden.keyboard-remap.plist")
  CAPS_LOCK_TO_F13 = "0x700000039,\"HIDKeyboardModifierMappingDst\":0x700000068"

  def setup
    @tmpdir = Dir.mktmpdir
    @log_file = File.join(@tmpdir, "hidutil.log")
    stub_hidutil
  end

  def teardown
    FileUtils.rm_rf(@tmpdir)
  end

  def test_maps_caps_lock_to_f13_on_the_built_in_keyboard_and_the_jomaa
    assert_predicate(run_script, :success?)

    matches = calls.map { |argv| argv[argv.index("--matching") + 1] }

    assert_equal(2, matches.size)
    assert_match(/"Built-In":true/, matches[0])
    assert_match(/"VendorID":0x04E8,"ProductID":0x7021/, matches[1])
    assert(calls.all? { |argv| argv.last.include?(CAPS_LOCK_TO_F13) })
  end

  def test_never_sets_a_global_mapping_that_would_reach_the_model_100
    run_script

    assert(calls.all? { |argv| argv.include?("--matching") })
    refute(calls.any? { |argv| argv.join(" ").include?("0x3496") })
  end

  def test_the_launch_agent_runs_the_script_at_load_and_every_15_seconds
    agent = File.read(PLIST)

    assert_match(%r{<key>RunAtLoad</key>\s*<true/>}, agent)
    assert_match(%r{<key>StartInterval</key>\s*<integer>15</integer>}, agent)
    assert_includes(agent, "$HOME/.local/bin/keyboard-remap")
  end

  private

  def stub_hidutil
    stub = File.join(@tmpdir, "hidutil")
    File.write(stub, <<~SH)
      #!/bin/sh
      printf '%s\n' "$@" --end-- >> "#{@log_file}"
    SH
    File.chmod(0o755, stub)
  end

  def run_script
    _output, status = Open3.capture2e({ "PATH" => "#{@tmpdir}:/usr/bin:/bin" }, SCRIPT)
    status
  end

  def calls
    File.readlines(@log_file, chomp: true).slice_after("--end--").map { |call| call[0...-1] }
  end
end
