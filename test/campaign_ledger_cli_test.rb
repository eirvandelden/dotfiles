#!/usr/bin/env ruby
require "minitest/autorun"
require "json"
require "open3"
require "tmpdir"
require "fileutils"
require_relative "isolated_git"

# campaign-ledger prints JSON and reports a refusal on stderr with exit 1.
class CampaignLedgerCliTest < Minitest::Test
  CLI = File.expand_path("../agents/.agents/skills/campaign/scripts/campaign-ledger", __dir__)

  def setup
    @home = Dir.mktmpdir("home")
    @repo = File.join(@home, "app")
    FileUtils.mkdir_p(@repo)
    Open3.capture2e("git", "init", "-q", @repo)
    Open3.capture2e("git", "-C", @repo, "remote", "add", "origin", "git@github.com:eirvandelden/app.git")
  end

  def teardown
    FileUtils.rm_rf(@home)
  end

  def test_create_then_move_round_trips_json
    stdout, stderr, status = cli("create", "c", "--mode", "own_plans", @repo)
    assert(status.success?, stderr)
    assert_equal("queued", JSON.parse(stdout).first["status"])

    stdout, stderr, status = cli("move", "c", "app", "planning", "--terminal", "t9")
    assert(status.success?, stderr)
    assert_equal([ "planning", "t9" ], JSON.parse(stdout).values_at("status", "terminal"))
  end

  def test_move_to_ready_records_the_pr_number
    cli("create", "c", "--mode", "own_plans", @repo)
    cli("move", "c", "app", "planning")
    cli("move", "c", "app", "delivering")

    stdout, stderr, status = cli("move", "c", "app", "ready", "--head", "a" * 40, "--pr", "12")

    assert(status.success?, stderr)
    assert_equal([ "ready", 12 ], JSON.parse(stdout).values_at("status", "pr"))
  end

  def test_a_refusal_exits_one_with_the_reason
    cli("create", "c", "--mode", "own_plans", @repo)

    _, stderr, status = cli("move", "c", "app", "merged")

    assert_equal(1, status.exitstatus)
    assert_match(/cannot move to merged/, stderr)
  end

  private

  def cli(*args) = Open3.capture3({ "HOME" => @home }, CLI, *args)
end
