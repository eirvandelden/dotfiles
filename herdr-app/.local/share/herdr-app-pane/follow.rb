require_relative "panes"
require_relative "../../../../git/.config/git/worktree-tools/lib/worktree_record"

module HerdrAppPane
  # Picks the folder a command (lazygit, yazi) opens in when it starts in a split beside an agent: the worktree
  # that agent's terminal last made. The split's own terminal is the launcher's; its left neighbour is the source pane.
  class Follow
    #: (own: String, common_dir: String?, ?env: Hash[String, String], ?window: Window) -> void
    def initialize(own:, common_dir:, env: ENV, window: Window.new)
      @own = own
      @common_dir = common_dir
      @core = env.fetch("HC_SESSION", "").then { |name| name.empty? ? WorktreeTools::WorktreeRecord::DEFAULT_CORE : name }
      @window = window
    end

    # A source pane that runs an agent: that agent's record only. Any other source, or none: the newest record among
    # the agent terminals of the tab. A record older than its terminal never counts. nil when nothing applies,
    # also when herdr-app or hc refuses.
    #: -> String?
    def folder
      return unless @common_dir && !@own.empty?

      rows = @window.tab_of(@own)
      source = source_row(rows)
      return record_for(source)&.worktree if source && agent?(source)

      newest(rows.select { |row| agent?(row) })
    rescue Refusal
      nil
    end

    private

    #: (Array[Hash[String, untyped]] rows) -> Hash[String, untyped]?
    def source_row(rows)
      own = rows.find { |row| row["terminal"] == @own }
      pane = own && @window.neighbour(own["pane"], "left")
      pane && rows.find { |row| row["pane"] == pane }
    end

    #: (Hash[String, untyped] row) -> bool
    def agent?(row)
      AGENTS.include?(row["app"])
    end

    # The worktree of the record with the latest mtime, among the fresh ones; nil when none.
    #: (Array[Hash[String, untyped]] rows) -> String?
    def newest(rows)
      records = rows.filter_map { |row| record_for(row) }
      records.max_by(&:recorded_at)&.worktree
    end

    # The terminal's record when it exists, names a directory and is not older than the terminal; else nil.
    #: (Hash[String, untyped] row) -> WorktreeTools::WorktreeRecord?
    def record_for(row)
      terminal = row["terminal"]
      return unless WorktreeTools::WorktreeRecord::SAFE_NAME.match?(terminal)

      record = WorktreeTools::WorktreeRecord.new(common_dir: @common_dir, core: @core, terminal: terminal)
      written = record.recorded_at
      return unless written && record.worktree

      started = @window.started_at(terminal)
      record unless started && written < started
    end
  end
end
