#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "json"
require "tmpdir"
require_relative "herdr_app_harness"
require_relative "isolated_git"
%w[command_line machine panes].each { |name| require File.join(HerdrAppHarness::PANE_LIBRARY, name) }

# HerdrAppPane::Window called directly, with a FakeCommandLine over a two-core World. The own terminal is t20 of
# the personal core (space sp2) or of the work core (space work/sp3); see herdr_app_harness.rb.
class HerdrAppWindowTest < Minitest::Test
  include HerdrAppHarness::Fixtures

  def setup
    @main = Dir.mktmpdir("main")
    @work = Dir.mktmpdir("work")
    @change = Dir.mktmpdir("change")
    @world = work_world(cwd: @main, work_cwd: @work)
    @calls = []
  end

  def teardown
    FileUtils.rm_rf([ @main, @work, @change ])
  end

  def test_space_of_answers_hc_terminal_addresses_and_herdr_app_pane_addresses_in_the_default_core
    rows = window("default").space_of("t20")

    assert_equal(%w[t20 t11], rows.map { |row| row["terminal"] })
    assert_equal(%w[p20 p11], rows.map { |row| row["pane"] })
  end

  def test_space_of_answers_hc_terminal_addresses_and_herdr_app_pane_addresses_in_the_work_core
    rows = window("work").space_of("t20")

    assert_equal(%w[t20 t11], rows.map { |row| row["terminal"] })
    assert_equal(%w[work/p20 work/p11], rows.map { |row| row["pane"] })
  end

  def test_split_answers_an_hc_terminal_address_in_the_default_core
    assert_equal({ "pane" => "p61", "terminal" => "t61" }, window("default").split("p20", "right", [ "zsh" ], "/tmp"))
  end

  def test_split_answers_an_hc_terminal_address_in_the_work_core
    assert_equal({ "pane" => "work/p61", "terminal" => "t61" }, window("work").split("work/p20", "right", [ "zsh" ], "/tmp"))
  end

  def test_terminal_spawned_in_compares_the_spawn_folder_not_the_foreground_folder
    answer = HerdrAppPane::Terminal.new(terminal("t1", cwd: @main, foreground_cwd: @work))

    assert(answer.spawned_in?(File.realpath(@main)))
    refute(answer.spawned_in?(File.realpath(@work)))
    refute(HerdrAppPane::Terminal.new(nil).spawned_in?(File.realpath(@main)))
  end

  def test_terminal_live_reads_the_state
    assert(HerdrAppPane::Terminal.new(terminal("t1", cwd: @main)).live?)
    refute(HerdrAppPane::Terminal.new(terminal("t1", cwd: @main, state: "exited")).live?)
    refute(HerdrAppPane::Terminal.new(nil).live?)
  end

  def test_tab_of_answers_the_rows_of_the_own_tab
    @world["spaces"].first["tabs"] << tab("tb9", agent_row("t90", "p90"))

    assert_equal(%w[t20 t11], window("default").tab_of("t20").map { |row| row["terminal"] })
    assert_equal(%w[work/p20 work/p11], window("work").tab_of("t20").map { |row| row["pane"] })
  end

  def test_tab_of_answers_nothing_for_an_unlisted_tab
    @world["terminals"]["t20"] = [ terminal("t20", cwd: @main, space: "sp2", tab: "tb-gone") ]

    assert_empty(window("default").tab_of("t20"))
  end

  def test_started_at_reads_created_ms
    @world["terminals"]["t20"] = [ terminal("t20", cwd: @main, created_ms: 1_700_000_000_000) ]

    assert_equal(Time.at(1_700_000_000), window("default").started_at("t20"))
    assert_nil(window("default").started_at("t99"))
  end

  def test_neighbour_answers_the_left_pane
    @world["neighbours"] = { "p11" => { "left" => "p20" } }

    assert_equal("p20", window("default").neighbour("p11", "left"))
  end

  def test_neighbour_answers_nil_when_focus_did_not_move
    assert_nil(window("default").neighbour("p11", "left"))
  end

  def test_neighbour_focuses_the_own_pane_again
    @world["neighbours"] = { "p11" => { "left" => "p20" } }

    window("default").neighbour("p11", "left")

    assert_equal("p11", @world["focused_pane"])
  end

  def test_neighbour_focuses_the_own_pane_again_when_status_refuses
    world = @world
    world["neighbours"] = { "p11" => { "left" => "p20" } }
    line = HerdrAppHarness::FakeCommandLine.new(world, @calls)
    line.define_singleton_method(:json) do |*command|
      super(*command).tap { world["fail"] = { "herdr-app status" => "status refused" } if command[2] == "pane.go" }
    end
    window = HerdrAppPane::Window.new(line, machine: HerdrAppPane::Machine.new(nil))

    assert_raises(HerdrAppPane::Refusal) { window.neighbour("p11", "left") }
    assert_equal("p11", world["focused_pane"])
  end

  def test_space_at_finds_the_own_machines_space_by_spawn_folder
    add_change_space("sp5", "t50", "p50", folder: @change)

    space = window("default").space_at(@change)

    assert_equal("sp5", space["id"])
    assert_equal(%w[t50], space["terminals"].map { |row| row["terminal"] })
    assert_equal(%w[p50], space["terminals"].map { |row| row["pane"] })
  end

  def test_space_at_ignores_a_space_of_another_machine
    assert_nil(window("default").space_at(@work))
    assert_equal("work/sp3", window("work").space_at(@work)["id"])
  end

  def test_space_at_answers_nil_when_none
    assert_nil(window("default").space_at(@change))
  end

  def test_space_at_matches_the_spawn_folder_not_the_name
    other = Dir.mktmpdir("other")
    add_change_space("sp5", "t50", "p50", folder: @change, name: "fix-typo")
    add_change_space("sp6", "t60", "p60", folder: other, name: "fix-typo")

    assert_equal("sp5", window("default").space_at(@change)["id"])
    assert_equal("sp6", window("default").space_at(other)["id"])
  ensure
    FileUtils.rm_rf(other)
  end

  def test_open_space_answers_the_new_space
    space = window("default").open_space(request(@change), 1.0)

    assert_equal(%w[sp61], [ space["id"] ])
    assert_equal(%w[t61], space["terminals"].map { |row| row["terminal"] })
    assert_equal([ { "name" => "fix-typo", "folder" => @change, "argv" => [ "claude" ], "focus" => false } ],
                 @calls.select { |call| call.first(3) == %w[herdr-app do space.new] }.map { |call| JSON.parse(call[3]) })
  end

  def test_open_space_answers_nil_on_refusal
    @world["refuse_space_new"] = "space.new is not available"

    assert_nil(window("default").open_space(request(@change), 1.0))
  end

  def test_open_space_answers_nil_on_timeout
    @world["space_new_unlisted"] = true

    assert_nil(window("default").open_space(request(@change), 0.1))
  end

  def test_open_space_ignores_a_space_listed_before_space_new
    add_change_space("sp5", "t50", "p50", folder: @change)
    @world["space_new_unlisted"] = true

    assert_nil(window("default").open_space(request(@change), 0.1))
  end

  def test_show_sends_space_select
    window("default").show({ "id" => "sp2" })

    assert_equal("sp2", @world["selected_space"])
  end

  def test_close_space_waits_for_the_terminals
    add_change_space("sp5", "t50", "p50", folder: @change)
    window = window("default")

    assert(window.close_space(window.space_at(@change), 1.0))
    assert_nil(window.space_at(@change))
    assert_equal([ { "id" => "sp5", "confirmed" => true } ],
                 @calls.select { |call| call.first(3) == %w[herdr-app do space.close] }.map { |call| JSON.parse(call[3]) })
  end

  def test_close_space_answers_false_after_the_timeout
    add_change_space("sp5", "t50", "p50", folder: @change)
    @world["terminals_outlive_close"] = true
    window = window("default")

    refute(window.close_space(window.space_at(@change), 0.1))
  end

  def test_close_space_raises_when_the_close_is_refused
    add_change_space("sp5", "t50", "p50", folder: @change)
    @world["refuse_space_close"] = "space sp5 holds a running terminal"
    window = window("default")

    error = assert_raises(HerdrAppPane::Refusal) { window.close_space(window.space_at(@change), 0.1) }
    assert_match(/running terminal/, error.message)
  end

  def test_own_terminals_lists_every_terminal_of_the_own_machine_in_one_ls
    add_change_space("sp5", "t50", "p50", folder: @change)

    rows = window("default").own_terminals

    assert_equal(%w[t20 t11 t50], rows.map { |row| row["terminal"] })
    assert_equal(1, @calls.count { |call| call.first(2) == %w[herdr-app ls] })
  end

  private

  def request(folder)
    { "name" => "fix-typo", "folder" => folder, "argv" => [ "claude" ] }
  end

  # A personal space whose first terminal, an idle agent, was spawned in folder.
  def add_change_space(id, address, pane, folder:, name: id)
    @world["spaces"] << space(id, tab("tb#{id}", agent_row(address, pane)), name: name)
    @world["terminals"][address] = [ terminal(address, cwd: folder, status: agent, space: id, tab: "tb#{id}") ]
  end

  def window(core)
    line = HerdrAppHarness::FakeCommandLine.new(@world, @calls, core: core)
    HerdrAppPane::Window.new(line, machine: HerdrAppPane::Machine.new(core == "default" ? nil : core))
  end
end
