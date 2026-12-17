require "fileutils"
require "json"
require "tmpdir"

# Stubs and fixtures for the tests of herdr-app as a pane backend. No test that uses this file reaches
# the real herdr-app or hc: stub `herdr-app`, `hc` and `herdr-app-pane` executables come first on PATH, and
# HERDR_APP_BIN, HC_BIN and HERDR_APP_PANE name them. HC_TERMINAL_ID is set only in the child
# environment herdr_app_env builds.
#
# One World holds the state of a herdr-app window: its spaces, the focused pane, the `hc get` answer of
# each terminal. The stub executables load it from <dir>/world.json, answer, and write it back; an in-process
# FakeCommandLine answers from the same World. Every call lands in <dir>/calls.log as a JSON array,
# the tool first: ["herdr-app", "do", "pane.split", "{...}"], ["hc", "get", "t10", "--json"].
#
# Every JSON shape the tests rely on lives in this file, copied from probe.md (herdr-app 0.1.15):
# - `herdr-app ls` → {"spaces":[{"id","name","machine","tabs":[{"id","terminals":[{"terminal","pane","name",
#   "status","app","sub_agents"}]}]}]}; status is idle, done, working, blocked or null; app claude-code, codex or null.
# - `herdr-app status` → {FOCUS_KEY => pane}.
# - `herdr-app do pane.split '{"pane","direction","argv"}'` → {"pane","terminal"}, and it moves focus to the new pane.
# - `herdr-app do pane.go '{"direction"}'` → {"ok":true}; focus moves to world["neighbours"][focused][direction], if any.
# - `herdr-app do pane.close '{"pane"}'` → {"ok":true}; `pane.focus '{"pane"}'` → {"ok":true}.
# - A refusal → {"error":"..."} on stdout, exit 1.
# - `herdr-app do tab.new '{"space","folder","name","argv","focus"}'` → {"pane","terminal"}, confirmed live on
#   2026-11-19 in the default core and in a work core; `focus: false` leaves focus where it was.
# - `herdr-app do space.new '{"name","folder","argv","focus"}'` → {"ok":true}, no space id; the space lists with one
#   terminal spawned in folder. world["refuse_space_new"] (a message) refuses it; world["space_new_unlisted"] accepts
#   it and lists nothing. `space.select '{"id"}'` sets world["selected_space"]. `space.close '{"id","confirmed"}'`
#   removes the space and exits its terminals; world["refuse_space_close"] refuses it, world["terminals_outlive_close"]
#   removes the space but leaves its terminals live.
# - Address rule: `herdr-app ls` and `do` use herdr-app addresses, which carry a `<machine>/` prefix outside the
#   default core (`work/t25`); `hc` uses the bare hc address (`t25`) of its own core. The World keeps hc answers
#   under the herdr-app address and looks them up under `<HC_SESSION>/<address>` outside `default`.
# - `hc get <t> --json` → {"address","cwd","state","exit_code","foreground":{"cwd","argv"},"status","labels"};
#   cwd is the spawn folder, foreground.cwd the real one; status is {"app","state"} or null; labels name
#   the herdr.space and herdr.tab ids. A claude that fails to start leaves a live shell with status null.
module HerdrAppHarness
  REPO_ROOT = File.realpath("..", __dir__)
  PANE_CLI = File.join(REPO_ROOT, "herdr-app/.local/bin/herdr-app-pane")
  PANE_LIBRARY = File.join(REPO_ROOT, "herdr-app/.local/share/herdr-app-pane")
  SCRIPTS = File.join(REPO_ROOT, "herdr-app/.config/herdr-app/scripts")
  # The variables a herdr-app terminal carries. Every test that runs a pipeline script clears them, so
  # a run inside herdr-app drives no pane of the real window.
  CLEARED_ENV = %w[HC_TERMINAL_ID HC_TERMINAL_SOCKET HC_SESSION HC_SCOPE HERDR_APP_COORDINATOR HERDR_APP_HOME]
                .to_h { |name| [ name, nil ] }.freeze
  FOCUS_KEY = "focused_pane".freeze

  # The terminal.open calls among calls, as pane.split requests: the anchor the World recorded, in order.
  def self.splits(calls, world)
    opens = calls.select { |call| call.first(3) == [ "herdr-app", "do", "terminal.open" ] }.map { |call| JSON.parse(call[3]) }
    opens.zip(world.fetch("split_anchors", [])).map do |request, anchor|
      request.merge("pane" => anchor, "direction" => request["place"])
    end
  end
  SPACE = "sp1".freeze
  TAB = "tb1".freeze
  COORDINATOR = "t10".freeze
  COORDINATOR_PANE = "p10".freeze
  FIRST_NEW_ID = 61

  # Builders for the JSON shapes above.
  module Fixtures
    module_function

    def terminal_row(terminal, pane, status: nil, app: nil)
      { "terminal" => terminal, "pane" => pane, "name" => app || "zsh", "status" => status, "app" => app,
        "sub_agents" => [] }
    end

    def agent_row(terminal, pane, status = "idle", app: "claude-code")
      terminal_row(terminal, pane, status: status, app: app)
    end

    def tab(id, *terminals)
      { "id" => id, "terminals" => terminals }
    end

    def space(id, *tabs, name: id, machine: nil)
      { "id" => id, "name" => name, "machine" => machine, "tabs" => tabs }
    end

    # One `hc get` answer. foreground_cwd defaults to cwd; pass nil for a terminal hc shows no foreground cwd for.
    def terminal(address, cwd:, foreground_cwd: cwd, status: nil, state: "live", space: SPACE, tab: TAB, created_ms: 0)
      { "address" => address, "created_ms" => created_ms, "cwd" => cwd, "state" => state, "exit_code" => nil,
        "foreground" => { "cwd" => foreground_cwd, "argv" => [ status ? status["app"] : "zsh" ] },
        "status" => status, "labels" => { "herdr.space" => space, "herdr.tab" => tab } }
    end

    def agent(state = "idle", app: "claude-code")
      { "app" => app, "state" => state }
    end

    # One personal space with the coordinator t10 (an idle claude, pane p10) and a shell t11 (pane p11), both
    # rooted in cwd. p11 has focus. A new terminal answers a working claude, as a started worker does.
    def default_world(cwd:)
      {
        "spaces" => [ space(SPACE, tab(TAB, agent_row(COORDINATOR, COORDINATOR_PANE), terminal_row("t11", "p11")),
                            name: "dotfiles") ],
        FOCUS_KEY => "p11",
        "terminals" => { COORDINATOR => [ terminal(COORDINATOR, cwd: cwd, status: agent) ],
                         "t11" => [ terminal("t11", cwd: cwd) ] },
        "new_terminal" => [ terminal("new", cwd: cwd, status: agent("working")) ],
        "selected_space" => SPACE, "split_takes_focus" => true, "refuse_split" => {}, "fail" => {}, "next_id" => FIRST_NEW_ID
      }
    end

    # Two cores that reuse the hc addresses t20 and t11. Personal space sp2 (machine nil): idle agent t20, shell t11,
    # in cwd. Work space work/sp3 (machine work): done agent work/t20, shell work/t11, in work_cwd; its hc answers
    # label it sp3. A decoy work space work/sp2 holds work/t30. The personal shell p11 has focus.
    def work_world(cwd:, work_cwd:)
      personal = space("sp2", tab("tb2", agent_row("t20", "p20"), terminal_row("t11", "p11")), name: "dotfiles")
      work = space("work/sp3", tab("work/tb3", agent_row("work/t20", "work/p20", "done"),
                                   terminal_row("work/t11", "work/p11")), name: "api", machine: "work")
      decoy = space("work/sp2", tab("work/tb2", agent_row("work/t30", "work/p30")), name: "decoy", machine: "work")
      default_world(cwd: cwd).merge(
        "spaces" => [ personal, work, decoy ], FOCUS_KEY => "p11",
        "terminals" => work_terminals(cwd, work_cwd)
      )
    end

    def work_terminals(cwd, work_cwd)
      { "t20" => [ terminal("t20", cwd: cwd, status: agent, space: "sp2", tab: "tb2") ],
        "t11" => [ terminal("t11", cwd: cwd, space: "sp2", tab: "tb2") ],
        "work/t20" => [ terminal("t20", cwd: work_cwd, status: agent("done"), space: "sp3", tab: "tb3") ],
        "work/t11" => [ terminal("t11", cwd: work_cwd, space: "sp3", tab: "tb3") ],
        "work/t30" => [ terminal("t30", cwd: work_cwd, status: agent, space: "sp2", tab: "tb2") ] }
    end

    # Adds a terminal to the first tab of the space and gives hc an answer for it.
    def add_terminal(world, row, answer, space: SPACE)
      world["spaces"].find { |candidate| candidate["id"] == space }["tabs"].first["terminals"] << row
      world["terminals"][row["terminal"]] = [ answer ]
      world
    end
  end

  # The state of one herdr-app window and the answers it gives. A failure set under world["fail"]["herdr-app ls"]
  # (or "herdr-app do", "hc get", ...) makes that command print the message on stderr and exit 1. A pane listed
  # in world["refuse_split"] refuses a split with its message, one in world["refuse_focus"] a focus. A terminal's hc answers play in order; the last repeats.
  class World
    attr_reader :state

    # core: the HC_SESSION of the caller's terminal; hc answers only for terminals of that core.
    def initialize(state, core: "default")
      @state = state
      @core = core
    end

    # [stdout, stderr, exit status]
    def answer(tool, arguments)
      failure = state.fetch("fail", {}).values_at(*failure_keys(tool, arguments)).compact.first
      return [ "", "#{failure}\n", 1 ] if failure

      tool == "hc" ? hc(arguments) : herdr_app(arguments)
    end

    private

    def failure_keys(tool, arguments)
      [ "#{tool} #{arguments.first(2).join(' ')}", "#{tool} #{arguments.first}" ]
    end

    def hc(arguments)
      case arguments.first
      when "get" then terminal_answer(arguments[1])
      when "send" then [ "", "", 0 ]
      else [ "", "hc: unknown command #{arguments.first}\n", 2 ]
      end
    end

    def terminal_answer(address)
      key = @core == "default" ? address : "#{@core}/#{address}"
      answers = state["terminals"][key]
      return [ "", "hc: no terminal #{address}\n", 1 ] unless answers

      state["terminals"][key] = answers.drop(1) if answers.size > 1
      [ JSON.generate(answers.first), "", 0 ]
    end

    def herdr_app(arguments)
      case arguments.first
      when "ls" then ok("spaces" => state["spaces"])
      when "status" then ok(FOCUS_KEY => state[FOCUS_KEY])
      when "do" then action(arguments[1], JSON.parse(arguments[2].to_s))
      else error("unknown command #{arguments.first}")
      end
    rescue JSON::ParserError
      error("bad arguments for #{arguments[1]}")
    end

    def action(name, request)
      case name
      when "pane.split" then split(request)
      when "terminal.open" then open_terminal(request)
      when "pane.close" then close(request["pane"])
      when "pane.focus" then focus(request["pane"])
      when "pane.go" then go(request["direction"])
      when "tab.new" then tab_new(request)
      when "space.new" then space_new(request)
      when "space.select" then space_select(request)
      when "space.close" then space_close(request)
      else error("unknown action #{name}")
      end
    end

    # terminal.open splits the focused pane, like pane.split of that pane, and spawns the terminal in its folder.
    def open_terminal(request)
      split(request.merge("pane" => state[FOCUS_KEY], "direction" => request["place"]))
    end

    def split(request)
      anchor = request["pane"]
      state["split_anchors"] = state.fetch("split_anchors", []) + [ anchor ]
      refusal = state.fetch("refuse_split", {})[anchor]
      return error(refusal) if refusal

      space, tab = locate(anchor)
      return error("no pane \"#{anchor}\"") unless tab

      pane, terminal = take_ids(space)
      tab["terminals"] << Fixtures.terminal_row(terminal, pane)
      state["terminals"][terminal] = new_answers(space, tab, terminal, folder: request["folder"])
      state[FOCUS_KEY] = pane if state["split_takes_focus"]
      ok("pane" => pane, "terminal" => terminal)
    end

    def tab_new(request)
      space = state["spaces"].find { |candidate| candidate["id"] == request["space"] }
      return error("no space \"#{request['space']}\"") unless space

      pane, terminal = take_ids(space)
      tab = { "id" => "#{prefix(space)}tb#{pane.split('/').last}", "terminals" => [ Fixtures.terminal_row(terminal, pane) ] }
      space["tabs"] << tab
      state["terminals"][terminal] = new_answers(space, tab, terminal, folder: request["folder"])
      state[FOCUS_KEY] = pane unless request["focus"] == false
      return ok("pane" => pane) if state["tab_new_without_terminal"]

      ok("pane" => pane, "terminal" => terminal)
    end

    def space_new(request)
      refusal = state["refuse_space_new"]
      return error(refusal) if refusal
      return ok("ok" => true) if state["space_new_unlisted"]

      machine = @core == "default" ? nil : @core
      space = Fixtures.space("#{machine ? "#{machine}/" : ''}sp#{state['next_id']}", name: request["name"], machine: machine)
      pane, terminal = take_ids(space)
      tab = { "id" => "#{prefix(space)}tb#{pane.split('/').last}", "terminals" => [ Fixtures.terminal_row(terminal, pane) ] }
      space["tabs"] << tab
      state["spaces"] << space
      state["terminals"][terminal] = new_answers(space, tab, terminal, folder: request["folder"])
      state["selected_space"] = space["id"] unless request["focus"] == false
      ok("ok" => true)
    end

    def space_select(request)
      return error("no space \"#{request['id']}\"") unless state["spaces"].any? { |space| space["id"] == request["id"] }

      state["selected_space"] = request["id"]
      ok("ok" => true)
    end

    def space_close(request)
      refusal = state["refuse_space_close"]
      return error(refusal) if refusal

      space = state["spaces"].find { |candidate| candidate["id"] == request["id"] }
      return error("no space \"#{request['id']}\"") unless space

      exit_terminals(space) unless state["terminals_outlive_close"]
      state["spaces"].delete(space)
      ok("ok" => true)
    end

    def exit_terminals(space)
      space["tabs"].flat_map { |tab| tab["terminals"] }.each do |row|
        state["terminals"][row["terminal"]] = state["terminals"].fetch(row["terminal"], []).map { |answer| answer.merge("state" => "exited") }
      end
    end

    def new_answers(space, tab, terminal, folder: nil)
      labels = { "herdr.space" => hc_address(space["id"]), "herdr.tab" => hc_address(tab["id"]) }
      state["new_terminal"].map do |answer|
        moved = folder ? answer.merge("cwd" => folder, "foreground" => answer["foreground"].merge("cwd" => folder)) : answer
        moved.merge("address" => hc_address(terminal), "labels" => labels)
      end
    end

    def prefix(space)
      space["machine"] ? "#{space['machine']}/" : ""
    end

    def hc_address(id)
      id.split("/").last
    end

    def take_ids(space)
      number = state["next_id"]
      state["next_id"] = number + 1
      [ "#{prefix(space)}p#{number}", "#{prefix(space)}t#{number}" ]
    end

    def close(pane)
      _space, tab = locate(pane)
      return error("no pane \"#{pane}\"") unless tab

      tab["terminals"].reject! { |row| row["pane"] == pane }
      ok("ok" => true)
    end

    def focus(pane)
      refusal = state.fetch("refuse_focus", {})[pane]
      return error(refusal) if refusal

      return error("no pane \"#{pane}\"") unless locate(pane).last

      state[FOCUS_KEY] = pane
      ok("ok" => true)
    end

    # pane.go moves focus from the focused pane to its neighbour in world["neighbours"] ({pane => {direction => pane}});
    # with none there focus stays.
    def go(direction)
      target = state.fetch("neighbours", {}).dig(state[FOCUS_KEY], direction)
      state[FOCUS_KEY] = target if target
      ok("ok" => true)
    end

    def locate(pane)
      state["spaces"].each do |space|
        space["tabs"].each { |tab| return [ space, tab ] if tab["terminals"].any? { |row| row["pane"] == pane } }
      end
      [ nil, nil ]
    end

    def ok(answer)
      [ JSON.generate(answer), "", 0 ]
    end

    def error(message)
      [ JSON.generate("error" => message), "", 1 ]
    end
  end

  # The entry point of the stub executables. `herdr-app` and `hc` answer from the World; `herdr-app-pane` only
  # logs and answers world["pane_cli"] ({"stdout","stderr","exit"}), by default the new terminal t61.
  module Stub
    def self.run(tool, arguments, directory)
      File.open(File.join(directory, "calls.log"), "a") { |log| log.puts(JSON.generate([ tool, *arguments ])) }
      stdout, stderr, status = File.open(File.join(directory, "world.json"), File::RDWR) do |file|
        file.flock(File::LOCK_EX)
        answer_and_save(file, tool, arguments)
      end
      $stdout.print(stdout)
      $stderr.print(stderr)
      exit(status)
    end

    def self.answer_and_save(file, tool, arguments)
      state = JSON.parse(file.read)
      return state.fetch("pane_cli", { "stdout" => "t#{FIRST_NEW_ID}\n" }).values_at("stdout", "stderr", "exit")
                  .then { |out, err, code| [ out.to_s, err.to_s, code.to_i ] } if tool == "herdr-app-pane"

      world = World.new(state, core: ENV.fetch("HC_SESSION", "").then { |name| name.empty? ? "default" : name })
      world.answer(tool, arguments).tap do
        file.rewind
        file.truncate(0)
        file.write(JSON.generate(world.state))
      end
    end
  end

  # Answers Panes' `json` calls in process, from a World, as HerdrAppPane::CommandLine would. Each call is
  # appended to calls, which several fakes of one test may share.
  class FakeCommandLine
    attr_reader :calls

    def initialize(state, calls = [], core: "default")
      @world = World.new(state, core: core)
      @calls = calls
    end

    def json(*command)
      @calls << command
      stdout, stderr, status = @world.answer(command.first, command.drop(1))
      answer = parse(stdout)
      reason = answer["error"] if answer.is_a?(Hash)
      raise HerdrAppPane::Refusal, "#{command.join(' ')}: #{reason || stderr.strip}" if reason || !status.zero?

      answer
    end

    private

    def parse(stdout)
      JSON.parse(stdout)
    rescue JSON::ParserError
      nil
    end
  end

  STUB_SOURCE = <<~RUBY.freeze
    #!/usr/bin/env -S ruby --disable-gems
    require #{__FILE__.inspect}
    HerdrAppHarness::Stub.run(File.basename($0), ARGV, ENV.fetch("HERDR_APP_STUB_DIR"))
  RUBY

  def herdr_app_setup(world)
    @herdr_app_dir = Dir.mktmpdir("herdr-app-stub")
    @herdr_app_bin = File.join(@herdr_app_dir, "bin")
    FileUtils.mkdir_p(@herdr_app_bin)
    %w[herdr-app hc herdr-app-pane].each { |name| herdr_app_install(name, STUB_SOURCE) }
    herdr_app_world_write(world)
  end

  def herdr_app_teardown
    FileUtils.rm_rf(@herdr_app_dir) if @herdr_app_dir
  end

  # Writes an executable into the stub bin directory, first on PATH.
  def herdr_app_install(name, source)
    path = herdr_app_stub(name)
    File.write(path, source)
    FileUtils.chmod(0o755, path)
    path
  end

  def herdr_app_stub(name)
    File.join(@herdr_app_bin, name)
  end

  def herdr_app_world
    JSON.parse(File.read(File.join(@herdr_app_dir, "world.json")))
  end

  def herdr_app_world_write(world)
    File.write(File.join(@herdr_app_dir, "world.json"), JSON.generate(world))
  end

  def herdr_app_world_change
    herdr_app_world_write(herdr_app_world.tap { |world| yield(world) })
  end

  # The environment of a herdr-app terminal own, with every herdr-app executable a stub. pane_cli: the
  # herdr-app-pane to run, the stub by default; pass PANE_CLI to run the real one against the stubs.
  # core: the core of the terminal; "default" sets no HC_SESSION, as a default-core terminal has none.
  def herdr_app_env(own: COORDINATOR, pane_cli: herdr_app_stub("herdr-app-pane"), core: "default")
    CLEARED_ENV.merge(
      "PATH" => "#{@herdr_app_bin}:#{ENV.fetch('PATH')}", "HERDR_APP_STUB_DIR" => @herdr_app_dir,
      "HERDR_APP_BIN" => herdr_app_stub("herdr-app"), "HC_BIN" => herdr_app_stub("hc"), "HERDR_APP_PANE" => pane_cli,
      "HERDR_APP_READY_POLL" => "0", "HERDR_APP_READY_TIMEOUT" => "2", "HC_TERMINAL_ID" => own,
      "HC_SESSION" => core == "default" ? nil : core
    )
  end

  # Fails when a logged hc call names a herdr-app address: hc only knows hc addresses.
  def herdr_app_assert_hc_addresses
    herdr_app_calls.select { |call| call.first == "hc" }.each { |call| refute_includes(call.join(" "), "/", call.inspect) }
  end

  # Every logged call, as [tool, *arguments].
  def herdr_app_calls
    path = File.join(@herdr_app_dir, "calls.log")
    File.exist?(path) ? File.readlines(path, chomp: true).map { |line| JSON.parse(line) } : []
  end

  # The requests of the splits, in order, as pane.split would have taken them: "pane" is the anchor that was
  # split (the focused pane when terminal.open ran), "direction" the placement.
  def herdr_app_splits
    HerdrAppHarness.splits(herdr_app_calls, herdr_app_world)
  end

  # The request of the one pane.split call; fails when there were none or several.
  def herdr_app_only_split
    splits = herdr_app_splits
    assert_equal(1, splits.size, splits.inspect)
    splits.first
  end

  # The panes opened, in order: a space.new request with "direction" => "new space", or a split as pane.split took it.
  def herdr_app_openings
    splits = herdr_app_splits.dup
    herdr_app_calls.filter_map do |call|
      case call.first(3)
      when %w[herdr-app do space.new] then JSON.parse(call[3]).merge("direction" => "new space")
      when %w[herdr-app do terminal.open] then splits.shift
      end
    end
  end

  # The one opening; fails when there were none or several.
  def herdr_app_only_opening
    openings = herdr_app_openings
    assert_equal(1, openings.size, openings.inspect)
    openings.first
  end

  def herdr_app_actions(name)
    herdr_app_calls.select { |call| call.first(3) == [ "herdr-app", "do", name ] }.map { |call| JSON.parse(call[3]) }
  end

  def herdr_app_pane_cli_calls
    herdr_app_calls.select { |call| call.first == "herdr-app-pane" }.map { |call| call.drop(1) }
  end

  def herdr_app_listed_panes
    herdr_app_world["spaces"].flat_map { |space| space["tabs"] }.flat_map { |tab| tab["terminals"] }.map { |row| row["pane"] }
  end
end
