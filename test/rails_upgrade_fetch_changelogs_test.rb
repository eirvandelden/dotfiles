#!/usr/bin/env ruby
require "minitest/autorun"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# The changelog script's version check, run with a curl stub so no test reaches the network.
class RailsUpgradeFetchChangelogsTest < Minitest::Test
  SCRIPT = File.expand_path("../agents/.agents/skills/rails-upgrade/scripts/fetch-changelogs.sh", __dir__)
  INVALID_MESSAGE = "does not look like a valid version number".freeze

  def test_refuses_a_version_that_is_not_two_to_four_numeric_segments
    %w[8 8.1.x 8.1.3.1.1].each do |version|
      _, stderr, status = run_script(version)

      assert_equal(1, status.exitstatus, version)
      assert_includes(stderr, INVALID_MESSAGE, version)
    end
  end

  def test_accepts_two_to_four_numeric_segments
    %w[8.1 8.1.0 8.1.3.1].each do |version|
      stdout, stderr, = run_script(version)

      refute_includes(stderr, INVALID_MESSAGE, version)
      assert_includes(stdout, "Checking that 'v#{version}' exists on GitHub...", version)
    end
  end

  private

  def run_script(version)
    Dir.mktmpdir do |stub_dir|
      Dir.mktmpdir do |output_dir|
        stub = File.join(stub_dir, "curl")
        File.write(stub, "#!/bin/sh\nexit 22\n")
        File.chmod(0o755, stub)
        env = { "PATH" => "#{stub_dir}:#{ENV.fetch('PATH')}" }
        Open3.capture3(env, "bash", SCRIPT, version, output_dir)
      end
    end
  end
end
