#!/usr/bin/env ruby
require "minitest/autorun"
require "English"
require "json"
require "shellwords"
require_relative "herdr_app_agents_harness"
require_relative "isolated_git"

# herdr-app-agents, run as a child process against stub hc and ps. See herdr_app_agents_harness.rb for the world.
class HerdrAppAgentsCliTest < Minitest::Test
  include HerdrAppAgentsHarness
  include HerdrAppAgentsHarness::Fixtures

  TERMINAL = "t5".freeze
  ADOPTED_ID = "33333333-4444-4555-8666-777777777777".freeze
  ADOPTED_PID = 5003
  FOUR_IDS = { "t6" => "00000000-0000-4000-8000-000000000006", "t7" => "00000000-0000-4000-8000-000000000007",
               "t8" => "00000000-0000-4000-8000-000000000008", "t9" => "00000000-0000-4000-8000-000000000009" }.freeze

  def setup
    @cwd = File.realpath(Dir.mktmpdir("agents-cwd"))
    agents_setup
  end

  def teardown
    agents_teardown
    FileUtils.rm_rf(@cwd)
  end

  # --- record ---

  def test_record_claude_writes_the_terminals_record
    claude_pane(argv: %w[claude --permission-mode plan])

    stdout, _stderr, status = record_claude

    assert_predicate(status, :success?)
    assert_empty(stdout)
    record = JSON.parse(File.read(agents_record_path("default", TERMINAL)))
    assert_equal(
      { "core" => "default", "terminal" => TERMINAL, "kind" => "claude", "session_id" => CLAUDE_ID, "cwd" => @cwd,
        "flags" => %w[--permission-mode plan], "resumed_at" => nil },
      record.except("recorded_at", "transcript_path")
    )
    assert_equal(File.join(@agents_dir, "transcript.jsonl"), record["transcript_path"])
    assert_in_delta(Time.now, Time.iso8601(record["recorded_at"]), 30)
  end

  def test_record_codex_writes_the_terminals_record
    world(TERMINAL => agent(TERMINAL, %w[codex -s workspace-write -a never], cwd: @cwd, app: "codex"),
          ps: hook_chain("codex -s workspace-write"))

    _stdout, _stderr, status = agents_cli("record", "codex", stdin: agents_session_payload(CODEX_ID),
                                                            env: pane_env)

    assert_predicate(status, :success?)
    record = JSON.parse(File.read(agents_record_path("default", TERMINAL)))
    assert_equal([ "codex", CODEX_ID, %w[-s workspace-write -a never] ],
                 record.values_at("kind", "session_id", "flags"))
  end

  def test_record_skips_claude_print_mode
    claude_pane

    _stdout, _stderr, status = record_claude(env: { "CLAUDE_CODE_ENTRYPOINT" => "sdk-cli" })

    assert_predicate(status, :success?)
    refute_path_exists(agents_record_path("default", TERMINAL))
    assert_empty(agents_calls)
  end

  def test_record_skips_a_foreground_codex_exec
    world(TERMINAL => agent(TERMINAL, %w[codex exec fix], cwd: @cwd, app: "codex"), ps: hook_chain("codex exec fix"))

    _stdout, _stderr, status = agents_cli("record", "codex", stdin: agents_session_payload(CODEX_ID), env: pane_env)

    assert_predicate(status, :success?)
    refute_path_exists(agents_record_path("default", TERMINAL))
  end

  def test_record_skips_outside_herdr_app
    claude_pane

    _stdout, _stderr, status = record_claude(env: { "HC_TERMINAL_ID" => nil })

    assert_predicate(status, :success?)
    assert_empty(agents_calls)
  end

  def test_record_makes_one_hc_get_and_one_hc_ls
    claude_pane

    record_claude

    assert_equal([ [ "hc", "default", "get", TERMINAL, "--json" ], [ "hc", "default", "ls", "--json" ] ],
                 agents_calls.select { |call| call[0] == "hc" })

    assert_equal(1, agents_calls.count { |call| call[0] == "ps" })
  end

  def test_record_refuses_a_broken_hook_lineage
    world(TERMINAL => agent(TERMINAL, %w[claude], cwd: @cwd),
          ps: [ "$RECORDER #{HOOK_PID} ruby herdr-app-agents record claude",
                "#{HOOK_PID} 6000 codex app-server --listen", "6000 1 launchd" ])

    _stdout, _stderr, status = record_claude

    assert_predicate(status, :success?)
    refute_path_exists(agents_record_path("default", TERMINAL))
    assert_match(/lineage/, File.read(File.join(agents_store, "recorder.log")))
  end

  def test_record_survives_a_malformed_payload
    claude_pane

    stdout, _stderr, status = record_claude(stdin: "{not json")

    assert_predicate(status, :success?)
    assert_empty(stdout)
    refute_path_exists(agents_record_path("default", TERMINAL))
    assert_path_exists(File.join(agents_store, "recorder.log"))
  end

  # --- restore ---

  def test_restore_resumes_claude_in_its_terminal
    world(TERMINAL => shell(TERMINAL))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID, flags: %w[--permission-mode plan])

    stdout, _stderr, status = agents_cli("restore")

    assert_predicate(status, :success?)
    assert_equal("herdr-app-agents: restored 1 agents\n", stdout)
    assert_equal([ [ "default", TERMINAL, "cd /tmp/project && claude --resume #{CLAUDE_ID} --permission-mode plan" ] ],
                 agents_sends)
  end

  def test_restore_resumes_codex_in_its_terminal
    world(TERMINAL => shell(TERMINAL))
    agents_write_record(terminal: TERMINAL, session_id: CODEX_ID, kind: "codex", flags: %w[-s workspace-write])

    agents_cli("restore")

    assert_equal([ [ "default", TERMINAL, "cd /tmp/project && codex resume #{CODEX_ID} -s workspace-write" ] ],
                 agents_sends)
  end

  def test_restore_returns_four_sessions_in_one_folder_to_their_own_terminals
    world(**FOUR_IDS.keys.to_h { |terminal| [ terminal.to_sym, shell(terminal) ] })
    FOUR_IDS.each_with_index do |(terminal, id), index|
      agents_write_record(terminal: terminal, session_id: id, transcript_age: 100 + index)
    end

    stdout, = agents_cli("restore")

    assert_match(/restored 4 agents/, stdout)
    assert_equal(FOUR_IDS.map { |terminal, id| [ "default", terminal, "cd /tmp/project && claude --resume #{id}" ] }.sort,
                 agents_sends.sort)
  end

  def test_restore_leaves_a_transcript_older_than_the_window
    world(t6: shell("t6"), t7: shell("t7"))
    agents_write_record(terminal: "t6", session_id: CLAUDE_ID, transcript_age: 120)
    agents_write_record(terminal: "t7", session_id: CODEX_ID, kind: "codex", transcript_age: 120 + 601)

    stdout, = agents_cli("restore")

    assert_match(/restored 1 agents/, stdout)
    assert_equal([ "t6" ], agents_sends.map { |send| send[1] })
  end

  def test_restore_leaves_a_terminal_that_is_not_a_bare_shell
    world(TERMINAL => agent(TERMINAL, %w[claude]))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)

    stdout, stderr, status = agents_cli("restore")

    assert_predicate(status, :success?)
    assert_match(/restored 0 agents/, stdout)
    assert_match(/#{TERMINAL}: not a bare shell/, stderr)
    assert_empty(agents_sends)
  end

  def test_restore_names_a_closed_terminal
    world(t6: shell("t6"))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)
    agents_write_live_list({ TERMINAL => [ 3600, nil ] })

    stdout, stderr, = agents_cli("restore")

    assert_match(/restored 0 agents/, stdout)
    assert_match(/#{TERMINAL}: terminal is closed/, stderr)
    refute_match(/bare shell/, stderr)
  end

  def test_restore_names_a_refused_send
    agents_world_write("cores" => { "default" => core([ shell(TERMINAL) ]).merge("refuse_send" => [ TERMINAL ]) })
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)

    stdout, stderr, = agents_cli("restore")

    assert_match(/restored 0 agents/, stdout)
    assert_match(/#{TERMINAL}: hc refused the send/, stderr)
    refute_match(/bare shell/, stderr)
  end

  def test_restore_skips_a_session_reopened_elsewhere_without_its_id_in_argv
    world(TERMINAL => shell(TERMINAL), t6: shell("t6"))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)
    agents_write_record(terminal: "t6", session_id: CLAUDE_ID, recorded_age: 5)

    stdout, = agents_cli("restore")

    assert_match(/restored 0 agents/, stdout)
    assert_empty(agents_sends)
  end

  def test_restore_skips_a_session_whose_id_is_in_ps
    world(TERMINAL => shell(TERMINAL), ps: [ "9001 1 claude --resume #{CLAUDE_ID}" ])
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)

    stdout, = agents_cli("restore")

    assert_match(/restored 0 agents/, stdout)
    assert_empty(agents_sends)
  end

  def test_restore_twice_types_once
    world(TERMINAL => shell(TERMINAL))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)

    agents_cli("restore")
    stdout, = agents_cli("restore")

    assert_match(/restored 0 agents/, stdout)
    assert_equal(1, agents_sends.size)
  end

  def test_restore_refuses_while_another_restore_holds_the_lock
    world(TERMINAL => shell(TERMINAL))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)

    stdout, stderr, status = File.open(File.join(agents_store, "restore.lock"), File::CREAT | File::RDWR) do |lock|
      lock.flock(File::LOCK_EX)
      agents_cli("restore")
    end

    assert_equal(1, status.exitstatus)
    assert_empty(stdout)
    assert_match(/another restore/, stderr)
    assert_empty(agents_sends)
  end

  def test_restore_covers_the_work_core_with_its_own_hc_session
    agents_world_write("cores" => { "default" => core([ shell(TERMINAL) ]),
                                    "work" => core([ shell(TERMINAL) ]) }, "ps" => [])
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)
    agents_write_record(terminal: TERMINAL, session_id: CODEX_ID, kind: "codex", core: "work")

    stdout, = agents_cli("restore")

    assert_match(/restored 2 agents/, stdout)
    assert_equal([ [ "default", TERMINAL, "cd /tmp/project && claude --resume #{CLAUDE_ID}" ],
                   [ "work", TERMINAL, "cd /tmp/project && codex resume #{CODEX_ID}" ] ], agents_sends.sort)
  end

  def test_restore_prints_the_count
    world(t6: shell("t6"), t7: shell("t7"))
    agents_write_record(terminal: "t6", session_id: CLAUDE_ID)
    agents_write_record(terminal: "t7", session_id: CODEX_ID, kind: "codex")

    stdout, = agents_cli("restore")

    assert_equal("herdr-app-agents: restored 2 agents\n", stdout)
  end

  def test_restore_calls_hc_once_per_core_and_per_candidate_and_ps_once
    agents_world_write("cores" => { "default" => core([ shell("t6"), shell("t7") ]), "work" => core([ shell(TERMINAL) ]) },
                       "ps" => [])
    agents_write_record(terminal: "t6", session_id: CLAUDE_ID)
    agents_write_record(terminal: "t7", session_id: CODEX_ID, kind: "codex")
    agents_write_record(terminal: TERMINAL, session_id: FOUR_IDS["t6"], core: "work")

    agents_cli("restore")

    hc_calls = agents_calls.select { |call| call[0] == "hc" }.map { |call| call[2] }
    assert_equal(2, hc_calls.count("server"))
    assert_equal(3, hc_calls.count("get"))
    refute_includes(hc_calls, "ls")
    assert_equal(1, agents_calls.count { |call| call[0] == "ps" })
  end

  def test_restore_leaves_a_core_that_is_not_running_alone
    world(TERMINAL => shell(TERMINAL))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID, core: "stopped", core_running: false)

    stdout, stderr, status = agents_cli("restore")

    assert_predicate(status, :success?)
    assert_match(/restored 0 agents/, stdout)
    assert_match(%r{skipped core stopped: not running}, stderr)
    assert_empty(agents_calls.select { |call| call[0] == "hc" })
  end

  def test_restore_refuses_inside_an_agent
    world(TERMINAL => shell(TERMINAL))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)

    [ { "CLAUDECODE" => "1" }, { "CODEX_THREAD_ID" => "x" } ].each do |env|
      _stdout, stderr, status = agents_cli("restore", env: env)

      assert_equal(1, status.exitstatus)
      assert_match(/inside an agent/, stderr)
    end
    assert_empty(agents_calls)
  end

  def test_restore_skips_a_tampered_record
    world(TERMINAL => shell(TERMINAL), t6: shell("t6"))
    agents_write_record(terminal: TERMINAL, session_id: "1; touch pwned")
    agents_write_record(terminal: "t6", session_id: CODEX_ID, kind: "codex", cwd: "/tmp/a b")

    stdout, _stderr, status = agents_cli("restore")

    assert_predicate(status, :success?)
    assert_match(/restored 1 agents/, stdout)
    assert_equal([ [ "default", "t6", "cd /tmp/a\\ b && codex resume #{CODEX_ID}" ] ], agents_sends)
  end

  # --- live list: restore ---

  def test_restore_resumes_an_agent_idle_for_three_hours
    world(TERMINAL => shell(TERMINAL))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID, transcript_age: 3 * 3600)
    agents_write_live_list({ TERMINAL => [ 4 * 3600, nil ] }, refreshed_age: 3 * 3600)

    stdout, stderr, = agents_cli("restore")

    assert_match(/restored 1 agents/, stdout)
    assert_empty(stderr)
    assert_equal([ [ "default", TERMINAL, "cd /tmp/project && claude --resume #{CLAUDE_ID}" ] ], agents_sends)
  end

  def test_restore_leaves_an_agent_missed_before_the_shutdown
    world(t6: shell("t6"), t7: shell("t7"))
    agents_write_record(terminal: "t6", session_id: CLAUDE_ID, transcript_age: 3 * 3600)
    agents_write_record(terminal: "t7", session_id: CODEX_ID, kind: "codex", transcript_age: 5 * 3600)
    agents_write_live_list({ "t6" => [ 4 * 3600, nil ], "t7" => [ 6 * 3600, 4 * 3600 ] }, refreshed_age: 3 * 3600)

    stdout, = agents_cli("restore")

    assert_match(/restored 1 agents/, stdout)
    assert_equal([ "t6" ], agents_sends.map { |send| send[1] })
  end

  def test_restore_keeps_the_previous_run_after_a_refresh_in_the_new_run
    world(TERMINAL => shell(TERMINAL), t9: agent("t9", %w[claude], cwd: @cwd), ps: hook_chain)
    agents_write_record(terminal: TERMINAL, session_id: CODEX_ID, kind: "codex", transcript_age: 3 * 3600)
    agents_write_live_list({ TERMINAL => [ 4 * 3600, nil ] }, refreshed_age: 3 * 3600)

    agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID), env: pane_env("t9"))
    stdout, = agents_cli("restore")

    assert_match(/restored 1 agents/, stdout)
    assert_equal([ TERMINAL ], agents_sends.map { |send| send[1] })
  end

  def test_restore_names_a_live_terminal_without_a_record
    world(t6: shell("t6"))
    agents_write_record(terminal: "t6", session_id: CLAUDE_ID, transcript_age: 3 * 3600)
    agents_write_live_list({ "t6" => [ 4 * 3600, nil ], TERMINAL => [ 4 * 3600, nil ] }, refreshed_age: 3 * 3600)

    stdout, stderr, = agents_cli("restore")

    assert_match(/restored 1 agents/, stdout)
    assert_match(%r{skipped default/#{TERMINAL}: no agent record}, stderr)
  end

  def test_restore_names_live_terminals_of_a_core_without_records
    world(t6: shell("t6"))
    agents_write_live_list({ "t6" => [ 4 * 3600, nil ] }, refreshed_age: 3 * 3600)

    stdout, stderr, = agents_cli("restore")

    assert_match(/restored 0 agents/, stdout)
    assert_match(%r{skipped default/t6: no agent record}, stderr)
  end

  def test_restore_uses_the_window_and_warns_once_without_a_live_list
    world(t6: shell("t6"), t7: shell("t7"))
    agents_write_record(terminal: "t6", session_id: CLAUDE_ID)
    agents_write_record(terminal: "t7", session_id: CODEX_ID, kind: "codex")

    stdout, stderr, = agents_cli("restore")

    assert_match(/restored 2 agents/, stdout)
    assert_equal(1, stderr.scan("core default has no live list: using the 10-minute rule").size)
  end

  def test_restore_uses_the_window_when_the_live_list_is_stale
    world(TERMINAL => shell(TERMINAL))
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID, transcript_age: 120)
    agents_write_live_list({ "t7" => [ 5 * 3600, nil ] }, refreshed_age: 3 * 3600)

    stdout, stderr, = agents_cli("restore")

    assert_match(/restored 1 agents/, stdout)
    assert_match(/core default has no live list/, stderr)
  end

  def test_restore_uses_the_window_when_a_stale_live_list_got_a_new_run_refresh
    world(TERMINAL => shell(TERMINAL), t6: shell("t6"), t9: agent("t9", %w[claude], cwd: @cwd), ps: hook_chain)
    agents_write_record(terminal: TERMINAL, session_id: CODEX_ID, kind: "codex", transcript_age: 120)
    agents_write_record(terminal: "t6", session_id: FOUR_IDS["t6"], transcript_age: 3 * 3600)
    agents_write_live_list({ "t6" => [ 5 * 3600, nil ] }, refreshed_age: 3 * 3600)

    agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID), env: pane_env("t9"))
    stdout, stderr, = agents_cli("restore")

    assert_match(/restored 1 agents/, stdout)
    assert_match(/core default has no live list/, stderr)
    assert_equal([ TERMINAL ], agents_sends.map { |send| send[1] })
  end

  # --- refresh ---

  def test_refresh_adopts_a_claude_terminal_without_a_record
    adoption_world
    stdout, _stderr, status = agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID),
                                                              env: pane_env("t6").merge("CLAUDE_CONFIG_DIR" => adoption_home))

    assert_predicate(status, :success?)
    assert_empty(stdout)
    adopted = JSON.parse(File.read(agents_record_path("default", TERMINAL)))
    assert_equal([ "claude", ADOPTED_ID, @cwd ], adopted.values_at("kind", "session_id", "cwd"))
  end

  def test_restore_resumes_an_adopted_claude_agent
    adoption_world
    agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID),
                                    env: pane_env("t6").merge("CLAUDE_CONFIG_DIR" => adoption_home))
    agents_world_write("cores" => { "default" => core([ shell(TERMINAL), shell("t6") ], uptime_ms: 1) }, "ps" => [])

    agents_cli("restore")

    assert_includes(agents_sends, [ "default", TERMINAL, "cd #{@cwd} && claude --resume #{ADOPTED_ID}" ])
  end

  def test_refresh_keeps_an_existing_record
    adoption_world
    agents_write_record(terminal: TERMINAL, session_id: CODEX_ID, kind: "codex")
    before = File.read(agents_record_path("default", TERMINAL))

    agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID),
                                    env: pane_env("t6").merge("CLAUDE_CONFIG_DIR" => adoption_home))

    assert_equal(before, File.read(agents_record_path("default", TERMINAL)))
  end

  def test_refresh_records_a_codex_caller_without_a_record
    world(TERMINAL => agent(TERMINAL, %w[codex], cwd: @cwd, app: "codex"), ps: hook_chain("codex"))

    _stdout, _stderr, status = agents_cli("refresh", "codex", stdin: agents_session_payload(CODEX_ID), env: pane_env)

    assert_predicate(status, :success?)
    assert_equal([ "codex", CODEX_ID ], JSON.parse(File.read(agents_record_path("default", TERMINAL))).values_at("kind", "session_id"))
    assert_equal([ TERMINAL ], agents_live_list["streaks"].keys)
  end

  def test_refresh_replaces_a_record_naming_another_session_of_the_caller
    claude_pane
    agents_write_record(terminal: TERMINAL, session_id: CODEX_ID)

    agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID), env: pane_env)

    assert_equal(CLAUDE_ID, JSON.parse(File.read(agents_record_path("default", TERMINAL)))["session_id"])
  end

  def test_refresh_leaves_a_record_of_the_callers_own_session_alone
    claude_pane
    agents_write_record(terminal: TERMINAL, session_id: CLAUDE_ID)
    before = File.read(agents_record_path("default", TERMINAL))

    agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID), env: pane_env)

    assert_equal(before, File.read(agents_record_path("default", TERMINAL)))
    assert_empty(agents_calls.select { |call| call[0] == "ps" })
  end

  def test_refresh_survives_a_malformed_hc_answer
    agents_world_write("cores" => { "default" => core([ agent(TERMINAL, %w[claude], cwd: @cwd) ]).merge("ls_raw" => "garbage") },
                       "ps" => hook_chain)
    agents_write_live_list({ TERMINAL => [ 600, nil ] })
    before = File.read(File.join(agents_store, "default", ".live-list.json"))

    stdout, _stderr, status = agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID), env: pane_env)

    assert_predicate(status, :success?)
    assert_empty(stdout)
    assert_equal(1, File.readlines(File.join(agents_store, "recorder.log")).size)
    assert_equal(before, File.read(File.join(agents_store, "default", ".live-list.json")))
  end

  def test_refresh_still_self_records_when_hc_ls_fails
    agents_world_write("cores" => { "default" => core([ agent(TERMINAL, %w[codex], cwd: @cwd, app: "codex") ]).merge("ls_raw" => "garbage") },
                       "ps" => hook_chain("codex"))

    stdout, _stderr, status = agents_cli("refresh", "codex", stdin: agents_session_payload(CODEX_ID), env: pane_env)

    assert_predicate(status, :success?)
    assert_empty(stdout)
    assert_equal(CODEX_ID, JSON.parse(File.read(agents_record_path("default", TERMINAL)))["session_id"])
    assert_equal([ "refresh codex" ], File.readlines(File.join(agents_store, "recorder.log")).map { |line| line[/refresh codex/] })
  end

  def test_refresh_survives_a_malformed_payload
    claude_pane

    stdout, _stderr, status = agents_cli("refresh", "claude", stdin: "{not json", env: pane_env)

    assert_predicate(status, :success?)
    assert_empty(stdout)
    assert_path_exists(File.join(agents_store, "recorder.log"))
    assert_equal([ TERMINAL ], agents_live_list["streaks"].keys)
  end

  def test_record_and_refresh_survive_an_unreadable_stdin
    claude_pane

    %w[record refresh].each do |command|
      stdout, status = cli_reading_stdin_from(@agents_dir, command, "claude")

      assert_predicate(status, :success?, command)
      assert_empty(stdout, command)
    end
    assert_equal(2, File.readlines(File.join(agents_store, "recorder.log")).grep(/Is a directory/).size)
  end

  def test_refresh_calls_only_hc_ls_and_get
    claude_pane

    agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID), env: pane_env)

    assert_equal(%w[get ls], agents_calls.select { |call| call[0] == "hc" }.map { |call| call[2] }.uniq.sort)
  end

  def test_refresh_makes_no_hc_call_for_a_stopped_core
    claude_pane

    _stdout, _stderr, status = agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID),
                                                              env: pane_env.merge("HC_TERMINAL_SOCKET" => "/s/herdr-core/work/work.sock"))

    assert_predicate(status, :success?)
    assert_empty(agents_calls)
  end

  def test_refresh_skips_outside_herdr_app_and_claude_print_mode
    claude_pane

    agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID), env: pane_env.merge("HC_TERMINAL_ID" => nil))
    agents_cli("refresh", "claude", stdin: agents_session_payload(CLAUDE_ID), env: pane_env.merge("CLAUDE_CODE_ENTRYPOINT" => "sdk-cli"))

    assert_empty(agents_calls)
  end

  def test_rejects_bad_arguments_before_any_call
    [ [], %w[bogus], %w[record], %w[record gemini], %w[refresh], %w[refresh gemini], %w[restore now] ].each do |arguments|
      _stdout, stderr, status = agents_cli(*arguments)

      assert_equal(1, status.exitstatus, arguments.inspect)
      assert_match(/usage/, stderr)
    end
    assert_empty(agents_calls)
  end

  private

  # Sets the default core's terminals (an id => answer pair, or id: answer) and the ps table (ps:).
  def world(*pairs, ps: [], **named)
    answers = pairs.to_h.merge(named.transform_keys(&:to_s))
    agents_world_write("cores" => { "default" => core(answers.values) }, "ps" => ps)
  end

  def claude_pane(argv: %w[claude])
    world(TERMINAL => agent(TERMINAL, argv, cwd: @cwd), ps: hook_chain)
  end

  # t5 runs an untracked Claude (pid ADOPTED_PID); t6, the caller, has a record.
  def adoption_world
    world(TERMINAL => agent(TERMINAL, %w[claude], cwd: @cwd, pid: ADOPTED_PID), t6: agent("t6", %w[claude], cwd: @cwd),
          ps: hook_chain)
    agents_write_record(terminal: "t6", session_id: CLAUDE_ID)
  end

  def adoption_home
    agents_claude_home(pid: ADOPTED_PID, session_id: ADOPTED_ID)
  end

  def pane_env(terminal = TERMINAL)
    { "HC_TERMINAL_ID" => terminal, "HC_TERMINAL_SOCKET" => "/state/herdr-core/default/default.sock",
      "CLAUDE_CODE_ENTRYPOINT" => "cli" }
  end

  # [stdout, status] of a pane call whose stdin is path: a folder makes every read raise.
  def cli_reading_stdin_from(path, *arguments)
    stdout = IO.popen(agents_env(pane_env), [ RbConfig.ruby, AGENTS_CLI, *arguments ], in: path, err: File::NULL, &:read)
    [ stdout, $CHILD_STATUS ]
  end

  def record_claude(stdin: agents_session_payload(CLAUDE_ID), env: {})
    agents_cli("record", "claude", stdin: stdin, env: pane_env.merge(env))
  end
end
