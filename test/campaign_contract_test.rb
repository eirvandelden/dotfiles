#!/usr/bin/env ruby
require "minitest/autorun"
require "yaml"
require_relative "isolated_git"

# The campaign wording that the playbook, the mirrored core values, the skills and the index must
# agree on: one "accepted" per reference plan, and merges only on Etienne's ticked selection.
class CampaignContractTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  SKILL_DIR = File.join(ROOT, "agents/.agents/skills/campaign")
  PLAYBOOK = File.read(File.join(ROOT, "agents/.agents/PLAYBOOK.md"))
  CORE_VALUES = File.read(File.join(ROOT, "claude/.claude/core-values.yml"))

  def test_the_skill_runs_only_on_explicit_invocation
    policy = YAML.safe_load_file(File.join(SKILL_DIR, "agents/openai.yaml")).fetch("policy")

    assert_equal(false, policy.fetch("allow_implicit_invocation"))
    assert_match(/^disable-model-invocation: true$/, File.read(File.join(SKILL_DIR, "SKILL.md")))
  end

  def test_the_skill_is_linked_for_claude_and_listed_in_the_index
    assert_path_exists(File.join(ROOT, "claude/.claude/skills/campaign/SKILL.md"))
    assert_includes(File.read(File.join(ROOT, "SKILLS-INDEX.md")), "agents/.agents/skills/campaign/SKILL.md")
  end

  def test_the_playbook_and_the_core_values_keep_never_merge_and_add_the_ticked_selection
    assert_match(/never merges.*\/finish. is the merge approval, or in a campaign his ticked selection/, PLAYBOOK)
    line = CORE_VALUES.lines.find { |entry| entry.match?(/never merge/i) }

    assert_includes(line, "/finish")
    assert_includes(line, "ticked selection in a campaign")
  end

  def test_one_acceptance_covers_inherited_plans_in_both_files
    assert_includes(PLAYBOOK, "`Deviations: none`")
    assert_includes(CORE_VALUES, "Deviations: none")
    assert_includes(PLAYBOOK, "only a ticked head merges, through `ship --approved-head`")
  end

  def test_the_campaign_skill_names_the_gates
    text = File.read(File.join(SKILL_DIR, "SKILL.md"))

    [ "Start nothing until Etienne confirms the list", "campaign-ledger accept", "ship --approved-head <sha40>",
     "Merge <owner>/<repo>#<n>@<sha12>", "never merges" ].each { |phrase| assert_includes(text, phrase) }
  end

  def test_own_plans_workers_pass_the_campaign_option
    assert_includes(File.read(File.join(SKILL_DIR, "SKILL.md")), "hand-off-plan plan <slug> --auto --codex no --campaign")
  end

  def test_the_docs_put_campaign_workers_on_sonnet
    delivery = File.read(File.join(ROOT, "agents/.agents/skills/plan/references/autonomous-delivery.md"))
    worker = delivery[/^## Campaign worker.*?(?=^## )/m]

    assert_match(/campaign plan and deliver workers run on Sonnet/i, PLAYBOOK[/^24\. .*?(?=^25\. )/m])
    assert_includes(PLAYBOOK[/^24\. .*?(?=^25\. )/m], "campaign review stays on Opus")
    assert_includes(worker, "runs on Sonnet")
    assert_includes(worker, "review stays on Opus")
    assert_match(/campaign plan and deliver workers run on Sonnet/i, File.read(File.join(SKILL_DIR, "SKILL.md")))
  end

  def test_the_campaign_review_stays_on_opus
    agent = File.read(File.join(ROOT, "claude/.claude/agents/reviewer.md"))
    review = File.read(File.join(ROOT, "agents/.agents/skills/review/SKILL.md"))
    delivery = File.read(File.join(ROOT, "agents/.agents/skills/plan/references/autonomous-delivery.md"))
    here = review[/^## `here` backend.*?(?=^## )/m]
    worker = delivery[/^## Campaign worker.*?(?=^## )/m]

    assert_equal("opus", YAML.safe_load(agent[/\A---\n(.*?)\n---/m, 1]).fetch("model"))
    assert_includes(File.read(File.join(ROOT, "herdr-app/.config/herdr-app/scripts/start-review.sh")), "claude --model opus")
    assert_includes(review, "claude -p --model opus --permission-mode plan")
    [ "subagent_type: reviewer", "no `model` parameter", "never a `fork`" ].each { |phrase| assert_includes(here, phrase) }
    assert_includes(worker, "start-review")
    assert_match(/never the `here` backend/, worker)
  end
end
