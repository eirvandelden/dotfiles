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
end
