require_relative "command_line"
require_relative "machine"
require_relative "workspace"

module HerdrAppMigration
  # One space of a machine as `herdr-app ls` lists it, rebuilt as a personal space with shells and resumed agents.
  class ListedSpace
    AGENTS = %w[claude-code codex].freeze
    # The resume line arrives as $1, so no listed text is part of the outer shell string; the agent's exit leaves a login shell.
    AGENT_THEN_SHELL = 'exec "${SHELL:-/bin/sh}" -l -i -c "$1"'.freeze

    # The listed spaces whose "machine" is machine_name, each with the agent records of core machine_name.
    # Refusal, before anything is created, when a listed space has no tab or a tab has no terminal.
    #: (String machine_name, records: Array[HerdrAppAgents::AgentRecord], ?command_line: CommandLine) -> Array[ListedSpace]
    def self.listed(machine_name, records:, command_line: CommandLine.new)
      by_terminal = records.select { |record| record.core == machine_name }.index_by { |record| record.terminal }
      rows = command_line.json("herdr-app", "ls").fetch("spaces").select { |row| row["machine"] == machine_name }
      rows.map { |row| new(row, by_terminal) }
    end

    #: (Hash[String, untyped] row, Hash[String, HerdrAppAgents::AgentRecord] records) -> void
    def initialize(row, records)
      @row = row
      @records = records
      raise Refusal, "space #{name} has no tab" if tabs.empty?

      tabs.each { |tab| raise Refusal, "space #{name}, tab #{tab['name']} has no terminal" if tab["terminals"].to_a.empty? }
    end

    # Skips when machine has a space with this name: answers ["skipped\t<name>"].
    # Else builds the space, its tabs in order, and each tab's further terminals as right splits of the pane made before.
    # Answers one "<space>\t<tab>\t<listed terminal>\t<new pane>\t<claude-code <session> resumed|shell>" line per row.
    # A Refusal after space.new reads "space <name> is incomplete: ...".
    #: (Machine machine) -> Array[String]
    def move_to(machine)
      return [ "skipped\t#{name}" ] if machine.space?(name)

      first, *rest = tabs
      created = machine.new_space(name: name, folder: folder, tab: first["name"], argv: argv(first["terminals"].first))
      build(machine, created, first, rest)
    end

    private

    def name
      @row["name"]
    end

    def folder
      @row["folder"]
    end

    def tabs
      @row["tabs"].to_a
    end

    def build(machine, created, first, rest)
      lines = fill(machine, first, created.pane)
      rest.each { |tab| lines += further(machine, created.space, tab) }
      lines
    rescue Refusal => error
      raise Refusal, "space #{name} (#{created.space}) is incomplete: #{error.message}"
    end

    def further(machine, space, tab)
      created = machine.new_tab(space: space, name: tab["name"], folder: folder, argv: argv(tab["terminals"].first))
      fill(machine, tab, created.pane)
    end

    def fill(machine, tab, first_pane)
      pane = first_pane
      tab["terminals"].each_with_index.map do |terminal, index|
        pane = machine.split(pane: pane, direction: "right", argv: argv(terminal)).pane unless index.zero?
        line(tab, terminal, pane)
      end
    end

    def line(tab, terminal, pane)
      record = resumable(terminal)
      outcome = record ? "#{terminal['app']} #{record.session_id} resumed" : "shell"
      [ name, tab["name"], terminal["terminal"], pane, outcome ].join("\t")
    end

    def argv(terminal)
      record = resumable(terminal)
      return [ "sh", "-c", Pane::SHELL_IN, "sh", folder ] unless record

      [ "sh", "-c", AGENT_THEN_SHELL, "sh", "#{record.resume_line}; exec \"${SHELL:-/bin/sh}\" -l" ]
    end

    def resumable(terminal)
      @records[terminal["terminal"].split("/").last] if AGENTS.include?(terminal["app"])
    end
  end
end
