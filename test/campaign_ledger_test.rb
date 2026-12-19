#!/usr/bin/env ruby
require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "open3"
require_relative "isolated_git"
require_relative "../agents/.agents/skills/campaign/scripts/ledger"

# Campaign::Ledger keeps a campaign's entries, questions and offered plans consistent.
class CampaignLedgerTest < Minitest::Test
  SLUG = "fix-ci".freeze
  HEAD = ("a" * 40).freeze
  CRITIQUE = "## Critique\n\n### Round 1 (claude)\n\nNo findings.\n".freeze

  def setup
    @root = Dir.mktmpdir("campaigns")
    @code = Dir.mktmpdir("repos")
  end

  def teardown
    FileUtils.rm_rf([ @root, @code ])
  end

  def test_refuses_a_work_repository
    work = repo("their-app", owner: "employer")

    error = assert_raises(Campaign::Refusal) { create([ work ]) }
    assert_match(/not a personal repository/, error.message)
  end

  def test_refuses_an_existing_slug
    create([ repo("a") ])

    assert_raises(Campaign::Refusal) { create([ repo("b") ]) }
  end

  def test_refuses_a_holder_beyond_the_limit
    ledger = create(%w[a b c].map { |name| repo(name) }, limit: 2)
    ledger.move("a", to: :planning)
    ledger.move("b", to: :planning)

    error = assert_raises(Campaign::Refusal) { ledger.move("c", to: :planning) }
    assert_match(/limit of 2/, error.message)
  end

  def test_adopted_entries_may_exceed_the_limit
    paths = %w[a b c].map { |name| repo(name) }
    ledger = create(paths, limit: 1, adopted: paths.first(2).zip(%w[t1 t2]).to_h)

    assert_equal(%i[adopted adopted queued], ledger.entries.map(&:status))
    assert_raises(Campaign::Refusal) { ledger.move("c", to: :planning) }
  end

  def test_a_freed_slot_lets_a_queued_entry_start
    ledger = create(%w[a b].map { |name| repo(name) }, limit: 1)
    ledger.move("a", to: :planning)
    ledger.move("a", to: :delivering)
    ledger.move("a", to: :ready, head: HEAD)

    assert_equal(:planning, ledger.move("b", to: :planning).status)
  end

  def test_refuses_a_transition_outside_the_table
    ledger = create([ repo("a") ])

    assert_raises(Campaign::Refusal) { ledger.move("a", to: :merged) }
    assert_raises(Campaign::Refusal) { ledger.move("a", to: :ready, head: HEAD) }
  end

  def test_ready_needs_a_full_head
    ledger = delivering("a")

    assert_raises(Campaign::Refusal) { ledger.move("a", to: :ready, head: "abc123") }
    assert_raises(Campaign::Refusal) { ledger.move("a", to: :ready) }
    assert_equal(HEAD, ledger.move("a", to: :ready, head: HEAD).head)
  end

  def test_ready_records_the_pr_number
    ledger = delivering("a")

    assert_equal([ HEAD, 7 ], ledger.move("a", to: :ready, head: HEAD, pr: 7).then { |entry| [ entry.head, entry.pr ] })
    assert_equal(7, ledger.entries.first.pr)
  end

  def test_drop_needs_a_reason
    ledger = create([ repo("a") ])

    assert_raises(Campaign::Refusal) { ledger.move("a", to: :dropped) }
    assert_equal("not wanted", ledger.move("a", to: :dropped, reason: "not wanted").reason)
  end

  def test_fixing_ci_returns_to_paused_status
    ledger = delivering("a")
    ledger.move("a", to: :fixing_ci)

    assert_raises(Campaign::Refusal) { ledger.move("a", to: :planning) }
    assert_equal(:delivering, ledger.move("a", to: :delivering).status)
  end

  def test_fixing_ci_can_end_blocked_with_a_reason
    ledger = delivering("a")
    ledger.move("a", to: :fixing_ci)

    assert_raises(Campaign::Refusal) { ledger.move("a", to: :blocked_ci) }
    assert_equal(:blocked_ci, ledger.move("a", to: :blocked_ci, reason: "fix cannot land").status)
  end

  def test_fixes_ci_campaign_refuses_fixing_ci
    ledger = create([ repo("a") ], fixes_ci: true)
    ledger.move("a", to: :planning)

    assert_raises(Campaign::Refusal) { ledger.move("a", to: :fixing_ci) }
  end

  def test_joins_questions_with_the_same_key
    ledger = create(%w[a b].map { |name| repo(name) })
    ledger.ask("a", "tag-prefix", "Which tag prefix?")
    question = ledger.ask("b", "tag-prefix", "Tag prefix please")

    assert_equal(%w[eirvandelden/a eirvandelden/b], question.repos)
    assert_equal(1, ledger.questions.size)
  end

  def test_answer_returns_every_asker
    ledger = create(%w[a b].map { |name| repo(name) })
    ledger.ask("a", "k", "?")
    ledger.ask("b", "k", "?")

    assert_equal(%w[eirvandelden/a eirvandelden/b], ledger.answer("k", "v").repos)
    assert_equal("v", ledger.questions.first.answer)
    assert_raises(Campaign::Refusal) { ledger.answer("k", "again") }
  end

  def test_an_answered_key_can_open_a_new_question
    ledger = create([ repo("a") ])
    ledger.ask("a", "k", "?")
    ledger.answer("k", "v")
    ledger.ask("a", "k", "again?")

    assert_equal([ "v", nil ], ledger.questions.map(&:answer))
  end

  def test_campaign_branch_finds_an_open_entry
    create([ repo("a") ])

    assert(Campaign::Ledger.campaign_branch?("git@github.com:eirvandelden/a.git", SLUG, root: @root))
    refute(Campaign::Ledger.campaign_branch?("git@github.com:eirvandelden/a.git", "other", root: @root))
    refute(Campaign::Ledger.campaign_branch?("git@github.com:eirvandelden/zzz.git", SLUG, root: @root))
  end

  def test_campaign_branch_ignores_a_closed_entry
    ledger = create([ repo("a") ])
    ledger.move("a", to: :dropped, reason: "no")

    refute(Campaign::Ledger.campaign_branch?("git@github.com:eirvandelden/a.git", SLUG, root: @root))
  end

  def test_campaign_branch_fails_closed_on_an_unreadable_ledger
    create([ repo("a") ])
    File.write(File.join(@root, SLUG, "ledger.json"), "{ half")

    assert(Campaign::Ledger.campaign_branch?("git@github.com:eirvandelden/a.git", SLUG, root: @root))
    refute(Campaign::Ledger.campaign_branch?("git@github.com:eirvandelden/a.git", "other", root: @root))
  end

  def test_own_plans_entry_waits_in_awaiting_acceptance
    ledger = create([ repo("a") ])
    ledger.move("a", to: :planning)
    ledger.move("a", to: :awaiting_acceptance)
    plan("a", "draft", critique: "## Critique\n\n### Round 1 (claude)\n\n- Gap →\n")

    assert_raises(Campaign::Refusal) { ledger.offer([ "a" ]) }
    plan("a", "draft")
    assert_equal([ "eirvandelden/a" ], ledger.offer([ "a" ]).repos)
  end

  def test_accept_moves_awaiting_acceptance_to_delivering
    ledger = awaiting(%w[a b])
    shell = RecordingShell.new
    ledger.offer(%w[a b])

    accepted = ledger.accept(shell: shell)

    assert_equal(%i[delivering delivering], accepted.map(&:status))
    assert_equal(2, shell.calls.count { |_, *command| command.last.end_with?("commit-plan") })
    assert_equal(2, shell.calls.count { |_, *command| command.first(2) == %w[git push] })
    assert_match(/Status: accepted \(\d{4}-\d{2}-\d{2}\)/, File.read(plan_file("a")))
  end

  def test_accept_runs_commit_plan_and_push_in_the_change_worktree
    ledger = awaiting(%w[a])
    shell = RecordingShell.new
    ledger.offer(%w[a])

    ledger.accept(shell: shell)

    worktree = File.join(@code, "a", ".worktrees", SLUG)
    assert_equal([ worktree ], shell.calls.map(&:first).uniq)
  end

  def test_accept_with_a_name_accepts_only_that_one
    ledger = awaiting(%w[a b])
    ledger.offer(%w[a b])

    ledger.accept([ "a" ], shell: RecordingShell.new)

    assert_equal(%i[delivering awaiting_acceptance], ledger.entries.map(&:status))
  end

  def test_accept_moves_each_entry_after_its_own_push_and_a_retry_takes_the_rest
    ledger = awaiting(%w[a b c])
    ledger.offer(%w[a b c])

    assert_raises(Campaign::Refusal) { ledger.accept(shell: FailingShell.new("b")) }
    assert_equal(%i[delivering awaiting_acceptance awaiting_acceptance], ledger.entries.map(&:status))
    assert_match(/Status: draft/, File.read(plan_file("b")))

    assert_equal(%w[eirvandelden/b eirvandelden/c], ledger.accept(shell: RecordingShell.new).map(&:name))
    assert_equal(%i[delivering delivering delivering], ledger.entries.map(&:status))
  end

  def test_a_retry_after_a_failed_push_pushes_the_committed_plan_and_takes_the_rest
    ledger = awaiting(%w[a b c])
    ledger.offer(%w[a b c])

    assert_raises(Campaign::Refusal) { ledger.accept(shell: FailingShell.new("b", step: "git push")) }
    assert_equal(%i[delivering awaiting_acceptance awaiting_acceptance], ledger.entries.map(&:status))
    assert_match(/Status: accepted/, File.read(plan_file("b")))

    shell = RecordingShell.new
    assert_equal(%w[eirvandelden/b eirvandelden/c], ledger.accept(shell: shell).map(&:name))
    assert_equal(%i[delivering delivering delivering], ledger.entries.map(&:status))
    assert_equal(1, shell.calls.count { |_, *command| command.last.end_with?("commit-plan") })
  end

  def test_accept_refuses_a_repo_outside_the_last_offer
    ledger = awaiting(%w[a b])
    ledger.offer([ "a" ])

    error = assert_raises(Campaign::Refusal) { ledger.accept([ "b" ], shell: RecordingShell.new) }
    assert_match(/not in the last offer/, error.message)
  end

  def test_accept_refuses_a_changed_plan_digest
    ledger = awaiting(%w[a])
    ledger.offer([ "a" ])
    File.write(plan_file("a"), File.read(plan_file("a")) + "\nLate edit.\n")

    assert_raises(Campaign::Refusal) { ledger.accept(shell: RecordingShell.new) }
    assert_equal(:awaiting_acceptance, ledger.entries.first.status)
  end

  def test_accept_refuses_an_ambiguous_bare_name
    first = repo("same")
    second = repo("same", owner: "eirvandelden-dev")
    ledger = create([ first, second ])

    error = assert_raises(Campaign::Refusal) { ledger.move("same", to: :planning) }
    assert_match(%r{ambiguous: eirvandelden/same, eirvandelden-dev/same}, error.message)
    assert_equal(:planning, ledger.move("eirvandelden-dev/same", to: :planning).status)
  end

  def test_accept_refuses_without_an_offer
    ledger = awaiting(%w[a])

    assert_raises(Campaign::Refusal) { ledger.accept(shell: RecordingShell.new) }
  end

  def test_concurrent_moves_keep_the_ledger_valid
    paths = (1..6).map { |index| repo("r#{index}") }
    create(paths, limit: 10)
    workers = paths.map do |path|
      fork { Campaign::Ledger.open(SLUG, root: @root).move(path, to: :planning) }
    end
    workers.each { |pid| Process.wait(pid) }

    entries = Campaign::Ledger.open(SLUG, root: @root).entries
    assert_equal([ :planning ] * 6, entries.map(&:status))
    assert_empty(Dir.glob(File.join(@root, SLUG, "*.tmp")))
  end

  private

  class RecordingShell
    attr_reader :calls

    def initialize = @calls = []

    def call(dir, *command)
      @calls << [ dir, *command ]
      [ "", "", true ]
    end
  end

  # Fails one step, commit-plan by default, in the repository whose worktree path holds the given name.
  class FailingShell < RecordingShell
    def initialize(name, step: "commit-plan")
      super()
      @name = name
      @step = step
    end

    def call(dir, *command)
      return [ "", "refused", false ] if command.join(" ").include?(@step) && dir.include?("/#{@name}/")

      super
    end
  end

  def create(paths, mode: :own_plans, **options)
    Campaign::Ledger.create(SLUG, repos: paths, mode: mode, root: @root, **options)
  end

  def delivering(name)
    ledger = create([ repo(name) ])
    ledger.move(name, to: :planning)
    ledger.move(name, to: :delivering)
    ledger
  end

  def awaiting(names)
    ledger = create(names.map { |name| repo(name) })
    names.each do |name|
      ledger.move(name, to: :planning)
      ledger.move(name, to: :awaiting_acceptance)
      plan(name, "draft")
    end
    ledger
  end

  def plan_file(name) = File.join(@code, name, ".worktrees", SLUG, "docs/changes", SLUG, "plan.md")

  def plan(name, status, critique: CRITIQUE)
    FileUtils.mkdir_p(File.dirname(plan_file(name)))
    File.write(plan_file(name), "# Plan: x\n\nAuthor: E. Status: #{status}. Type: chore. Delivery: autonomous.\n\n## Problem\n\nRed.\n\n#{critique}")
  end

  def repo(name, owner: "eirvandelden")
    path = File.join(@code, owner == "eirvandelden" ? name : "#{owner}-#{name}")
    FileUtils.mkdir_p(path)
    Open3.capture2e("git", "init", "-q", path)
    Open3.capture2e("git", "-C", path, "remote", "add", "origin", "git@github.com:#{owner}/#{name}.git")
    path
  end
end
