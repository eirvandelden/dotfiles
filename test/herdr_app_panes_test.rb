#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "shellwords"
require "tmpdir"
require_relative "herdr_app_harness"
require_relative "isolated_git"
%w[command_line machine panes].each { |name| require File.join(HerdrAppHarness::PANE_LIBRARY, name) }

# HerdrAppPane::Panes with a FakeCommandLine that answers from a HerdrAppHarness::World, in process: no test
# here starts herdr-app or hc. The coordinator is t10 in pane p10 of space sp1; see herdr_app_harness.rb.
module PanesTestSupport
  include HerdrAppHarness::Fixtures

  READY_VARIABLES = %w[HERDR_APP_READY_POLL HERDR_APP_READY_TIMEOUT HERDR_APP_SPACE_TIMEOUT HERDR_APP_SPACE_CLOSE_TIMEOUT
                       SHELL].freeze
  ROW = "some-change".freeze

  def setup
    @saved_env = ENV.to_h.slice(*READY_VARIABLES)
    ENV["HERDR_APP_READY_POLL"] = "0"
    ENV["HERDR_APP_READY_TIMEOUT"] = "1"
    ENV["HERDR_APP_SPACE_TIMEOUT"] = "0.2"
    ENV["HERDR_APP_SPACE_CLOSE_TIMEOUT"] = "0.2"
    @common_dir = Dir.mktmpdir("common-dir")
    @main = Dir.mktmpdir("main-checkout")
    @cwd = Dir.mktmpdir("worktree")
    @world = default_world(cwd: @main)
  end

  def teardown
    READY_VARIABLES.each { |name| ENV[name] = @saved_env[name] }
    FileUtils.rm_rf([ @common_dir, @main, @cwd ])
  end

  private

  # A Panes on the current @world. Every Panes of one test logs into the same calls.
  def panes(own: HerdrAppHarness::COORDINATOR, coordinator: nil, core: "default")
    HerdrAppPane::Panes.new(own: own, coordinator: coordinator, common_dir: @common_dir, window: window(core))
  end

  # A Window on the current @world, with the Machine of core ("default" is this computer).
  def window(core = "default")
    command_line = HerdrAppHarness::FakeCommandLine.new(@world, calls, core: core)
    HerdrAppPane::Window.new(command_line, machine: HerdrAppPane::Machine.new(core == "default" ? nil : core))
  end

  def calls
    @calls ||= []
  end

  def splits
    HerdrAppHarness.splits(calls, @world)
  end

  def closed_panes
    actions("pane.close").map { |request| request["pane"] }
  end

  def actions(name)
    calls.select { |call| call.first(3) == [ "herdr-app", "do", name ] }.map { |call| JSON.parse(call[3]) }
  end

  def listed_panes
    @world["spaces"].flat_map { |space| space["tabs"] }.flat_map { |tab| tab["terminals"] }.map { |row| row["pane"] }
  end

  # An agent in state status (nil: hc and herdr-app show no state), listed and known to hc.
  def add_agent(address, pane, status, app: "claude-code", cwd: @main)
    answer = terminal(address, cwd: cwd, status: status && agent(status, app: app))
    add_terminal(@world, agent_row(address, pane, status, app: app), answer)
  end

  def add_shell(address, pane, cwd: @main, foreground_cwd: cwd)
    add_terminal(@world, terminal_row(address, pane), terminal(address, cwd: cwd, foreground_cwd: foreground_cwd))
  end

  # Two spaces with the hc address sp0, one per machine (sp0 and work/sp0), each with the coordinator's address
  # t10 and an idle agent t20; the coordinator's hc labels name sp0.
  def list_space_id_on_two_machines
    personal = space("sp0", tab("tb0", agent_row("t10", "p10"), agent_row("t20", "p20")), name: "dotfiles")
    work = space("work/sp0", tab("tb9", agent_row("work/t10", "work/p90"), agent_row("work/t20", "work/p92")),
                 name: "api", machine: "work")
    @world["spaces"] = [ personal, work ]
    @world[HerdrAppHarness::FOCUS_KEY] = "p20"
    @world["terminals"]["t10"] = [ terminal("t10", cwd: @main, status: agent, space: "sp0", tab: "tb0") ]
  end

  # Two spaces on this computer with the same hc address sp0, each holding the coordinator t10 and an idle t20.
  def list_hc_address_twice_on_the_own_machine
    list_space_id_on_two_machines
    @world["spaces"].last.merge!("id" => "sp0", "machine" => nil)
  end

  # A change space sp7 on this computer: one tab, an agent in each of the given [terminal, pane, status] triples,
  # all spawned in folder (default: the worktree @cwd).
  def add_change_space(*triples, folder: @cwd, id: "sp7")
    rows = triples.map { |address, pane, status| agent_row(address, pane, status || "idle") }
    @world["spaces"] << space(id, tab("tb#{id}", *rows), name: ROW)
    triples.each do |address, _pane, status|
      @world["terminals"][address] = [ terminal(address, cwd: folder, status: agent(status || "idle"), space: id, tab: "tb#{id}") ]
    end
  end

  def selected_space
    @world["selected_space"]
  end

  def record_path(row = ROW)
    File.join(@common_dir, "herdr-app", "stage-panes-#{row}")
  end

  def write_record(*lines, row: ROW)
    FileUtils.mkdir_p(File.dirname(record_path(row)))
    File.write(record_path(row), lines.map { |line| "#{line}\n" }.join)
  end

  def record(row = ROW)
    File.exist?(record_path(row)) ? File.readlines(record_path(row), chomp: true) : []
  end
