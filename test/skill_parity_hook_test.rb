#!/usr/bin/env ruby
require "minitest/autorun"
require "open3"
require_relative "isolated_git"
require_relative "lefthook_binary"

# The skill-parity pre-push job must run when a push touches only a Claude skill
# link, because each claude/.claude/skills/<name> is a top-level link, not a folder.
class SkillParityHookTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  NATIVE_LEFTHOOK = LefthookBinary.locate
  # Lefthook prints one of these only for a job that ran, never for a skipped or missing one:
  # 2.2 summary "skill-parity (0.05 seconds)"; 2.3 job row "✓ skill-parity · 204ms", "✗ skill-parity · 1.20s"
  # or a bare "✓ skill-parity".
  JOB_RAN = /skill-parity \(\d+(\.\d+)? seconds\)|[✓✗] +skill-parity(?= |$)/

  def setup
    skip(LefthookBinary::MISSING_MESSAGE) unless NATIVE_LEFTHOOK
  end

  def test_a_pushed_claude_skill_link_runs_the_parity_job
    output = run_parity_job("claude/.claude/skills/sync")

    assert_match(JOB_RAN, output)
  end

  def test_a_pushed_agents_skill_file_runs_the_parity_job
    output = run_parity_job("agents/.agents/skills/sync/SKILL.md")

    assert_match(JOB_RAN, output)
  end

  private

  def run_parity_job(file)
    stdout, stderr, _status = Open3.capture3(
      { "LEFTHOOK_EXCLUDE" => nil },
      NATIVE_LEFTHOOK.to_s, "run", "pre-push", "--file", file, "--command", "skill-parity",
      chdir: REPO_ROOT
    )
    stdout + stderr
  end
end

# Fixture lines copied from lefthook output, so the matcher is proven on every machine,
# whichever lefthook version is installed.
class SkillParityJobRanTest < Minitest::Test
  def test_a_lefthook_2_3_passed_row_counts_as_a_run
    assert_match(SkillParityHookTest::JOB_RAN, "✓ skill-parity         · 204ms        ")
  end

  def test_a_lefthook_2_3_passed_row_without_a_duration_counts_as_a_run
    assert_match(SkillParityHookTest::JOB_RAN, "✓ skill-parity")
  end

  def test_a_lefthook_2_3_failed_row_counts_as_a_run
    assert_match(SkillParityHookTest::JOB_RAN, "✗ skill-parity · 1.20s · parity broke")
  end

  def test_a_lefthook_2_2_summary_line_counts_as_a_run
    assert_match(SkillParityHookTest::JOB_RAN, "✔️ skill-parity (4.51 seconds)")
  end

  def test_a_lefthook_2_3_skipped_row_does_not_count
    refute_match(SkillParityHookTest::JOB_RAN, "○ skill-parity · no files for inspection")
  end

  def test_a_lefthook_2_2_skip_line_does_not_count
    refute_match(SkillParityHookTest::JOB_RAN, "│  skill-parity (skip) no files for inspection")
  end
end
