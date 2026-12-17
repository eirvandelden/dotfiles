require_relative "panes"
require_relative "../../../../git/.config/git/worktree-tools/lib/worktree_record"

module HerdrAppPane
  # Picks the folder a command (lazygit, yazi) opens in when it starts in a split beside an agent: the worktree
  # that the newest worktree record of an agent in the own tab names. The split's own terminal is the launcher's.
  class Follow
    #: (own: String, common_dir: String?, ?env: Hash[String, String], ?window: Window) -> void
    def initialize(own:, common_dir:, env: ENV, window: Window.new)
      @own = own
      @common_dir = common_dir
      @env = env
      @window = window
    end

    # The newest record among the agent terminals of the own tab. A record older than its terminal, or of a
    # terminal with no known start time, never counts.
    # nil when nothing applies, also when herdr-app or hc refuses or a record cannot be read.
    #: -> String?
    def folder
      return unless @common_dir && !@own.empty?

      newest(@window.tab_of(@own).select { |row| agent?(row) })
    rescue Refusal, SystemCallError
      nil
    end

    private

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
    # A terminal without a known start time keeps nil: its address may be reused.
    #: (Hash[String, untyped] row) -> WorktreeTools::WorktreeRecord?
    def record_for(row)
      record = WorktreeTools::WorktreeRecord.of(@common_dir, row["terminal"].to_s, @env)
      written = record&.recorded_at
      return unless written && record.worktree

      started = @window.started_at(row["terminal"])
      record if started && written >= started
    end
  end
end
