#!/usr/bin/env ruby
require "minitest/autorun"
require "digest"
require_relative "isolated_git"
require_relative "delivery_harness"

# The campaign gates end to end, on git fixtures with a temporary HOME that holds a campaign
# folder: one "accepted" on a reference plan covers an inherited repository plan; a deviating plan
# is refused; a campaign branch never merges without a ticked selection.
class CampaignAcceptanceTest < Minitest::Test
  include DeliveryHarness

  SLUG = "fix-ci".freeze
  COMMIT_PLAN = File.join(DeliveryHarness::REPO_ROOT, "agents/.agents/skills/plan/scripts/commit-plan")
  BODY = "## Problem\n\nMain is red.\n\n## Proof\n\n- It is green.\n\n".freeze
  CRITIQUE = "## Critique\n\n### Round 1 (claude)\n\nNo findings.\n".freeze
  FACTS = "## Repository facts\n\nRuby 4.\n\n".freeze

  def setup
    setup_harness
    build_repo
    @reference = File.join(@home, ".agents/campaigns/#{SLUG}/reference-plan.md")
    FileUtils.mkdir_p(File.dirname(@reference))
    File.write(@reference, "# Plan: #{SLUG}\n\nAuthor: E. Status: accepted. Type: chore. Delivery: autonomous. Codex: no.\n\n#{BODY}#{CRITIQUE}")
  end

  def teardown
    teardown_harness
  end

  def test_inherited_plan_commits_without_its_own_acceptance
    write_plan(body: BODY + FACTS)

    _, stderr, status = run_script(COMMIT_PLAN)

    assert(status.success?, stderr)
    assert_equal("docs: plan for #{@branch}", git("log", "-1", "--format=%s").strip)
  end

  def test_deviating_plan_needs_its_own_acceptance
    write_plan(body: BODY.sub("Main is red.", "A new workflow design.") + FACTS)
    before = git("rev-list", "--count", "HEAD").to_i

    _, stderr, status = run_script(COMMIT_PLAN)

    assert_equal(1, status.exitstatus)
    assert_match(/reference plan that does not hold.*body differs/, stderr)
    assert_equal(before, git("rev-list", "--count", "HEAD").to_i)
  end

  def test_a_plan_that_declares_a_deviation_takes_the_normal_path
    write_plan(body: BODY + FACTS, deviations: "other workflow design")

    _, stderr, status = run_script(COMMIT_PLAN)

    assert(status.success?, stderr)
  end

  private

  def write_plan(body:, deviations: "none")
    digest = Digest::SHA256.hexdigest(File.read(@reference))[0, 12]
    header = "Author: E. Status: accepted. Type: chore. Delivery: autonomous. Codex: no. " \
             "Reference: ~/.agents/campaigns/#{SLUG}/reference-plan.md @ #{digest}. Deviations: #{deviations}."
    path = File.join(@repo, "docs/changes/#{@branch}/plan.md")
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "# Plan: #{SLUG}\n\n#{header}\n\n#{body}#{CRITIQUE}")
  end
end
