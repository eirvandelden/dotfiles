#!/usr/bin/env ruby
require "minitest/autorun"
require_relative "isolated_git"

# The change workflow is plan -> implement. These tests read the skill, agent and
# playbook text, since that text is the behaviour: an agent does what the skill says.
class ArtifactChainSkillsTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  SKILLS = File.join(ROOT, "agents/.agents/skills")

  LIVE_PATHS = %w[claude agents codex herdr git bin agents.md agents/.agents/PLAYBOOK.md SKILLS-INDEX.md].freeze
  STAGE_SHAPED_SPEC = [
    /`spec`/,
    /(?<!ai-native-workflow\/)\bspec\.md/,
    /hand-off-plan(\.sh)? spec/,
    /\$spec\b/,
    /\bspec skill/i,
    /intent\/spec/,
    /spec\/plan/,
    /intent, spec/
  ].freeze

  def test_the_interview_asks_what_is_in_and_out_of_scope
    interview = section(skill("plan"), "#### 2. Interview", "#### 3. Red flags")

    assert_match(/in scope/i, interview)
    assert_match(/out of scope/i, interview)
  end

  def test_the_interview_stops_when_every_section_can_be_filled_without_guessing
    assert_match(/every (template )?section[^.]*without guessing/i, skill("plan"))
  end

  def test_the_interview_has_no_fixed_question_count
    refute_match(/three to five questions/i, skill("plan"))
    assert_match(/no fixed (question )?count/i, skill("plan"))
  end

  def test_plan_skill_writes_the_intent_sections_into_plan_md
    template = section(skill("plan"), "#### 5. Write", "#### 6. Interrogate")

    [ "## Problem", "## Proposed outcome", "## In scope", "## Out of scope", "## Acceptance criteria",
      "## Flagged concerns", "## Decisions", "## Design", "## Proof" ].each do |heading|
      assert_includes(template, heading)
    end
    assert_operator(template.index("## Problem"), :<, template.index("## Design"))
    assert_match(/Author: <name>\. Status: draft\. Type: .*Delivery:/, template)
    refute_path_exists(File.join(SKILLS, "intent"))
  end

  def test_plan_refuses_acceptance_without_acceptance_criteria
    accept = section(skill("plan"), "#### 7. Accept", "## Auto mode")

    assert_match(/refuse/i, accept)
    assert_match(/acceptance criteria/i, accept)
    assert_match(/name[s]? what is missing/i, accept)
  end

  def test_plan_refuses_acceptance_with_open_questions_or_an_undecided_concern
    accept = section(skill("plan"), "#### 7. Accept", "## Auto mode")

    assert_match(/## Open questions/, accept)
    assert_match(/flagged concern/i, accept)
  end

  def test_plan_skill_treats_exit_plan_mode_approval_as_accepted_for_claude_only
    accept = section(skill("plan"), "#### 7. Accept", "## Auto mode")

    assert_match(/Claude, interactive: approving `ExitPlanMode` counts as "accepted"/, accept)
    assert_match(/Codex, or a pane where `ExitPlanMode` has no approver: the user's literal word/, accept)
    assert_match(/Autonomous delivery: Etienne types the literal word[^.]*never `ExitPlanMode`/, accept)
  end

  def test_accepting_chains_to_implement
    accept = section(skill("plan"), "#### 7. Accept", "## Auto mode")

    assert_includes(accept, "~/.agents/bin/hand-off-plan implement '<slug>'")
    refute_match(/hand-off-plan(\.sh)? spec/, accept)
  end

  def test_there_is_no_spec_skill_for_claude_or_codex
    [ "claude/.claude/skills/spec", "agents/.agents/skills/spec" ].each do |relative|
      path = File.join(ROOT, relative)

      refute(File.exist?(path) || File.symlink?(path), "#{relative} must not exist")
    end
  end

  def test_plan_creates_its_worktree_without_opening_a_pane
    step_one = section(skill("plan"), "#### 1. Find the folder", "#### 2. Interview")

    assert_match(/worktree-first/, step_one)
    assert_match(/no-pane/i, step_one)
    assert_includes(skill("worktree-first"), "--no-pane")
  end

  def test_plan_skill_defaults_to_the_pane_hand_off_in_herdr_app
    backend = section(skill("plan"), "### Choosing a backend", "### Pane hand-off")
    pane = section(skill("plan"), "### Pane hand-off", "### `here` backend")

    assert_match(/no argument[^\n]*HC_TERMINAL_ID[^\n]*HERDR_ENV[^\n]*main checkout[^\n]*pane hand-off/i, backend)
    assert_match(/git-common-dir/, backend)
    assert_match(/--path-format=absolute[^\n]*--git-dir[^\n]*--path-format=absolute[^\n]*--git-common-dir/, backend)
    assert_match(/one line[^\n]*(which|why)/i, backend)
    assert_match(/herdr-app only/i, pane)
    assert_match(/not in plan mode/i, pane)
    assert_match(/mkdir -p[^\n]*herdr-app[^\n]*mktemp[^\n]*<slug>-brainstorm-XXXXXX/, pane)
    assert_match(/Decisions[^\n]*Rejected[^\n]*Constraints[^\n]*Open questions/, pane)
    assert_match(/hand-off-plan plan <slug> --brainstorm <file>/, pane)
  end

  def test_a_plain_worktree_first_invocation_still_opens_a_pane
    assert_match(/Inside herdr, a pane rooted in the new worktree opens below/, skill("worktree-first"))
    assert_match(/\bRex\b/, skill("worktree-first"))
    assert_match(/plain invocation[^.]*pane/i, skill("worktree-first"))
  end

  def test_plan_runs_the_brainstorming_interview
    assert_match(/The interview is the `brainstorming` skill/, skill("plan"))
    assert_path_exists(File.join(SKILLS, "brainstorming/SKILL.md"))
    refute_match(/\bspec\b/i, skill("plan"))
  end

  def test_the_plan_template_holds_design_decisions_and_integration_points
    plan = skill("plan")

    assert_includes(plan, "## Design decisions")
    assert_includes(plan, "## Integration points")
    assert_includes(plan, "Domain skills applied:")
  end

  def test_plan_applies_domain_skills
    assert_match(/apply (the )?domain skills/i, skill("plan"))
  end

  def test_the_reviewer_and_test_writer_read_acceptance_criteria_from_plan
    [ "claude/.claude/agents/reviewer.md", "claude/.claude/agents/test-writer.md" ].each do |relative|
      text = File.read(File.join(ROOT, relative))

      assert_match(/plan\.md/, text, relative)
      refute_match(/intent\.md/, text, relative)
      refute_match(/\bspec\.md/, text, relative)
    end
  end

  def test_nothing_live_names_the_spec_stage
    offences = live_files.flat_map { |path| offences_in(path) }

    assert_empty(offences, "live files still name the spec stage:\n#{offences.join("\n")}")
  end

  private

  def skill(name)
    File.read(File.join(SKILLS, name, "SKILL.md"))
  end

  def section(text, from, to)
    start = text.index(from) || flunk("no #{from.inspect} in text")
    finish = text.index(to, start + from.size) || text.size
    text[start...finish]
  end

  def live_files
    LIVE_PATHS.flat_map do |relative|
      path = File.join(ROOT, relative)
      File.file?(path) ? [ path ] : Dir.glob(File.join(path, "**/{*,.*}")).select { |file| File.file?(file) }
    end.reject { |file| binary?(file) || file == __FILE__ }
  end

  def binary?(path)
    File.read(path, 1024).to_s.include?("\0")
  end

  def offences_in(path)
    File.foreach(path, chomp: true).each_with_index.filter_map do |line, index|
      next unless STAGE_SHAPED_SPEC.any? { |pattern| line.valid_encoding? && line.match?(pattern) }

      "#{path.delete_prefix("#{ROOT}/")}:#{index + 1}: #{line.strip}"
    end
  end
end
