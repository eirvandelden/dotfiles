#!/usr/bin/env ruby
require "minitest/autorun"
require "digest"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require_relative "git_fixture"
require_relative "herdr_app_harness"
require_relative "isolated_git"

# The herdr-app stage scripts hand-off-plan.sh and start-review.sh open a Claude worker beside the
# coordinator through the real herdr-app-pane CLI, which talks to stub herdr-app and hc executables. The
# worker starts as `claude --model <model> <prompt>` in a pane.split argv: the prompt is its last word.
# The coordinator is t10 in pane p10; HC_TERMINAL_ID is set in the child environment only.
#
# Interface these tests pin, beyond the plan: the report files and the row record live in
# <git-common-dir>/herdr-app/; a report is named <stage>-<six mktemp characters>.md.
class HerdrAppWorkerScriptsTest < Minitest::Test
  include HerdrAppHarness
  include HerdrAppHarness::Fixtures

  HAND_OFF_PLAN = File.join(SCRIPTS, "hand-off-plan.sh")
  START_REVIEW = File.join(SCRIPTS, "start-review.sh")
  DISPATCHERS = File.join(REPO_ROOT, "agents/.agents/bin")
  SKILLS_DIR = File.join(REPO_ROOT, "agents/.agents/skills")
  WORKTREE_TOOLS_DIR = File.join(REPO_ROOT, "git/.config/git/worktree-tools")
  SLUG = "some-change".freeze

  # Git runs with no hooks, a fixed identity and no signing.
  #: (String directory, *String arguments) -> bool
  def self.run_git(directory, *arguments)
    system("git", "-C", directory, "-c", "core.hooksPath=/dev/null", "-c", "user.email=test@example.com",
           "-c", "user.name=Test", "-c", "commit.gpgsign=false", *arguments) || raise("git #{arguments.join(' ')} failed")
  end

  # A repository on main at <copy>/repo whose bare origin at <copy>/origin holds main, and whose
  # .worktrees directory is excluded, so a worktree can be created from it.
  WITH_ORIGIN = GitFixture.new do |root|
    repo = File.join(root, "repo")
    origin = File.join(root, "origin")
    system("git", "init", "--quiet", "--initial-branch=main", repo, exception: true)
    run_git(repo, "commit", "--quiet", "--allow-empty", "-m", "initial")
    system("git", "init", "--quiet", "--bare", "--initial-branch=main", origin, exception: true)
    run_git(repo, "remote", "add", "origin", origin)
    run_git(repo, "push", "--quiet", "origin", "main")
    File.write(File.join(repo, ".git", "info", "exclude"), ".worktrees\n")
  end
  private_constant :WITH_ORIGIN

  def setup
    @copy = WITH_ORIGIN.copy
    @repo = File.realpath(File.join(@copy, "repo"))
    @user_home = File.realpath(Dir.mktmpdir("user-home"))
    herdr_app_setup(default_world(cwd: @repo))
    herdr_app_install("gh", "#!/bin/sh\nexit 1\n")
  end

  def teardown
    herdr_app_teardown
    FileUtils.rm_rf([ @copy, @user_home ])
  end

  def test_an_auto_plan_worker_takes_its_critic_from_the_codex_field
    hand_off("plan", SLUG, "--auto", "--codex", "no")
    prompt = prompt_of(herdr_app_only_opening)

    refute_includes(prompt, "other model")
    assert_includes(prompt, "critic the plan skill's Auto mode names")
  end

  def test_a_campaign_plan_worker_runs_on_sonnet_with_a_sonnet_critic
    _, stderr, status = hand_off("plan", SLUG, "--auto", "--codex", "no", "--campaign")

    assert(status.success?, stderr)
    opening = herdr_app_only_opening
    assert_equal("sonnet", model_of(opening))
    assert_includes(prompt_of(opening), "This is campaign work")
    assert_includes(prompt_of(opening), "claude -p --model sonnet --permission-mode plan")
  end

  def test_an_autonomous_plan_outside_a_campaign_keeps_opus
    hand_off("plan", SLUG, "--auto", "--codex", "no")

    opening = herdr_app_only_opening
    assert_equal("opus", model_of(opening))
    refute_includes(prompt_of(opening), "--model sonnet")
  end

  def test_plan_reference_runs_on_sonnet
    reference = campaign_reference("camp")

    _, stderr, status = hand_off("plan", SLUG, "--reference", reference, env: { "HOME" => @user_home })

    assert(status.success?, stderr)
    opening = herdr_app_only_opening
    assert_equal("sonnet", model_of(opening))
    assert_includes(prompt_of(opening), "claude -p --model sonnet --permission-mode plan")
  end

  def test_campaign_outside_plan_auto_is_refused
    [ %w[plan fix-login --campaign], %w[implement fix-login --auto --campaign], %w[deliver fix-ci --campaign] ].each do |arguments|
      _, stderr, status = hand_off(*arguments)

      assert_equal(1, status.exitstatus)
      assert_match(/--campaign/, stderr)
    end
    assert_empty(herdr_app_calls)
  end

  def test_campaign_combines_with_reference_and_codex_yes
    reference = campaign_reference("camp")
    _, stderr, status = hand_off("plan", SLUG, "--reference", reference, "--campaign", env: { "HOME" => @user_home })
    assert(status.success?, stderr)
    assert_equal("sonnet", model_of(herdr_app_only_opening))
  end

  def test_campaign_with_codex_yes_is_accepted_on_sonnet
    _, stderr, status = hand_off("plan", SLUG, "--auto", "--codex", "yes", "--campaign")
    assert(status.success?, stderr)
    assert_equal("sonnet", model_of(herdr_app_only_opening))
  end

  def test_an_auto_plan_worker_records_the_codex_value
    hand_off("plan", SLUG, "--auto", "--codex", "yes")

    assert_includes(prompt_of(herdr_app_only_opening), "Record `Codex: yes` in the header")
  end

  def test_plan_auto_without_codex_is_refused
    _, stderr, status = hand_off("plan", SLUG, "--auto")

    assert_equal(1, status.exitstatus)
    assert_match(/--codex yes\|no/, stderr)
    assert_empty(herdr_app_calls)
  end

  def test_codex_outside_plan_auto_is_refused
    [ [ "plan", SLUG, "--codex", "yes" ], [ "implement", SLUG, "--auto", "--codex", "yes" ] ].each do |arguments|
      _, stderr, status = hand_off(*arguments)

      assert_equal(1, status.exitstatus, arguments.join(" "))
      assert_match(/--codex/, stderr)
    end
    assert_empty(herdr_app_calls)
  end

  def test_refuses_a_slug_that_looks_like_an_option
    _, stderr, status = hand_off("plan", "--auto")

    assert_equal(1, status.exitstatus)
    assert_match(/slug/i, stderr)
    assert_empty(herdr_app_calls)
  end

  def test_a_forgotten_slug_with_codex_names_the_slug
    _, stderr, status = hand_off("plan", "--auto", "--codex", "yes")

    assert_equal(1, status.exitstatus)
    assert_match(/looks like an option/, stderr)
    assert_empty(herdr_app_calls)
  end

  def test_plan_hand_off_opens_a_change_space_and_shows_it
    _, stderr, status = hand_off("plan", SLUG)

    assert(status.success?, stderr)
    request = herdr_app_actions("space.new").first
    assert_equal(1, herdr_app_actions("space.new").size)
    assert_equal([ SLUG, false ], request.values_at("name", "focus"))
    assert_equal(worktree_path(SLUG), File.realpath(request.fetch("folder")))
    assert_equal("opus", model_of(request))
    world = herdr_app_world
    change = world["spaces"].find { |space| space["name"] == SLUG }
    assert_equal(%w[t61], change["tabs"].flat_map { |tab| tab["terminals"] }.map { |row| row["terminal"] })
    assert_equal(%w[t10 t11], world["spaces"].first["tabs"].flat_map { |tab| tab["terminals"] }.map { |row| row["terminal"] })
    assert_equal(change["id"], world["selected_space"])
    assert_equal("p61", world[HerdrAppHarness::FOCUS_KEY])
    assert_empty(herdr_app_splits)
  end

  def test_exits_1_when_the_pane_does_not_start
    herdr_app_world_change { |world| world["new_terminal"] = [ terminal("new", cwd: @repo) ] }

    _, stderr, status = hand_off("plan", SLUG)

    assert_equal(1, status.exitstatus)
    refute_empty(stderr)
    assert_equal([ { "pane" => "p61" } ], herdr_app_actions("pane.close"))
    assert_empty(row_record(SLUG))
  end

  def test_implement_handoff_opens_a_stage_pane_in_the_change_space_and_reports_back
    stdout, stderr, status = dispatch("hand-off-plan", "implement", SLUG)

    assert(status.success?, stderr)
    split = herdr_app_only_opening
    assert_equal("new space", split["direction"])
    assert_includes(split["argv"], worktree_path(SLUG))
    assert_equal("sonnet", model_of(split))
    assert_equal(%w[t61], row_record(SLUG))
    report = report_in(prompt_of(split), "implement")
    assert_includes(stdout, report)
    assert_match(/hc send t10\b/, prompt_of(split))
    assert_includes(prompt_of(split), "Handoff done:")
    # The real round trip, a worker's hc send reaching the coordinator, rests on the sandbox live check (plan Proof).
  end

  def test_plan_handoff_through_the_dispatcher_launches_a_worker_told_to_report_plan_ready
    _, stderr, status = dispatch("hand-off-plan", "plan", SLUG)

    assert(status.success?, stderr)
    opening = herdr_app_only_opening
    assert_includes(opening["argv"], worktree_path(SLUG))
    assert_match(/hc send t10\b/, prompt_of(opening))
    assert_includes(prompt_of(opening), "Plan ready:")
  end

  def test_plan_opens_in_plan_mode
    _, stderr, status = hand_off("plan", SLUG)

    assert(status.success?, stderr)
    opening = herdr_app_only_opening
    assert_equal("opus", model_of(opening))
    assert_includes(opening["argv"].join(" "), "--permission-mode plan")
  end

  def test_auto_plan_and_implement_never_start_in_plan_mode
    hand_off("plan", SLUG, "--auto", "--codex", "no")
    hand_off("implement", SLUG)

    refute(herdr_app_openings.any? { |request| request["argv"].join(" ").include?("--permission-mode") })
  end

  def test_plan_opens_the_change_space_and_implement_splits_into_it_with_their_models
    hand_off("plan", SLUG)
    hand_off("implement", SLUG)

    assert_equal([ "new space", "right" ], herdr_app_openings.map { |request| request["direction"] })
    assert_equal(%w[opus sonnet], herdr_app_openings.map { |request| model_of(request) })
    assert_equal([ nil, "p61" ], herdr_app_openings.map { |request| request["pane"] })
  end

  def test_auto_changes_the_prompt
    hand_off("plan", SLUG, "--auto", "--codex", "no")
    hand_off("implement", SLUG, "--auto")
    plan, implement = herdr_app_openings.map { |request| prompt_of(request) }

    [ plan, implement ].each { |prompt| assert_match(/with the auto argument/, prompt) }
    refute_includes(plan, "literal word")
    assert_includes(plan, "Status: draft")
    assert_includes(plan, "do not start the next stage")
    assert_includes(implement, "Decision needed:")
  end

  def test_the_prompt_names_hc_send_to_the_coordinator_and_the_absolute_herdr_app_pane_close
    _, stderr, status = hand_off("plan", SLUG, env: { "HERDR_APP_PANE" => nil })

    assert(status.success?, stderr)
    prompt = prompt_of(herdr_app_only_opening)
    assert_match(/hc send t10\b/, prompt)
    assert_includes(prompt, "Plan ready:")
    assert_includes(prompt, "at most twelve times")
    assert_includes(prompt, "#{PANE_CLI} close")
    assert_includes(prompt, "COORDINATOR=t10")
    refute_match(/\brex (send|block)\b/, prompt)
  end

  def test_two_handoffs_get_two_empty_report_files
    hand_off("plan", SLUG)
    hand_off("plan", SLUG)

    reports = herdr_app_openings.map { |request| report_in(prompt_of(request), "plan") }

    assert_equal(2, reports.uniq.size, reports.inspect)
    reports.each { |report| assert(File.zero?(report), "#{report} is not an empty file") }
  end

  def test_plan_hand_off_passes_focus
    _, stderr, status = hand_off("plan", SLUG)

    assert(status.success?, stderr)
    assert_equal("p61", herdr_app_world[HerdrAppHarness::FOCUS_KEY])
    assert_equal({ "pane" => "p61" }, herdr_app_actions("pane.focus").last)
    assert_equal(1, herdr_app_actions("space.select").size)
  end

  def test_auto_plan_and_implement_do_not_pass_focus
    [ [ "plan", SLUG, "--auto", "--codex", "no" ], [ "implement", SLUG ] ].each do |arguments|
      _, stderr, status = hand_off(*arguments)

      assert(status.success?, stderr)
    end

    assert_equal(2, herdr_app_openings.size)
    assert_equal("p11", herdr_app_world[HerdrAppHarness::FOCUS_KEY])
    assert_equal("sp1", herdr_app_world["selected_space"])
    assert_empty(herdr_app_actions("space.select"))
  end

  def test_brainstorm_file_is_named_in_the_prompt
    file = brainstorm_file("## Decisions\n- Use Y.\n")

    _, stderr, status = hand_off("plan", SLUG, "--brainstorm", file)
    hand_off("plan", SLUG)
    with, without = herdr_app_openings.map { |request| prompt_of(request) }

    assert(status.success?, stderr)
    assert_includes(with, file)
    assert_match(/treat its Decisions as agreed/, with)
    refute_match(/already decided|as agreed|brainstorm-/, without)
  end

  def test_brainstorm_flag_works_in_either_order_with_auto
    file = brainstorm_file("## Decisions\n- Use Y.\n")

    _, stderr, status = hand_off("plan", SLUG, "--brainstorm", file, "--auto", "--codex", "no")

    assert(status.success?, stderr)
    assert_includes(prompt_of(herdr_app_only_opening), file)
  end

  def test_brainstorm_errors_create_no_worktree
    empty = brainstorm_file("")
    [ %w[plan --brainstorm /no/such/file], [ "plan", "--brainstorm", empty ], %w[plan --brainstorm],
      [ "implement", "--brainstorm", brainstorm_file("x\n") ], %w[plan --bogus],
      [ "plan", "--brainstorm", "" ], [ "implement", "--brainstorm", "" ],
      [ "plan", "--brainstorm", @copy ] ].each do |stage, *options|
      _, stderr, status = hand_off(stage, SLUG, *options)

      assert_equal(1, status.exitstatus, options.inspect)
      refute_empty(stderr)
    end
    refute_path_exists(File.join(@repo, ".worktrees", SLUG))
    assert_empty(herdr_app_calls)
  end

  def test_start_review_opens_a_review_pane_in_the_row
    worktree = linked_worktree("handed-over")
    add_change_space("t20", "p20", cwd: worktree)
    record_row("handed-over", "t20")

    _, stderr, status = dispatch("start-review", chdir: worktree)

    assert(status.success?, stderr)
    split = herdr_app_only_split
    assert_equal(%w[p20 right], split.values_at("pane", "direction"))
    assert_includes(split["argv"], worktree)
    assert_equal("opus", model_of(split))
    assert_includes(prompt_of(split), "review.md")
    assert_equal(%w[t20 t61], row_record("handed-over"))
  end

  def test_opens_claude_model_opus_in_the_row
    self.class.run_git(@repo, "checkout", "--quiet", "-b", "feature")

    _, stderr, status = review

    assert(status.success?, stderr)
    split = herdr_app_only_split
    assert_equal(%w[p10 right], split.values_at("pane", "direction"))
    assert_equal("opus", model_of(split))
    assert_match(/hc send t10\b/, prompt_of(split))
    assert_equal(%w[t61], row_record("feature"))
  end

  def test_opens_unrecorded_without_a_change_folder
    _, stderr, status = review

    assert(status.success?, stderr)
    assert_equal(1, herdr_app_splits.size)
    assert_empty(Dir.glob(File.join(report_directory, "stage-panes-*")))
  end

  def test_refuses_without_a_base_branch
    self.class.run_git(@repo, "remote", "remove", "origin")
    self.class.run_git(@repo, "branch", "-m", "main", "feature")

    _, stderr, status = review

    assert_equal(1, status.exitstatus)
    assert_match(/branch/i, stderr)
    assert_empty(herdr_app_calls)
  end

  def test_plan_reference_implies_auto_without_codex
    reference = campaign_reference("camp")

    _, stderr, status = hand_off("plan", SLUG, "--reference", reference, env: { "HOME" => @user_home })

    assert(status.success?, stderr)
    opening = herdr_app_only_opening
    prompt = prompt_of(opening)
    refute_includes(opening["argv"][0...-1], "--permission-mode")
    assert_includes(prompt, "with the auto argument")
    assert_includes(prompt, "Plan committed:")
    assert_includes(prompt, "Reference: ~/.agents/campaigns/camp/reference-plan.md @ #{Digest::SHA256.hexdigest(File.read(reference))[0, 12]}")
    refute_includes(prompt, @user_home)
  end

  def test_plan_reference_refuses_codex_and_brainstorm
    reference = campaign_reference("camp")

    _, stderr, status = hand_off("plan", SLUG, "--reference", reference, "--codex", "no", env: { "HOME" => @user_home })
    assert_equal(1, status.exitstatus)
    assert_match(/--reference cannot combine with --codex/, stderr)

    _, stderr, status = hand_off("plan", SLUG, "--reference", reference, "--brainstorm", reference, env: { "HOME" => @user_home })
    assert_equal(1, status.exitstatus)
    assert_match(/--reference cannot combine with --brainstorm/, stderr)
    assert_empty(herdr_app_calls)
  end

  def test_plan_reference_refuses_a_file_outside_the_campaigns_folder
    elsewhere = File.join(@user_home, "plan.md")
    File.write(elsewhere, "# Plan: x\n")

    _, stderr, status = hand_off("plan", SLUG, "--reference", elsewhere, env: { "HOME" => @user_home })

    assert_equal(1, status.exitstatus)
    assert_match(%r{~/.agents/campaigns/<slug>/reference-plan.md}, stderr)
    assert_empty(herdr_app_calls)
  end

  def test_plan_reference_replaces_the_acceptance_instruction
    reference = campaign_reference("camp")

    hand_off("plan", SLUG, "--reference", reference, env: { "HOME" => @user_home })
    prompt = prompt_of(herdr_app_only_opening)

    assert_includes(prompt, "Status: accepted")
    assert_includes(prompt, "Deviations: none")
    assert_includes(prompt, "Commit plan.md with commit-plan")
    refute_includes(prompt, "Etienne reads the closed critique and accepts the plan himself")
  end

  def test_deliver_refuses_an_uncommitted_or_unaccepted_plan
    _, stderr, status = hand_off("deliver", SLUG)
    assert_equal(1, status.exitstatus)
    assert_match(/deliver needs an accepted, autonomous/, stderr)

    commit_plan_on_branch(SLUG, "Status: draft. Delivery: autonomous.")
    _, stderr, status = hand_off("deliver", SLUG)
    assert_equal(1, status.exitstatus)
    assert_match(/deliver needs an accepted, autonomous/, stderr)
    assert_empty(herdr_app_calls)
  end

  def test_deliver_opens_a_new_row_without_a_change_space
    commit_plan_on_branch(SLUG, "Status: accepted. Delivery: autonomous.")

    _, stderr, status = hand_off("deliver", SLUG)

    assert(status.success?, stderr)
    opening = herdr_app_only_opening
    assert_equal("new space", opening["direction"])
    assert_equal("sonnet", model_of(opening))
  end

  def test_deliver_joins_the_row_when_the_change_has_one
    commit_plan_on_branch(SLUG, "Status: accepted. Delivery: autonomous.")
    record_row(SLUG, "t61")
    add_change_space("t61", "p61", cwd: worktree_path_after_plan(SLUG))

    _, stderr, status = hand_off("deliver", SLUG)

    assert(status.success?, stderr)
    assert_equal("right", herdr_app_only_opening["direction"])
  end

  def test_deliver_prompt_holds_the_campaign_worker_protocol
    commit_plan_on_branch(SLUG, "Status: accepted. Delivery: autonomous.")

    hand_off("deliver", SLUG)
    prompt = prompt_of(herdr_app_only_opening)

    assert_includes(prompt, "never address Etienne")
    assert_includes(prompt, 'hc send t10 with one line that starts with "Question: "')
    assert_includes(prompt, 'starts with "Answer:"')
    assert_includes(prompt, "ship --no-merge")
    assert_includes(prompt, "Head: <sha40>")
    assert_includes(prompt, "Never merge")
    assert_includes(prompt, "run ship --no-merge as the whole command, without pipes or redirects")
    refute_includes(prompt, "Accept step")
  end

  def test_reports_keep_word_and_report_path
    commit_plan_on_branch(SLUG, "Status: accepted. Delivery: autonomous.")
    hand_off("deliver", SLUG)
    prompt = prompt_of(herdr_app_only_opening)

    report = report_in(prompt, "deliver")
    assert_match(/the single line Ready: followed by that file path/, prompt)
    assert_includes(prompt, report)
  end

  def test_code_root_passes_env_setting_sources_and_settings
    commit_plan_on_branch(SLUG, "Status: accepted. Delivery: autonomous.")
    settings = File.join(@user_home, "settings.json")
    File.write(settings, "{}")

    _, stderr, status = hand_off("deliver", SLUG, env: { "HERDR_APP_CODE_ROOT" => REPO_ROOT, "HERDR_APP_CAMPAIGN_SETTINGS" => settings })

    assert(status.success?, stderr)
    argv = herdr_app_only_opening["argv"]
    start = argv.index("env")
    assert_equal([ "env", "HERDR_APP_CODE_ROOT=#{REPO_ROOT}", "claude", "--setting-sources", "project,local", "--settings", settings ], argv[start, 7])
    assert_includes(argv.last, "Use the code root #{REPO_ROOT}")
    assert_equal("sonnet", model_of(herdr_app_only_opening))
  end

  def test_code_root_without_campaign_settings_is_refused
    commit_plan_on_branch(SLUG, "Status: accepted. Delivery: autonomous.")

    _, stderr, status = hand_off("deliver", SLUG, env: { "HERDR_APP_CODE_ROOT" => REPO_ROOT })

    assert_equal(1, status.exitstatus)
    assert_match(/HERDR_APP_CAMPAIGN_SETTINGS/, stderr)
  end

  private

  def campaign_reference(campaign)
    home = @user_home
    path = File.join(home, ".agents/campaigns", campaign, "reference-plan.md")
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "# Plan: #{campaign}\n\nStatus: accepted. Delivery: autonomous. Codex: no.\n\n## Problem\n\nRed.\n")
    File.realpath(path)
  end

  # The plan stage leaves its worktree behind, with the plan committed on the change's branch.
  def commit_plan_on_branch(slug, header)
    worktree = File.join(@repo, ".worktrees", slug)
    self.class.run_git(@repo, "worktree", "add", "--quiet", "-b", slug, worktree)
    folder = File.join(worktree, "docs/changes", slug)
    FileUtils.mkdir_p(folder)
    File.write(File.join(folder, "plan.md"), "# Plan: x\n\nAuthor: E. #{header}\n\n## Problem\n\nRed.\n")
    self.class.run_git(worktree, "add", ".")
    self.class.run_git(worktree, "commit", "--quiet", "-m", "plan")
  end

  def worktree_path_after_plan(slug)
    File.realpath(File.join(@repo, ".worktrees", slug))
  end

  def environment(env)
    herdr_app_env(pane_cli: PANE_CLI).merge(
      "WORKTREE_TOOLS_DIR" => WORKTREE_TOOLS_DIR, "CLAUDE_SKILLS_DIR" => SKILLS_DIR, "HERDR_APP_SCRIPTS_DIR" => SCRIPTS
    ).merge(env)
  end

  def hand_off(*arguments, env: {})
    Open3.capture3(environment(env), HAND_OFF_PLAN, *arguments, chdir: @repo)
  end

  def review(chdir: @repo)
    Open3.capture3(environment({}), START_REVIEW, chdir: chdir)
  end

  def dispatch(name, *arguments, chdir: @repo)
    Open3.capture3(environment({}), File.join(DISPATCHERS, name), *arguments, chdir: chdir)
  end

  def brainstorm_file(content)
    path = File.join(@copy, "brainstorm-#{File.basename(Dir.mktmpdir(nil, @copy))}.md")
    File.write(path, content)
    path
  end

  def prompt_of(request)
    request["argv"].last
  end

  def model_of(request)
    argv = request["argv"]
    argv[argv.index("--model") + 1]
  end

  def report_in(prompt, stage)
    report = prompt[%r{/[^\s'"]*/herdr-app/#{stage}-[A-Za-z0-9]{6}\.md}]
    refute_nil(report, "the prompt names no #{stage} report file")
    assert_equal(report_directory, File.dirname(report))
    report
  end

  def worktree_path(slug)
    File.realpath(File.join(@repo, ".worktrees", slug))
  end

  def linked_worktree(branch)
    path = File.join(@copy, branch)
    self.class.run_git(@repo, "worktree", "add", "--quiet", "-b", branch, path)
    File.realpath(path)
  end

  # A change space sp7 whose first terminal, an idle agent, was spawned in cwd.
  def add_change_space(address, pane, cwd:)
    herdr_app_world_change do |world|
      world["spaces"] << space("sp7", tab("tb7", agent_row(address, pane, "idle")), name: "handed-over")
      world["terminals"][address] = [ terminal(address, cwd: cwd, status: agent, space: "sp7", tab: "tb7") ]
    end
  end

  def report_directory
    File.join(@repo, ".git", "herdr-app")
  end

  def record_row(slug, *lines)
    FileUtils.mkdir_p(report_directory)
    File.write(File.join(report_directory, "stage-panes-#{slug}"), lines.map { |line| "#{line}\n" }.join)
  end

  def row_record(slug)
    path = File.join(report_directory, "stage-panes-#{slug}")
    File.exist?(path) ? File.readlines(path, chomp: true) : []
  end
end
