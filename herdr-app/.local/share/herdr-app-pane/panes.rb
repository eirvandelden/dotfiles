require "json"
require_relative "command_line"
require_relative "machine"
require_relative "row_record"

module HerdrAppPane
  # The agents hc and herdr-app name; any other program, or none, is a shell.
  AGENTS = %w[claude-code codex].freeze

  # One `hc get` answer; an unreadable one runs no agent and shows no folder. hc's top-level cwd is the folder the
  # terminal was spawned in; foreground.cwd is where its program runs.
  class Terminal
    #: (String? path) -> String?
    def self.real(path)
      path && File.realpath(path)
    rescue SystemCallError
      nil
    end

    #: (untyped answer) -> void
    def initialize(answer)
      @answer = answer.is_a?(Hash) ? answer : {}
    end

    #: -> bool
    def agent?
      status = @answer["status"]
      status.is_a?(Hash) && AGENTS.include?(status["app"])
    end

    # True when the folder hc says the terminal was spawned in (the top-level cwd, not foreground.cwd) is folder,
    # a real path.
    #: (String? folder) -> bool
    def spawned_in?(folder)
      !folder.nil? && Terminal.real(@answer["cwd"]) == folder
    end

    # When hc started the terminal, from created_ms; nil when hc names none.
    #: -> Time?
    def created_at
      milliseconds = @answer["created_ms"]
      Time.at(milliseconds / 1000.0) if milliseconds.is_a?(Numeric)
    end

    #: -> bool
    def live?
      @answer["state"] == "live"
    end

    # True when the terminal's real folder is target, a real path.
    #: (String? target) -> bool
    def at?(target)
      !target.nil? && Terminal.real(@answer.dig("foreground", "cwd") || @answer["cwd"]) == target
    end
  end

  # The herdr-app window and its core, as Panes sees them: the only pipeline code that sends `herdr-app ls` or
  # `herdr-app do`. A space is found by the space id `hc get` labels a terminal with, on the machine of the own
  # core. Terminals go out and come back as hc addresses; panes stay herdr-app addresses.
  class Window
    FOCUS_KEY = "focused_pane".freeze

    #: (?CommandLine command_line, ?machine: Machine) -> void
    def initialize(command_line = CommandLine.new, machine: Machine.own)
      @command_line = command_line
      @machine = machine
    end

    # The terminals listed in the own space of terminal, across its tabs: {"terminal","pane","status","app",...},
    # "terminal" as an hc address, "pane" as a herdr-app address. Refuses as Machine#space does.
    #: (String terminal) -> Array[Hash[String, untyped]]
    def space_of(terminal)
      rows = listed_space(terminal).fetch("tabs", []).flat_map { |tab| tab.fetch("terminals", []) }
      rows.map { |row| row.merge("terminal" => @machine.hc_address(row["terminal"])) }
    end

    # The space on the own machine whose first listed terminal was spawned in folder's real path, as the listed
    # space plus "terminals" (rows like space_of); nil when none.
    #: (String folder) -> Hash[String, untyped]?
    def space_at(folder)
      target = Terminal.real(folder)
      found = own_spaces.find { |space| spawned_first_in?(space, target) }
      found && with_terminals(found)
    end

    # Sends space.new with focus false, then polls ls until a space id not listed before has its first terminal
    # spawned in request["folder"]; answers it like space_at, or nil when space.new is refused or nothing
    # appears within seconds.
    #: (Hash[String, untyped] request, Float seconds) -> Hash[String, untyped]?
    def open_space(request, seconds)
      before = own_spaces.map { |space| space["id"] }
      act("space.new", request.merge("focus" => false))
      target = Terminal.real(request["folder"])
      appeared = wait_for(seconds) do
        own_spaces.find { |space| !before.include?(space["id"]) && spawned_first_in?(space, target) }
      end
      appeared && with_terminals(appeared)
    rescue Refusal
      nil
    end

    # Sends space.select.
    #: (Hash[String, untyped] space) -> void
    def show(space)
      act("space.select", "id" => space.fetch("id"))
    end

    # Sends space.close confirmed, then waits until none of the terminals of space is live; false after seconds.
    # A refused close raises Refusal.
    #: (Hash[String, untyped] space, Float seconds) -> bool
    def close_space(space, seconds)
      act("space.close", "id" => space.fetch("id"), "confirmed" => true)
      addresses = space.fetch("terminals").map { |row| row["terminal"] }
      !!wait_for(seconds) { addresses.none? { |address| terminal(address).live? } }
    end

    # The terminals listed in the tab of terminal, as space_of rows; the tab is the one its herdr.tab label names.
    # Refuses as Machine#space does when the space is not listed; [] when no listed tab carries the label.
    #: (String terminal) -> Array[Hash[String, untyped]]
    def tab_of(terminal)
      labels = labels_of(terminal)
      tabs = labelled_space(labels).fetch("tabs", [])
      tab = tabs.find { |candidate| @machine.hc_address(candidate["id"]) == labels["herdr.tab"] }
      rows = tab ? tab.fetch("terminals", []) : []
      rows.map { |row| row.merge("terminal" => @machine.hc_address(row["terminal"])) }
    end

    # Every terminal listed in every space of the own machine, as space_of rows. One ls.
    #: -> Array[Hash[String, untyped]]
    def own_terminals
      own_spaces.flat_map { |space| terminal_rows(space) }
    end

    # The herdr-app address of the own space of terminal.
    #: (String terminal) -> String
    def space_address(terminal)
      listed_space(terminal).fetch("id")
    end

    # Sends tab.new for space with request ("folder", "name", "argv", "focus") and answers {"pane","terminal"},
    # the terminal as an hc address, nil when herdr-app names none.
    #: (String space, Hash[String, untyped] request) -> Hash[String, String?]
    def new_tab(space, request)
      opened = act("tab.new", request.merge("space" => space))
      { "pane" => opened["pane"], "terminal" => opened["terminal"]&.then { |address| @machine.hc_address(address) } }
    end

    # When hc started the terminal at address; nil when hc names none or refuses.
    #: (String address) -> Time?
    def started_at(address)
      terminal(address).created_at
    end

    # True when the terminal at address runs in cwd; both sides compare as real paths.
    #: (String address, String cwd) -> bool
    def shows?(address, cwd)
      terminal(address).at?(Terminal.real(cwd))
    end

    # True when the terminal at address runs no agent and runs in cwd.
    #: (String address, String cwd) -> bool
    def shell_at?(address, cwd)
      terminal = terminal(address)
      !terminal.agent? && terminal.at?(Terminal.real(cwd))
    end

    # Polls hc every HERDR_APP_READY_POLL seconds until the terminal runs an agent; false after seconds.
    #: (String address, Float seconds) -> bool
    def await_agent(address, seconds)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + seconds
      until terminal(address).agent?
        return false if Process.clock_gettime(Process::CLOCK_MONOTONIC) >= deadline

        sleep(Float(ENV.fetch("HERDR_APP_READY_POLL", "1")))
      end
      true
    end

    #: -> String?
    def focused
      @command_line.json("herdr-app", "status")[FOCUS_KEY]
    end

    # The name of the layout the window shows, or nil when herdr-app status names none.
    #: -> String?
    def layout
      @command_line.json("herdr-app", "status")["layout"]
    end

    # Answers {"pane","terminal"} of the new pane, the terminal as an hc address. terminal.open splits the focused
    # pane and, unlike pane.split, spawns the terminal in folder: a `f13 f` or `f13 g` split starts in that spawn
    # folder, not the folder a command later moves to. So the anchor takes focus first; the caller restores it.
    #: (String anchor, String direction, Array[String] argv, String folder) -> Hash[String, String]
    def split(anchor, direction, argv, folder)
      focus(anchor) unless focused == anchor
      opened = act("terminal.open", "place" => direction, "argv" => argv, "folder" => folder)
      opened.merge("terminal" => @machine.hc_address(opened.fetch("terminal")))
    end

    #: (String pane) -> void
    def focus(pane)
      act("pane.focus", "pane" => pane)
    end

    #: (String pane) -> void
    def close(pane)
      act("pane.close", "pane" => pane)
    end

    private

    #: -> Array[Hash[String, untyped]]
    def own_spaces
      @command_line.json("herdr-app", "ls").fetch("spaces", []).select { |space| space["machine"] == @machine.name }
    end

    #: (Hash[String, untyped] space) -> Array[Hash[String, untyped]]
    def terminal_rows(space)
      rows = space.fetch("tabs", []).flat_map { |tab| tab.fetch("terminals", []) }
      rows.map { |row| row.merge("terminal" => @machine.hc_address(row["terminal"])) }
    end

    #: (Hash[String, untyped] space) -> Hash[String, untyped]
    def with_terminals(space)
      space.merge("terminals" => terminal_rows(space))
    end

    #: (Hash[String, untyped] space, String? target) -> bool
    def spawned_first_in?(space, target)
      first = terminal_rows(space).first
      !first.nil? && terminal(first["terminal"]).spawned_in?(target)
    end

    # Runs the block every HERDR_APP_READY_POLL seconds until it answers something; nil after seconds.
    #: (Float seconds) { -> untyped } -> untyped
    def wait_for(seconds)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + seconds
      loop do
        answer = yield
        return answer if answer

        remaining = deadline - Process.clock_gettime(Process::CLOCK_MONOTONIC)
        return if remaining <= 0

        sleep([ Float(ENV.fetch("HERDR_APP_READY_POLL", "1")), remaining ].min)
      end
    end

    #: (String terminal) -> Hash[String, untyped]
    def listed_space(terminal)
      labelled_space(labels_of(terminal))
    end

    # The listed space that the herdr.space label names; refuses as Machine#space does.
    #: (Hash[String, untyped] labels) -> Hash[String, untyped]
    def labelled_space(labels)
      @machine.space(@command_line.json("herdr-app", "ls").fetch("spaces", []), labels["herdr.space"])
    end

    # The labels of one `hc get` answer; {} when it carries none.
    #: (String terminal) -> Hash[String, untyped]
    def labels_of(terminal)
      @command_line.json("hc", "get", terminal, "--json")["labels"] || {}
    end

    #: (String address) -> Terminal
    def terminal(address)
      Terminal.new(@command_line.json("hc", "get", address, "--json"))
    rescue Refusal
      Terminal.new(nil)
    end

    #: (String name, Hash[String, untyped] request) -> untyped
    def act(name, request)
      @command_line.json("herdr-app", "do", name, JSON.generate(request))
    end
  end

  # Places and closes herdr-app panes: in the space of the change a row belongs to, else beside the coordinator.
  class Panes
    # Layouts in which every placement opens down.
    DOWNWARD_LAYOUTS = %w[portrait].freeze

    PLACEMENTS = %i[column new_row unlisted worktree change_space].freeze
    # Placements that are a login shell in the change space.
    SHELL_SPACES = %i[worktree change_space].freeze
    STAGES = %i[column new_row].freeze
    # Placements that take a focus request: the stages, and the shell spaces.
    FOCUSABLE = %i[column new_row worktree change_space].freeze
    CLOSABLE = %w[idle done].freeze
    # Starts the command in its folder, or not at all.
    ROOTED = 'cd "$1" || exit 1; shift; exec "$@"'.freeze

    #: (?own: String, ?coordinator: String?, ?common_dir: String?, ?window: Window) -> void
    def initialize(own: ENV.fetch("HC_TERMINAL_ID"), coordinator: ENV.fetch("HERDR_APP_COORDINATOR", nil),
                   common_dir: nil, window: Window.new)
      @own = own
      @coordinator = coordinator.to_s.empty? ? own : coordinator
      @common_dir = common_dir
      @window = window
    end

    # Opens a pane rooted in cwd that runs command, or a login shell when command is empty, and answers its terminal
    # address. With a row, or placement worktree, the pane goes in the change space: the space whose first terminal
    # was spawned in cwd, made (with this pane as its first terminal) when none exists; a worktree pane answers nil
    # when the space exists. Without a row, and when no space can be made, the pane goes beside the coordinator.
    # change_space: like worktree, but when no space can be made it warns and answers nil, never a pane beside the
    # coordinator. column: after the row's last live pane, else after the first pane, in the layout's direction;
    # new_row: below it; unlisted: placed like column, never recorded; worktree: a login shell. Focus goes back where
    # it was. A column or new_row pane is recorded and waits until hc shows an agent; with none by
    # HERDR_APP_READY_TIMEOUT seconds it closes and raises Refusal. focus: true (FOCUSABLE only) shows the change
    # space and moves focus to the new pane; a worktree or change_space open whose space exists only shows that space
    # and answers nil, and a worktree open whose shell already sits beside the coordinator focuses that shell. A
    # refused focus warns, the pane stays.
    #: (String cwd, ?command: Array[String], ?row: String?, ?placement: Symbol, ?focus: bool) -> String?
    def open(cwd, command: [], row: nil, placement: :column, focus: false)
      raise ArgumentError, "unknown placement #{placement}" unless PLACEMENTS.include?(placement)
      raise ArgumentError, "focus is refused for #{placement}" if focus && !FOCUSABLE.include?(placement)
      return open_beside(cwd, command, row, placement, focus) unless row || SHELL_SPACES.include?(placement)

      space = @window.space_at(cwd)
      return open_in(space, cwd, command, row, placement, focus) if space

      open_new_space(cwd, command, row, placement, focus)
    end

    # Closes the pane that shows terminal (default: the own terminal), whatever runs in it.
    #: (?String terminal) -> void
    def close(terminal = @own)
      @window.close(pane_of(@window.space_of(terminal), terminal))
    end

    # Closes the row's recorded panes whose agent is idle or done; keeps the own, coordinator and plan
    # terminals; then deletes the record. Best effort: warns, never raises. Answers the number closed.
    #: (String row) -> Integer
    def close_idle(row)
      row_record = record(row)
      return 0 unless row_record.exist?

      closed = idle_panes(row_record).count { |pane| close_pane(pane) }
      row_record.delete
      closed
    rescue Refusal => error
      warn("herdr-app-pane: the stage panes stay open: #{error.message}")
      0
    end

    # Closes the change space of cwd (the space whose first terminal was spawned there) and waits for its
    # terminals; answers their number. Raises Refusal when the space holds the coordinator, or the own terminal
    # without including_own, or a working agent in a terminal other than the own one (read from rows fetched
    # right before space.close; best effort, herdr-app has no conditional close), is refused, or does not close
    # in time. With no change space: closes each pane of the coordinator's space whose
    # real cwd (foreground.cwd, else cwd) is the real cwd given and that runs no agent, never the own or
    # coordinator terminal, and answers the number closed.
    #: (String cwd, ?including_own: bool) -> Integer
    def close_at(cwd, including_own: false)
      space = @window.space_at(cwd)
      return close_change_space(space, cwd, including_own) if space

      @window.space_of(@coordinator).count { |entry| shell_at?(entry, cwd) && close_pane(entry["pane"]) }
    end

    private

    # Makes the change space; when herdr-app makes none, warns, then a change_space pane opens nothing and any
    # other pane goes beside the coordinator.
    #: (String cwd, Array[String] command, String? row, Symbol placement, bool focus) -> String?
    def open_new_space(cwd, command, row, placement, focus)
      made = @window.open_space(space_request(cwd, command, row, placement), space_timeout)
      return open_made(made, row, placement, focus) if made

      warn(no_space_warning(cwd, placement))
      open_beside(cwd, command, row, placement, focus) unless placement == :change_space
    end

    #: (String cwd, Symbol placement) -> String
    def no_space_warning(cwd, placement)
      if placement == :change_space
        "herdr-app-pane: herdr-app made no space for #{cwd}; opening nothing. " \
          "A space that shows up late holds a login shell and the worktree sweep closes it."
      else
        "herdr-app-pane: herdr-app made no space for #{cwd}; opening beside the coordinator. " \
          "A space that shows up late holds a duplicate: close it by hand."
      end
    end

    #: (String cwd, Array[String] command, String? row, Symbol placement, bool focus) -> String?
    def open_beside(cwd, command, row, placement, focus)
      panes = @window.space_of(@coordinator)
      shown = placement == :worktree && shown_pane(panes, cwd)
      return focus_shown(shown, focus) if shown

      opened = split(anchors(panes, row, placement), direction(placement), rooted(cwd, command), cwd)
      finish_open(opened, row, placement) { |pane| focus_pane(pane) if focus }
    end

    #: (Hash[String, untyped] space, String cwd, Array[String] command, String? row, Symbol placement, bool focus) -> String?
    def open_in(space, cwd, command, row, placement, focus)
      return focus ? show_only(space) : nil if SHELL_SPACES.include?(placement)

      opened = split(space_anchors(space, row), direction(placement), rooted(cwd, command), cwd)
      finish_open(opened, row, placement) { |pane| show_and_focus(space, pane) if focus }
    end

    # Shows an existing change space for a focus request; a refusal warns.
    #: (Hash[String, untyped] space) -> nil
    def show_only(space)
      @window.show(space)
      nil
    rescue Refusal => error
      warn("herdr-app-pane: #{error.message}")
    end

    # The first terminal of a space the window just made is the pane that was asked for.
    #: (Hash[String, untyped] space, String? row, Symbol placement, bool focus) -> String
    def open_made(space, row, placement, focus)
      first = space.fetch("terminals").first
      opened = { "pane" => first.fetch("pane"), "terminal" => first.fetch("terminal") }
      finish_open(opened, row, placement) { |pane| show_and_focus(space, pane) if focus }
    end

    # Settles a stage pane, hands the pane to the block for focus, then answers the terminal.
    #: (Hash[String, String] opened, String? row, Symbol placement) { (String) -> void } -> String
    def finish_open(opened, row, placement)
      settle(opened, row && record(row)) if STAGES.include?(placement)
      yield opened.fetch("pane")
      opened.fetch("terminal")
    end

    #: (String cwd, Array[String] command, String? row, Symbol placement) -> Hash[String, untyped]
    def space_request(cwd, command, row, placement)
      { "name" => SHELL_SPACES.include?(placement) ? File.basename(cwd) : row, "folder" => cwd, "argv" => rooted(cwd, command) }
    end

    # After the row's last live pane in the space, else after the space's first pane, in the layout's direction.
    #: (Hash[String, untyped] space, String? row) -> Array[String]
    def space_anchors(space, row)
      rows = space.fetch("terminals")
      [ row_end(rows, row), rows.first&.fetch("pane") ].compact.uniq
    end

    #: (Hash[String, untyped] space, String pane) -> void
    def show_and_focus(space, pane)
      @window.show(space)
      focus_pane(pane)
    rescue Refusal => error
      warn("herdr-app-pane: #{error.message}")
    end

    #: (Hash[String, untyped] space, String cwd, bool including_own) -> Integer
    def close_change_space(space, cwd, including_own)
      rows = space.fetch("terminals")
      terminals = rows.map { |entry| entry["terminal"] }
      refuse_protected(terminals, cwd, including_own)
      raise Refusal, "#{cwd}: its space holds a working agent; left open" if busy_agent?(rows)
      raise Refusal, "#{cwd}: its space did not close within #{close_timeout} s" unless @window.close_space(space, close_timeout)

      terminals.size
    end

    #: (Array[String] terminals, String cwd, bool including_own) -> void
    def refuse_protected(terminals, cwd, including_own)
      protected_terminals = including_own ? [ @coordinator ] - [ @own ] : [ @own, @coordinator ]
      return if (terminals & protected_terminals).empty?

      raise Refusal, "#{cwd}: its space holds the own or coordinator terminal; left open"
    end

    # A terminal other than the own one that runs an agent in the working state.
    #: (Array[Hash[String, untyped]] rows) -> bool
    def busy_agent?(rows)
      rows.any? { |row| row["terminal"] != @own && AGENTS.include?(row["app"]) && row["status"] == "working" }
    end

    #: -> Float
    def space_timeout
      Float(ENV.fetch("HERDR_APP_SPACE_TIMEOUT", "10"))
    end

    #: -> Float
    def close_timeout
      Float(ENV.fetch("HERDR_APP_SPACE_CLOSE_TIMEOUT", "10"))
    end

    #: (String row) -> RowRecord
    def record(row)
      RowRecord.new(@common_dir ||= RowRecord.common_dir, row)
    end

    # The pane beside the coordinator whose terminal runs in cwd, or nil.
    #: (Array[Hash[String, untyped]] panes, String cwd) -> String?
    def shown_pane(panes, cwd)
      panes.find { |entry| @window.shows?(entry["terminal"], cwd) }&.fetch("pane")
    end

    # A worktree shell already beside the coordinator: a focus request focuses it. Answers nil.
    #: (String pane, bool focus) -> nil
    def focus_shown(pane, focus)
      focus_pane(pane) if focus
      nil
    end

    #: (Array[Hash[String, untyped]] panes, String? row, Symbol placement) -> Array[String]
    def anchors(panes, row, placement)
      coordinator = pane_of(panes, @coordinator)
      return [ coordinator ] unless row && %i[column unlisted].include?(placement)

      [ row_end(panes, row), coordinator ].compact.uniq
    end

    # The pane of the row's last recorded terminal that is still listed, else nil.
    #: (Array[Hash[String, untyped]] entries, String? row) -> String?
    def row_end(entries, row)
      return unless row

      listed = entries.to_h { |entry| [ entry["terminal"], entry["pane"] ] }
      record(row).terminals.reverse.filter_map { |terminal| listed[terminal] }.first
    end

    # Down for a new row or a worktree terminal, and for every placement in a downward layout; else right.
    #: (Symbol placement) -> String
    def direction(placement)
      return "down" if %i[new_row worktree].include?(placement)

      DOWNWARD_LAYOUTS.include?(@window.layout) ? "down" : "right"
    end

    #: (String cwd, Array[String] command) -> Array[String]
    def rooted(cwd, command)
      shell = ENV.fetch("SHELL", "").empty? ? "/bin/sh" : ENV.fetch("SHELL")
      [ "sh", "-c", ROOTED, "sh", cwd, *(command.empty? ? [ shell, "-l" ] : command) ]
    end

    # Splits the first anchor that takes it, raising only the last anchor's refusal, then gives focus back.
    #: (Array[String] anchors, String direction, Array[String] argv, String folder) -> Hash[String, String]
    def split(anchors, direction, argv, folder)
      focused = @window.focused
      opened = split_first(anchors, direction, argv, folder)
      @window.focus(focused) unless focused.nil? || @window.focused == focused
      opened
    end

    #: (Array[String] anchors, String direction, Array[String] argv, String folder) -> Hash[String, String]
    def split_first(anchors, direction, argv, folder)
      anchor, *rest = anchors
      @window.split(anchor, direction, argv, folder)
    rescue Refusal
      raise if rest.empty?

      split_first(rest, direction, argv, folder)
    end

    # Records a stage pane, then waits for its agent. hc keeps terminals, so a claude that fails to start leaves
    # a shell: that pane closes again, and its line leaves the record.
    #: (Hash[String, String] opened, RowRecord? row_record) -> void
    def settle(opened, row_record)
      terminal = opened.fetch("terminal")
      row_record&.append(terminal)
      return if @window.await_agent(terminal, ready_timeout)

      close_pane(opened.fetch("pane"))
      row_record&.drop(terminal)
      raise Refusal, "no agent started in #{terminal} within #{ready_timeout} s; closed its pane"
    end

    #: -> Float
    def ready_timeout
      Float(ENV.fetch("HERDR_APP_READY_TIMEOUT", "30"))
    end

    #: (RowRecord row_record) -> Array[String]
    def idle_panes(row_record)
      stale = row_record.terminals - [ @own, @coordinator, row_record.plan ]
      idle = @window.own_terminals.select { |entry| stale.include?(entry["terminal"]) && idle_agent?(entry) }
      idle.map { |entry| entry["pane"] }
    end

    #: (Hash[String, untyped] entry) -> bool
    def idle_agent?(entry)
      AGENTS.include?(entry["app"]) && CLOSABLE.include?(entry["status"])
    end

    #: (Hash[String, untyped] entry, String cwd) -> bool
    def shell_at?(entry, cwd)
      return false if [ @own, @coordinator ].include?(entry["terminal"]) || AGENTS.include?(entry["app"])

      @window.shell_at?(entry["terminal"], cwd)
    end

    #: (Array[Hash[String, untyped]] panes, String terminal) -> String
    def pane_of(panes, terminal)
      panes.find { |entry| entry["terminal"] == terminal }&.fetch("pane") ||
        raise(Refusal, "herdr-app lists no pane for #{terminal} in its space")
    end

    # Best effort: a refusal warns and answers false.
    #: (String pane) -> bool
    def focus_pane(pane)
      @window.focus(pane)
      true
    rescue Refusal => error
      warn("herdr-app-pane: #{error.message}")
      false
    end

    # Best effort: a refusal warns and answers false.
    #: (String pane) -> bool
    def close_pane(pane)
      @window.close(pane)
      true
    rescue Refusal => error
      warn("herdr-app-pane: #{error.message}")
      false
    end
  end
end