end

class HerdrAppPanesOpenTest < Minitest::Test
  include PanesTestSupport

  def test_open_raises_refusal_with_herdr_apps_reason
    @world["refuse_split"] = { "p10" => "pane p10 is zoomed" }

    error = assert_raises(HerdrAppPane::Refusal) { panes.open(@cwd, command: [ "claude" ]) }

    assert_match(/zoomed/, error.message)
  end

  def test_open_never_anchors_on_a_terminal_of_another_space
    work = space("sp0", tab("tb0", agent_row("t10", "p90"), terminal_row("t11", "p91")), name: "api", machine: "work")
    @world["spaces"].unshift(work)
    panes.open(@cwd, command: [ "claude" ], placement: :new_row)

    assert_equal(%w[p10], splits.map { |request| request["pane"] })
  end

  def test_open_refuses_an_hc_address_listed_twice_on_the_own_machine
    list_hc_address_twice_on_the_own_machine

    error = assert_raises(HerdrAppPane::Refusal) { panes.open(@cwd, command: [ "claude" ]) }

    assert_match(/sp0/, error.message)
    assert_empty(splits)
  end

  def test_open_from_a_default_terminal_ignores_a_work_space_with_the_same_hc_address
    list_space_id_on_two_machines

    panes.open(@cwd, command: [ "claude" ])

    assert_equal(%w[p10], splits.map { |request| request["pane"] })
  end

  def test_open_falls_back_to_the_first_pane_of_the_change_space_when_the_row_end_is_gone_or_refuses
    add_change_space(%w[t30 p30], %w[t31 p31])
    write_record("t29")
    panes.open(@cwd, command: [ "claude" ], row: ROW)
    assert_equal([ %w[p30 right] ], splits.map { |request| request.values_at("pane", "direction") })

    @world["refuse_split"] = { "p31" => "pane p31 is zoomed" }
    write_record("t31")
    calls.clear

    opened = panes.open(@cwd, command: [ "claude" ], row: ROW)

    assert_equal(%w[p31 p30], @world["split_anchors"].last(2))
    assert_equal("t62", opened)
  end

  def test_a_stage_splits_into_the_change_space_right_of_the_row
    add_change_space(%w[t30 p30], %w[t31 p31 working], %w[t32 p32 working])
    write_record("t31", "t32", "t33")

    opened = panes.open(@cwd, command: [ "claude" ], row: ROW)

    assert_equal("t61", opened)
    assert_equal([ %w[p32 right] ], splits.map { |request| request.values_at("pane", "direction") })
    assert_empty(actions("space.new"))
    assert_equal(%w[p10 p11], @world["spaces"].first["tabs"].flat_map { |tab| tab["terminals"] }.map { |row| row["pane"] })
    assert_equal("p11", @world[HerdrAppHarness::FOCUS_KEY])
    assert_equal("sp1", selected_space)
    assert_equal(%w[t31 t32 t33 t61], record)
  end

  def test_a_stage_makes_the_change_space_again_when_it_is_gone
    opened = panes.open(@cwd, command: [ "claude" ], row: ROW)

    assert_equal("t61", opened)
    request = actions("space.new").fetch(0)
    assert_equal([ ROW, @cwd, false ], request.values_at("name", "folder", "focus"))
    assert_equal("claude", request["argv"].last)
    assert_empty(splits)
    assert_equal(%w[t61], @world["spaces"].last["tabs"].flat_map { |tab| tab["terminals"] }.map { |row| row["terminal"] })
    assert_equal("sp1", selected_space)
    assert_equal("p11", @world[HerdrAppHarness::FOCUS_KEY])
  end

  def test_a_refused_space_new_falls_back_to_the_row_beside_the_coordinator
    @world["refuse_space_new"] = "space.new is not available"

    opened = nil
    _, stderr = capture_io { opened = panes.open(@cwd, command: [ "claude" ], row: ROW) }

    assert_equal("t61", opened)
    assert_match(/#{Regexp.escape(@cwd)}/, stderr)
    assert_equal([ %w[p10 right] ], splits.map { |request| request.values_at("pane", "direction") })
    assert_equal(%w[t61], record)
  end

  def test_an_unlisted_change_space_falls_back_and_names_the_worktree
    @world["space_new_unlisted"] = true

    opened = nil
    _, stderr = capture_io { opened = panes.open(@cwd, command: [ "claude" ], row: ROW) }

    assert_equal("t61", opened)
    assert_match(/#{Regexp.escape(@cwd)}/, stderr)
    assert_equal([ %w[p10 right] ], splits.map { |request| request.values_at("pane", "direction") })
  end

  def test_a_new_change_space_records_its_first_terminal_before_the_agent_wait
    @world["new_terminal"] = [ terminal("new", cwd: @cwd) ]
    seen = []
    recorded = -> { File.exist?(record_path) ? record : [] }
    watching = Class.new(HerdrAppPane::Window) do
      define_method(:await_agent) do |address, seconds|
        seen << recorded.call
        super(address, seconds)
      end
    end
    line = HerdrAppHarness::FakeCommandLine.new(@world, calls)
    subject = HerdrAppPane::Panes.new(own: "t10", coordinator: nil, common_dir: @common_dir, window: watching.new(line))

    assert_raises(HerdrAppPane::Refusal) { subject.open(@cwd, command: [ "claude" ], row: ROW) }

    assert_equal([ %w[t61] ], seen)
  end

  def test_open_without_a_row_splits_beside_the_coordinator_and_makes_no_space
    opened = panes.open(@cwd, command: [ "claude" ])

    assert_equal("t61", opened)
    assert_equal([ %w[p10 right] ], splits.map { |request| request.values_at("pane", "direction") })
    assert_empty(actions("space.new"))
  end

  def test_a_new_change_space_is_shown_and_focused_on_request
    panes.open(@cwd, command: [ "claude" ], row: ROW, placement: :new_row, focus: true)

    assert_equal([ { "id" => "sp61" } ], actions("space.select"))
    assert_equal([ { "pane" => "p61" } ], actions("pane.focus"))
    assert_equal("sp61", selected_space)
    assert_equal("p61", @world[HerdrAppHarness::FOCUS_KEY])
  end

  def test_open_in_portrait_opens_a_column_pane_down
    @world["layout"] = "portrait"

    panes.open(@cwd, command: [ "claude" ])

    assert_equal([ %w[p10 down] ], splits.map { |request| request.values_at("pane", "direction") })
  end

  def test_open_in_portrait_opens_a_row_stage_down_beside_its_last_pane
    @world["layout"] = "portrait"
    add_change_space(%w[t30 p30], %w[t31 p31 working], %w[t32 p32 working])
    write_record("t31", "t32")

    panes.open(@cwd, command: [ "claude" ], row: ROW)

    assert_equal([ %w[p32 down] ], splits.map { |request| request.values_at("pane", "direction") })
  end

  def test_open_in_portrait_opens_an_unlisted_pane_down
    @world["layout"] = "portrait"
    @world["new_terminal"] = [ terminal("new", cwd: @main) ]

    panes.open(@main, command: %w[gh dash], placement: :unlisted)

    assert_equal([ %w[p10 down] ], splits.map { |request| request.values_at("pane", "direction") })
  end

  def test_open_in_portrait_opens_a_new_row_and_a_worktree_terminal_down
    @world["layout"] = "portrait"
    @world["refuse_space_new"] = "space.new is not available"
    @world["new_terminal"] = [ terminal("new", cwd: @cwd) ]

    capture_io { panes.open(@cwd, placement: :worktree) }
    @world["new_terminal"] = [ terminal("new", cwd: @cwd, status: agent) ]
    panes.open(@cwd, command: [ "claude" ], placement: :new_row)

    assert_equal([ "down", "down" ], splits.map { |request| request["direction"] })
  end

  def test_open_in_another_layout_keeps_a_column_pane_right
    @world["layout"] = "landscape"

    panes.open(@cwd, command: [ "claude" ])

    assert_equal([ %w[p10 right] ], splits.map { |request| request.values_at("pane", "direction") })
  end

  def test_open_a_column_pane_asks_the_layout_once
    panes.open(@cwd, command: [ "claude" ])
    column_calls = calls.count { |call| call.first(2) == %w[herdr-app status] }
    @world["terminals"].delete("t61")
    calls.clear
    panes.open(@cwd, command: [ "claude" ], placement: :new_row)
    new_row_calls = calls.count { |call| call.first(2) == %w[herdr-app status] }

    assert_equal(new_row_calls + 1, column_calls)
  end

  def test_open_new_row_splits_down_from_the_coordinator
    add_agent("t21", "p21", "idle")

    panes.open(@cwd, command: [ "claude" ], placement: :new_row)

    assert_equal([ %w[p10 down] ], splits.map { |request| request.values_at("pane", "direction") })
  end

  def test_open_uses_herdr_app_coordinator_over_the_own_terminal
    panes(own: "t11", coordinator: "t10").open(@cwd, command: [ "claude" ])

    assert_equal([ "p10" ], splits.map { |request| request["pane"] })
  end

  def test_open_roots_the_command_in_cwd
    marker = File.join(@main, "ran")
    panes.open(@cwd, command: [ "pwd" ])
    panes.open(@cwd, command: [ "touch", marker ])
    first, second = splits.map { |request| request["argv"] }

    output, status = Open3.capture2(*first)
    assert(status.success?)
    assert_equal(File.realpath(@cwd), File.realpath(output.strip))

    FileUtils.rm_rf(@cwd)
    _, status = Open3.capture2e(*second)
    refute(status.success?, "the command ran without its folder")
    refute_path_exists(marker)
  end

  def test_worktree_open_makes_a_change_space_with_a_login_shell
    shell_log = File.join(@main, "shell.log")
    ENV["SHELL"] = shell_stub(shell_log)
    @world["new_terminal"] = [ terminal("new", cwd: @cwd) ]

    opened = panes.open(@cwd, placement: :worktree)

    assert_equal("t61", opened)
    assert_empty(splits)
    request = actions("space.new").fetch(0)
    assert_equal([ @cwd, false ], request.values_at("folder", "focus"))
    _, status = Open3.capture2({ "SHELL" => ENV.fetch("SHELL") }, *request["argv"])
    assert(status.success?)
    assert_equal([ "-l", File.realpath(@cwd) ], File.readlines(shell_log, chomp: true))
    assert_empty(actions("pane.close"))
    assert_equal("sp1", selected_space)
  end

  def test_worktree_open_does_nothing_when_the_space_exists
    add_change_space(%w[t30 p30])

    assert_nil(panes.open(@cwd, placement: :worktree))
    assert_empty(splits)
    assert_empty(actions("space.new"))
  end

  def test_shell_space_open_with_focus_shows_and_focuses_the_new_change_space
    @world["new_terminal"] = [ terminal("new", cwd: @cwd) ]

    assert_equal("t61", panes.open(@cwd, placement: :worktree, focus: true))
    assert_equal([ { "id" => "sp61" } ], actions("space.select"))
    assert_equal([ { "pane" => "p61" } ], actions("pane.focus"))
    assert_equal("sp61", selected_space)
    assert_equal("p61", @world[HerdrAppHarness::FOCUS_KEY])
  end

  def test_change_space_open_with_focus_shows_and_focuses_the_new_change_space
    @world["new_terminal"] = [ terminal("new", cwd: @cwd) ]

    assert_equal("t61", panes.open(@cwd, placement: :change_space, focus: true))
    assert_equal([ { "id" => "sp61" } ], actions("space.select"))
    assert_equal("p61", @world[HerdrAppHarness::FOCUS_KEY])
  end

  def test_shell_space_open_with_focus_shows_the_existing_change_space
    add_change_space(%w[t30 p30])

    %i[worktree change_space].each do |placement|
      assert_nil(panes.open(@cwd, placement: placement, focus: true), placement.to_s)
    end
    assert_equal([ { "id" => "sp7" }, { "id" => "sp7" } ], actions("space.select"))
    assert_equal("sp7", selected_space)
    assert_empty(actions("space.new"))
    assert_empty(splits)
  end

  def test_worktree_open_with_focus_focuses_the_shell_beside_the_coordinator_when_no_space_can_be_made
    @world["refuse_space_new"] = "space.new is not available"
    add_shell("t40", "p40", cwd: @cwd)

    capture_io { assert_nil(panes.open(@cwd, placement: :worktree, focus: true)) }

    assert_empty(splits)
    assert_equal([ { "pane" => "p40" } ], actions("pane.focus"))
    assert_equal("p40", @world[HerdrAppHarness::FOCUS_KEY])
  end

  def test_worktree_open_without_focus_keeps_focus_on_a_new_change_space
    @world["new_terminal"] = [ terminal("new", cwd: @cwd) ]

    panes.open(@cwd, placement: :worktree)

    assert_empty(actions("space.select"))
    assert_empty(actions("pane.focus"))
    assert_equal("sp1", selected_space)
    assert_equal("p11", @world[HerdrAppHarness::FOCUS_KEY])
  end

  def test_worktree_open_without_focus_sends_no_select_for_an_existing_change_space
    add_change_space(%w[t30 p30])

    assert_nil(panes.open(@cwd, placement: :worktree))
    assert_empty(actions("space.select"))
    assert_equal("sp1", selected_space)
  end

  def test_change_space_open_makes_a_change_space_with_a_login_shell
    shell_log = File.join(@main, "shell.log")
    ENV["SHELL"] = shell_stub(shell_log)
    @world["new_terminal"] = [ terminal("new", cwd: @cwd) ]

    opened = panes.open(@cwd, placement: :change_space)

    assert_equal("t61", opened)
    assert_empty(splits)
    request = actions("space.new").fetch(0)
    assert_equal([ @cwd, false ], request.values_at("folder", "focus"))
    _, status = Open3.capture2({ "SHELL" => ENV.fetch("SHELL") }, *request["argv"])
    assert(status.success?)
    assert_equal([ "-l", File.realpath(@cwd) ], File.readlines(shell_log, chomp: true))
  end

  def test_change_space_open_does_nothing_when_the_space_exists
    add_change_space(%w[t30 p30])

    assert_nil(panes.open(@cwd, placement: :change_space))
    assert_empty(splits)
    assert_empty(actions("space.new"))
  end

  def test_change_space_open_warns_and_opens_nothing_when_no_space_can_be_made
    @world["refuse_space_new"] = "space.new is not available"

    _, stderr = capture_io { assert_nil(panes.open(@cwd, placement: :change_space)) }

    assert_match(/made no space.*opening nothing.*late holds a login shell and the worktree sweep closes it/, stderr)
    refute_match(/duplicate/, stderr)
    assert_empty(splits)
  end

  def test_open_appends_started_column_and_new_row_panes_to_the_row_record
    first = panes.open(@cwd, command: [ "claude" ], row: ROW)
    second = panes.open(@cwd, command: [ "claude" ], row: ROW, placement: :new_row)

    assert_equal(%w[t61 t62], [ first, second ])
    assert_equal(%w[t61 t62], record)
  end

  def test_unlisted_and_worktree_opens_leave_the_row_record_unchanged
    write_record("t11")

    panes.open(@main, command: %w[gh dash], row: ROW, placement: :unlisted)
    panes.open(@cwd, row: ROW, placement: :worktree)

    assert_equal(1, splits.size)
    assert_equal(1, actions("space.new").size)
    assert_equal(%w[t11], record)
  end

  def test_unlisted_open_does_not_wait_for_an_agent
    @world["new_terminal"] = [ terminal("new", cwd: @main) ]

    opened = panes.open(@main, command: %w[gh dash], row: ROW, placement: :unlisted)

    assert_equal("t61", opened)
    assert_empty(closed_panes)
    assert_empty(calls.select { |call| call.first(3) == %w[hc get t61] })
  end

  def test_open_waits_until_hc_shows_an_agent
    shell = terminal("new", cwd: @cwd)
    @world["new_terminal"] = [ shell, shell, terminal("new", cwd: @cwd, status: agent("working")) ]

    opened = panes.open(@cwd, command: [ "claude" ])

    assert_equal("t61", opened)
    assert_operator(calls.count { |call| call.first(3) == %w[hc get t61] }, :>=, 3)
    assert_includes(listed_panes, "p61")
  end

  def test_failed_start_closes_the_pane_and_drops_its_record_line
    write_record("t11")
    @world["new_terminal"] = [ terminal("new", cwd: @cwd) ]

    assert_raises(HerdrAppPane::Refusal) { panes.open(@cwd, command: [ "claude" ], row: ROW) }

    assert_equal(%w[p61], closed_panes)
    refute_includes(listed_panes, "p61")
    assert_equal(%w[t11], record)
  end

  def test_open_with_focus_focuses_the_new_pane_once_its_agent_is_up
    panes.open(@cwd, command: [ "claude" ], placement: :new_row, focus: true)

    assert_equal([ { "pane" => "p10" }, { "pane" => "p11" }, { "pane" => "p61" } ], actions("pane.focus"))
    assert_equal("p61", @world[HerdrAppHarness::FOCUS_KEY])
  end

  def test_open_with_focus_restores_focus_when_the_agent_never_starts
    @world["new_terminal"] = [ terminal("new", cwd: @cwd) ]

    assert_raises(HerdrAppPane::Refusal) { panes.open(@cwd, command: [ "claude" ], placement: :new_row, focus: true) }

    assert_equal(%w[p61], closed_panes)
    assert_equal([ { "pane" => "p10" }, { "pane" => "p11" } ], actions("pane.focus"))
    assert_equal("p11", @world[HerdrAppHarness::FOCUS_KEY])
  end

  def test_open_with_focus_warns_when_the_focus_is_refused
    @world["refuse_focus"] = { "p61" => "pane p61 is busy" }

    opened = nil
    _, stderr = capture_io { opened = panes.open(@cwd, command: [ "claude" ], placement: :new_row, focus: true) }

    assert_equal("t61", opened)
    assert_match(/busy/, stderr)
    assert_empty(closed_panes)
    assert_includes(listed_panes, "p61")
  end

  def test_open_spawns_the_terminal_in_the_folder_so_splits_start_there
    opened = panes.open(@cwd, command: [ "claude" ], row: ROW, placement: :new_row)

    assert_equal([ @cwd ], actions("space.new").map { |request| request["folder"] })
    assert_equal(@cwd, @world.fetch("terminals").fetch(opened).first["cwd"])
  end

  def test_open_without_focus_makes_the_same_window_calls
    panes.open(@cwd, command: [ "claude" ], placement: :new_row)

    assert_equal([ "hc get t10", "herdr-app ls", "herdr-app status", "herdr-app status", "herdr-app do pane.focus",
                   "herdr-app do terminal.open", "herdr-app status", "herdr-app do pane.focus", "hc get t61" ], calls.map { |call| call.first(3).join(" ") })
  end

  def test_open_with_focus_refuses_an_unlisted_placement
    assert_raises(ArgumentError) { panes.open(@cwd, placement: :unlisted, focus: true) }

    assert_empty(calls)
  end

  def test_open_gives_focus_back_when_the_split_took_it
    panes.open(@cwd, command: [ "claude" ])

    assert_equal([ { "pane" => "p10" }, { "pane" => "p11" } ], actions("pane.focus"))
    assert_equal("p11", @world[HerdrAppHarness::FOCUS_KEY])
  end

  private

  # A login shell that records its arguments and the folder it started in.
  def shell_stub(log)
    path = File.join(@main, "login-shell")
    File.write(path, "#!/bin/sh\nprintf '%s\\n' \"$@\" > #{log.inspect}\npwd -P >> #{log.inspect}\n")
    FileUtils.chmod(0o755, path)
    path
  end
end

class HerdrAppPanesCloseTest < Minitest::Test
  include PanesTestSupport

  def setup
    super
    add_agent("t61", "p61", "working")
    add_agent("t62", "p62", "working")
  end

  def test_close_closes_the_pane_of_the_own_terminal
    panes(own: "t61").close

    assert_equal(%w[p61], closed_panes)
    assert_equal(%w[p10 p11 p62], listed_panes)
  end

  def test_close_closes_the_pane_of_a_given_terminal
    panes.close("t62")

    assert_equal(%w[p62], closed_panes)
    assert_equal(%w[p10 p11 p61], listed_panes)
  end
end

class HerdrAppPanesCloseIdleTest < Minitest::Test
  include PanesTestSupport

  def test_close_idle_warns_and_answers_0_when_herdr_app_fails
    write_record("t20")
    add_agent("t20", "p20", "idle")
    @world["fail"] = { "herdr-app ls" => "herdr-app: no window is running" }
    closed = nil

    _, stderr = capture_io { closed = panes.close_idle(ROW) }

    assert_equal(0, closed)
    assert_match(/no window is running/, stderr)
    assert_empty(closed_panes)
  end

  def test_close_idle_closes_idle_stage_panes_in_the_change_space
    add_change_space(%w[t30 p30], %w[t31 p31 idle], %w[t32 p32 done], %w[t33 p33 working], %w[t34 p34], %w[t35 p35])
    write_record("t30", "t31", "t32", "t33")
    File.write(File.join(@common_dir, "herdr-app", "plan-pane-#{ROW}"), "t30\n")

    assert_equal(2, panes(own: "t35", coordinator: "t30").close_idle(ROW))

    assert_equal(%w[p31 p32], closed_panes.sort)
    assert_includes(listed_panes, "p30")
    assert_includes(listed_panes, "p34")
    assert_includes(listed_panes, "p35")
  end

  def test_close_idle_leaves_working_blocked_and_unreadable_panes_open
    add_agent("t22", "p22", "working")
    add_agent("t23", "p23", "blocked", app: "codex")
    add_agent("t24", "p24", nil)
    add_terminal(@world, terminal_row("t25", "p25", status: "idle"), terminal("t25", cwd: @main))
    write_record("t22", "t23", "t24", "t25")

    assert_equal(0, panes.close_idle(ROW))
    assert_empty(closed_panes)
  end

  def test_close_idle_keeps_own_coordinator_and_plan_terminals
    add_agent("t12", "p12", "idle")
    add_agent("t20", "p20", "done")
    add_agent("t26", "p26", "idle")
    write_record("t26", "t10", "t12", "t20")
    File.write(File.join(@common_dir, "herdr-app", "plan-pane-#{ROW}"), "t26\n")

    assert_equal(1, panes(own: "t12", coordinator: "t10").close_idle(ROW))
    assert_equal(%w[p20], closed_panes)
  end

  def test_close_idle_closes_idle_and_done_agents
    add_agent("t20", "p20", "idle")
    add_agent("t21", "p21", "done", app: "codex")
    add_agent("t22", "p22", "working")
    write_record("t20", "t21", "t22")

    assert_equal(2, panes.close_idle(ROW))
    assert_equal(%w[p20 p21], closed_panes.sort)
    assert_includes(listed_panes, "p22")
  end

  def test_close_idle_deletes_the_record
    add_agent("t20", "p20", "idle")
    write_record("t20")

    panes.close_idle(ROW)

    refute_path_exists(record_path)
  end
end

class HerdrAppPanesCloseAtTest < Minitest::Test
  include PanesTestSupport

  def test_close_at_leaves_agent_panes_open
    add_agent("t14", "p14", "idle", cwd: @cwd)
    add_agent("t15", "p15", "done", app: "codex", cwd: @cwd)

    assert_equal(0, panes.close_at(@cwd))
    assert_empty(closed_panes)
  end

  def test_close_at_compares_real_paths
    link = File.join(@main, "link-to-worktree")
    File.symlink(@cwd, link)
    add_shell("t12", "p12", cwd: @main, foreground_cwd: File.realpath(@cwd))
    add_shell("t13", "p13", cwd: link, foreground_cwd: nil)

    assert_equal(2, panes.close_at(link))
    assert_equal(%w[p12 p13], closed_panes.sort)
  end

  def test_close_at_closes_shells_at_cwd_only
    add_shell("t12", "p12", cwd: @main, foreground_cwd: @cwd)
    add_shell("t13", "p13", cwd: @cwd, foreground_cwd: @main)

    assert_equal(1, panes.close_at(@cwd))
    assert_equal(%w[p12], closed_panes)
  end

  def test_close_at_closes_the_change_space_and_waits_for_its_terminals
    add_change_space(%w[t30 p30], %w[t31 p31])

    assert_equal(2, panes.close_at(@cwd))

    assert_equal([ { "id" => "sp7", "confirmed" => true } ], actions("space.close"))
    assert_empty(closed_panes)
    assert_equal(%w[sp1], @world["spaces"].map { |space| space["id"] })
  end

  def test_close_at_refuses_when_the_terminals_outlive_the_timeout
    add_change_space(%w[t30 p30])
    @world["terminals_outlive_close"] = true

    error = assert_raises(HerdrAppPane::Refusal) { panes.close_at(@cwd) }

    assert_match(/#{Regexp.escape(@cwd)}/, error.message)
  end

  def test_close_at_refuses_when_the_close_is_refused
    add_change_space(%w[t30 p30])
    @world["refuse_space_close"] = "space sp7 holds a running terminal"

    error = assert_raises(HerdrAppPane::Refusal) { panes.close_at(@cwd) }

    assert_match(/running terminal/, error.message)
  end

  def test_close_at_keeps_a_space_that_holds_the_coordinator
    add_change_space(%w[t30 p30], %w[t31 p31])

    error = assert_raises(HerdrAppPane::Refusal) { panes(own: "t31", coordinator: "t30").close_at(@cwd) }

    assert_match(/#{Regexp.escape(@cwd)}/, error.message)
    assert_empty(actions("space.close"))
    assert_equal(%w[sp1 sp7], @world["spaces"].map { |space| space["id"] })
  end

  def test_close_at_keeps_a_space_that_holds_the_own_terminal
    add_change_space(%w[t30 p30], %w[t31 p31])

    assert_raises(HerdrAppPane::Refusal) { panes(own: "t31").close_at(@cwd) }

    assert_empty(actions("space.close"))
  end

  def test_close_at_keeps_a_space_with_a_working_agent
    add_change_space(%w[t30 p30 working], %w[t31 p31])

    error = assert_raises(HerdrAppPane::Refusal) { panes(own: "t31").close_at(@cwd, including_own: true) }

    assert_match(/working agent/, error.message)
    assert_empty(actions("space.close"))
  end

  def test_close_at_including_own_closes_a_space_that_holds_the_own_terminal
    add_change_space(%w[t30 p30], %w[t31 p31])

    assert_equal(2, panes(own: "t31").close_at(@cwd, including_own: true))

    assert_equal([ { "id" => "sp7", "confirmed" => true } ], actions("space.close"))
  end

  def test_close_at_including_own_ignores_the_own_working_agent
    add_change_space(%w[t30 p30], %w[t31 p31 working])

    assert_equal(2, panes(own: "t31").close_at(@cwd, including_own: true))
  end

  def test_close_at_including_own_keeps_a_space_that_holds_another_coordinator
    add_change_space(%w[t30 p30], %w[t31 p31])

    error = assert_raises(HerdrAppPane::Refusal) { panes(own: "t31", coordinator: "t30").close_at(@cwd, including_own: true) }

    assert_match(/coordinator/, error.message)
    assert_empty(actions("space.close"))
  end
end

# Panes from a terminal of the work core: work_world lists the work space as work/sp3 with work/ ids, and hc
# knows its terminals by their bare hc addresses. The coordinator is the work agent t20.
class HerdrAppPanesWorkCoreTest < Minitest::Test
  include PanesTestSupport

  def setup
    super
    @world = work_world(cwd: @main, work_cwd: @cwd)
  end

  def test_open_from_a_work_terminal_anchors_on_the_coordinators_work_pane
    opened = work_panes.open(@cwd, command: [ "claude" ])

    assert_equal("t61", opened)
    assert_equal([ %w[work/p20 right] ], splits.map { |request| request.values_at("pane", "direction") })
    assert_hc_addresses
  end

  def test_open_from_a_work_terminal_places_a_column_right_of_the_rows_last_live_pane
    write_record("t11")

    work_panes.open(@cwd, command: [ "claude" ], row: ROW)

    assert_equal(%w[work/p11], splits.map { |request| request["pane"] })
  end

  def test_open_from_a_work_terminal_records_and_awaits_the_hc_address
    work_panes.open(@cwd, command: [ "claude" ], row: ROW)

    assert_equal(%w[t61], record)
    assert_hc_addresses
  end

  def test_close_from_a_work_terminal_closes_its_own_pane
    work_panes.close

    assert_equal(%w[work/p20], closed_panes)
    assert_hc_addresses
  end

  def test_close_from_a_work_terminal_makes_the_same_calls_as_from_a_default_one
    work_panes.close
    work = calls.dup
    calls.clear
    @world = default_world(cwd: @main)
    panes.close

    assert_equal(call_names(work), call_names(calls))
    assert_equal(%w[hc herdr-app herdr-app], calls.map(&:first))
  end

  def test_close_idle_from_a_work_terminal_closes_idle_work_panes_and_keeps_the_own_and_coordinator
    add_work_agent("t61", "idle")
    write_record("t20", "t61", "t11")
    closed = nil

    capture_io { closed = work_panes.close_idle(ROW) }

    assert_equal(1, closed)
    assert_equal(%w[work/p61], closed_panes)
  end

  def test_close_at_from_a_work_terminal_closes_work_shells_at_cwd_only
    @world["terminals"]["work/t20"] = [ terminal("t20", cwd: @main, status: agent("done"), space: "sp3", tab: "tb3") ]
    @world["terminals"]["work/t30"] = [ terminal("t30", cwd: @main, status: agent, space: "sp2", tab: "tb2") ]

    closed = work_panes.close_at(@cwd)

    assert_equal(1, closed)
    assert_equal(%w[work/p11], closed_panes)
  end

  private

  def call_names(list)
    list.map { |call| call[1] == "do" ? call.first(3) : call.first(2) }
  end

  def work_panes
    panes(own: "t20", core: "work")
  end

  def add_work_agent(address, status)
    add_terminal(@world, agent_row("work/#{address}", "work/p#{address[1..]}", status),
                 terminal(address, cwd: @cwd, status: agent(status), space: "sp3", tab: "tb3"), space: "work/sp3")
  end

  def assert_hc_addresses
    calls.select { |call| call.first == "hc" }.each { |call| refute_includes(call.join(" "), "/", call.inspect) }
  end
end

# CommandLine runs stub executables; HERDR_APP_BIN and HC_BIN name them, and the stub folder comes first on
# PATH, so a fallback to PATH finds a stub too, never the real herdr-app or hc.
class HerdrAppCommandLineTest < Minitest::Test
  SAVED = %w[HERDR_APP_BIN HC_BIN PATH].freeze

  def setup
    @saved_env = ENV.to_h.slice(*SAVED)
    @bin = Dir.mktmpdir("command-line-stubs")
    ENV["PATH"] = "#{@bin}:#{ENV.fetch('PATH')}"
    ENV["HERDR_APP_BIN"] = stub("herdr-app", stdout: '{"from":"path"}')
    ENV["HC_BIN"] = stub("hc", stdout: '{"from":"path"}')
  end

  def teardown
    SAVED.each { |name| ENV[name] = @saved_env[name] }
    FileUtils.rm_rf(@bin)
  end

  def test_json_raises_refusal_on_a_failure_an_error_answer_and_unparsable_output
    {
      { stderr: "herdr-app: no window is running", exit: 1 } => /no window is running/,
      { stdout: '{"error":"no pane \"p9\""}', exit: 1 } => /no pane "p9"/,
      { stdout: '{"error":"pane p9 is zoomed"}' } => /zoomed/,
      { stdout: "not json at all" } => /JSON/i
    }.each_with_index do |(answer, reason), index|
      ENV["HERDR_APP_BIN"] = stub("app-#{index}", **answer)

      error = assert_raises(HerdrAppPane::Refusal) { HerdrAppPane::CommandLine.new.json("herdr-app", "ls") }

      assert_match(reason, error.message)
    end
  end

  def test_json_answers_parsed_json
    ENV["HERDR_APP_BIN"] = stub("app", stdout: JSON.generate(spaces: []))

    assert_equal({ "spaces" => [] }, HerdrAppPane::CommandLine.new.json("herdr-app", "ls"))
  end

  def test_json_honours_herdr_app_bin_and_hc_bin
    ENV["HERDR_APP_BIN"] = echo_stub("elsewhere-app", "app")
    ENV["HC_BIN"] = echo_stub("elsewhere-hc", "hc")
    command_line = HerdrAppPane::CommandLine.new

    assert_equal({ "from" => "app", "argv" => %w[ls] }, command_line.json("herdr-app", "ls"))
    assert_equal({ "from" => "hc", "argv" => %w[get t10 --json] }, command_line.json("hc", "get", "t10", "--json"))
  end

  private

  def stub(name, stdout: "", stderr: "", exit: 0)
    path = File.join(@bin, name)
    File.write(path, "#!/bin/sh\nprintf '%s' #{stdout.shellescape}\nprintf '%s' #{stderr.shellescape} >&2\nexit #{exit}\n")
    FileUtils.chmod(0o755, path)
    path
  end

  # Answers its own label and arguments.
  def echo_stub(name, label)
    path = File.join(@bin, name)
    File.write(path, "#!/usr/bin/env -S ruby --disable-gems\nrequire \"json\"\nputs JSON.generate(from: #{label.inspect}, argv: ARGV)\n")
    FileUtils.chmod(0o755, path)
    path
  end
end

# Among the pipeline files, only panes.rb sends `herdr-app ls` or `herdr-app do`, so a change in herdr-app's
# answers touches one file.
class HerdrAppCommandOwnerTest < Minitest::Test
  ROOT = HerdrAppHarness::REPO_ROOT
  PANES = File.join(HerdrAppHarness::PANE_LIBRARY, "panes.rb")
  SENDS = /herdr-app"?,?\s+"?(ls|do)\b/

  def test_only_panes_rb_sends_herdr_app_commands
    assert_match(SENDS, File.read(PANES))

    senders = pipeline_files.reject { |path| path == PANES }.select { |path| File.read(path).match?(SENDS) }

    assert_empty(senders.map { |path| path.delete_prefix("#{ROOT}/") })
  end

  private

  def pipeline_files
    patterns = %w[
      herdr-app/.config/herdr-app/scripts/*.sh herdr-app/.local/bin/herdr-app-pane herdr-app/.local/share/herdr-app-pane/*.rb
      agents/.agents/bin/hand-off-plan agents/.agents/bin/start-review agents/.agents/bin/open-pr-dash
      agents/.agents/skills/deliver/scripts/deliver git/.config/git/worktree-tools/worktree-pane
      git/.config/git/worktree-tools/lib/common.rb
    ]
    patterns.flat_map { |pattern| Dir.glob(File.join(ROOT, pattern)) }
  end
end
