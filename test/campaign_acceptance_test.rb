#!/usr/bin/env ruby
require "minitest/autorun"
require "digest"
require "json"
require "open3"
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

  def test_ship_with_a_ticked_token_passes_the_guard
    campaign_ledger
    head = "a" * 40
    label = "Merge eirvandelden/dots#7@#{head[0, 12]}"

    assert_equal(0, guard("~/.claude/skills/finish/scripts/ship --approved-head #{head}", transcript(label)).last.exitstatus)
    assert_equal(2, guard("~/.claude/skills/finish/scripts/ship --approved-head #{head}", transcript("Merge eirvandelden/dots#8@#{head[0, 12]}")).last.exitstatus)
    assert_equal(2, guard("ship", transcript(label)).last.exitstatus)
  end

  private

  def campaign_ledger
    folder = File.join(@home, ".agents/campaigns/#{@branch}")
    FileUtils.mkdir_p(folder)
    File.write(File.join(folder, "ledger.json"), JSON.generate("entries" => [ { "name" => "eirvandelden/dots", "status" => "ready" } ]))
    FileUtils.mkdir_p(File.join(@home, "bin"))
    File.write(File.join(@home, "bin/gh"), "#!/bin/sh\necho '[{\"number\":7}]'\n")
    FileUtils.chmod(0o755, File.join(@home, "bin/gh"))
  end

  def transcript(ticked)
    asked = { "question" => "Which PRs merge?", "multiSelect" => true, "options" => [ { "label" => ticked } ] }
    use = { "message" => { "content" => [ { "type" => "tool_use", "id" => "t1", "name" => "AskUserQuestion", "input" => { "questions" => [ asked ] } } ] } }
    result = { "message" => { "content" => [ { "type" => "tool_result", "tool_use_id" => "t1" } ] }, "toolUseResult" => { "answers" => { "Which PRs merge?" => ticked } } }
    path = File.join(@home, "transcript.jsonl")
    File.write(path, [ use, result ].map { |line| JSON.generate(line) }.join("\n"))
    path
  end

  def guard(command, transcript_path)
    payload = JSON.generate(tool_name: "Bash", tool_input: { command: command }, cwd: @repo, transcript_path: transcript_path)
    env = script_environment.merge("PATH" => "#{@home}/bin:#{ENV.fetch('PATH')}")
    Open3.capture3(env, File.join(DeliveryHarness::REPO_ROOT, "claude/.claude/hooks/consent-guard.rb"), stdin_data: payload)
  end

  def write_plan(body:, deviations: "none")
    digest = Digest::SHA256.hexdigest(File.read(@reference))[0, 12]
    header = "Author: E. Status: accepted. Type: chore. Delivery: autonomous. Codex: no. " \
             "Reference: ~/.agents/campaigns/#{SLUG}/reference-plan.md @ #{digest}. Deviations: #{deviations}."
    path = File.join(@repo, "docs/changes/#{@branch}/plan.md")
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "# Plan: #{SLUG}\n\n#{header}\n\n#{body}#{CRITIQUE}")
  end
end
