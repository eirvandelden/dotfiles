#!/usr/bin/env ruby
require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "digest"
require_relative "isolated_git"
require_relative "../agents/.agents/skills/plan/scripts/reference_plan"

# ReferencePlan.problems proves a repository plan rests on an accepted reference plan whose digest
# still matches and whose body the repository plan repeats.
class ReferencePlanTest < Minitest::Test
  BODY = "## Problem\n\nMain is red.\n\n## Proof\n\n- It is green.\n\n".freeze
  CRITIQUE = "## Critique\n\n### Round 1 (claude)\n\nNo findings.\n".freeze
  FACTS = "## Repository facts\n\nRuby 4; rake test.\n\n".freeze

  def setup
    @home = Dir.mktmpdir
    @folder = File.join(@home, ".agents/campaigns/fix")
    FileUtils.mkdir_p(@folder)
    @reference_path = File.join(@folder, "reference-plan.md")
  end

  def teardown
    FileUtils.remove_entry(@home)
  end

  def test_accepts_a_linked_plan_ending_in_the_copied_critique
    write_reference
    assert_empty(problems(linked_plan))
  end

  def test_refuses_a_changed_reference
    write_reference
    plan = linked_plan
    File.write(@reference_path, File.read(@reference_path) + "\nAn edit.\n")

    assert_match(/changed after the link/, problems(plan).first)
  end

  def test_refuses_an_absolute_path
    write_reference
    plan = linked_plan.sub("~/.agents", @home + "/.agents")

    assert_match(/no Reference link/, problems(plan).first)
  end

  def test_refuses_an_unaccepted_reference
    write_reference(status: "draft")

    assert_includes(problems(linked_plan), "the reference plan is not accepted")
  end

  def test_refuses_an_open_reference_critique
    write_reference(critique: "## Critique\n\n### Round 1 (claude)\n\n- Gap →\n")

    assert(problems(linked_plan).any? { |problem| problem.start_with?("reference plan: open critique") })
  end

  def test_refuses_a_chained_reference
    write_reference(extra: "Reference: ~/.agents/campaigns/x/reference-plan.md @ 0123456789ab. Deviations: none. ")

    assert_includes(problems(linked_plan), "the reference plan has a Reference of its own")
  end

  def test_refuses_a_changed_body
    write_reference
    plan = linked_plan.sub("Main is red.", "Main is yellow.")

    assert_match(/body differs/, problems(plan).first)
  end

  def test_refuses_a_second_extra_section
    write_reference
    plan = linked_plan.sub(CRITIQUE, FACTS + CRITIQUE)

    assert_match(/exactly one/, problems(plan).first)
  end

  def test_refuses_facts_that_are_not_before_the_critique
    write_reference
    plan = linked_plan.sub(FACTS, "").sub("## Proof", "#{FACTS}## Proof")

    assert_match(/just before the copied/, problems(plan).first)
  end

  def test_refuses_dot_dot_path
    write_reference
    plan = linked_plan.sub("campaigns/fix", "campaigns/../campaigns/fix")

    assert_match(/no Reference link|Reference path/, problems(plan).first)
  end

  def test_refuses_symlinked_reference
    write_reference
    elsewhere = File.join(@home, "elsewhere.md")
    FileUtils.mv(@reference_path, elsewhere)
    File.symlink(elsewhere, @reference_path)

    assert_match(/outside the campaigns folder/, problems(linked_plan(source: elsewhere)).first)
  end

  def test_refuses_an_unaccepted_plan
    write_reference

    assert_includes(problems(linked_plan.sub("Status: accepted", "Status: draft")), "the plan is not accepted")
  end

  private

  def problems(text) = ReferencePlan.problems(text, home: @home)

  def write_reference(status: "accepted", critique: CRITIQUE, extra: "")
    File.write(@reference_path, "# Plan: fix\n\nAuthor: E. Status: #{status}. #{extra}Type: chore. Delivery: autonomous.\n\n#{BODY}#{critique}")
  end

  def linked_plan(source: @reference_path)
    digest = Digest::SHA256.hexdigest(File.read(source))[0, 12]
    header = "Author: E. Status: accepted. Type: chore. Delivery: autonomous. " \
             "Reference: ~/.agents/campaigns/fix/reference-plan.md @ #{digest}. Deviations: none."
    "# Plan: fix\n\n#{header}\n\n#{BODY}#{FACTS}#{CRITIQUE}"
  end
end
