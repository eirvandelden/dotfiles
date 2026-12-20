# One personal repository under a code root, as one line of the fleet-status table. It never
# aborts on a failed `gh` call: the cell reads "?" and the caller gets one warning.
require "json"
require "open3"
require_relative "../../../../../claude/.claude/hooks/remote_matcher"

module Fleet
  class Repository
    COLUMNS = %w[repo ci prs worktrees changes agents].freeze
    CAMPAIGN_COLUMNS = %w[status reason waiting].freeze
    WAITING = %i[awaiting_acceptance ready].freeze
    ORIGIN = %r{github\.com[:/]([^/\s]+)/([^/\s]+?)(?:\.git)?\z}

    attr_reader :path #: String
    attr_reader :name #: String

    # Main checkouts directly under root whose origin is a personal repository.
    #: (root: String) -> Array[Repository]
    def self.all(root:)
      Dir.children(root).sort.filter_map do |child|
        path = File.join(root, child)
        next unless File.directory?(File.join(path, ".git"))

        origin = capture(path, "git", "remote", "get-url", "origin")&.strip
        new(path, origin[ORIGIN, 2] || child) if origin && RemoteMatcher.personal?(origin)
      end
    end

    # Records whose agent process still runs; the table answers whether a session id is a live argument.
    #: (Array[untyped] records, untyped processes) -> Array[untyped]
    def self.running(records, processes)
      records.select { |record| processes.running?(record.session_id) }
    end

    #: (String directory, *String command) -> String?
    def self.capture(directory, *command)
      stdout, _error, status = Open3.capture3(*command, chdir: directory)
      stdout if status.success?
    rescue SystemCallError
      nil
    end

    #: (String path, String name) -> void
    def initialize(path, name)
      @path = File.realpath(path)
      @name = name
    end

    # repo, ci (red when the newest run of any workflow on main failed), prs, worktrees, change
    # folders and the running "core/terminal" list, plus status, reason and a waiting mark for a
    # campaign entry. "?" in ci and prs on a gh failure, with one warning.
    #: (agents: Array[untyped], warnings: Array[String], ?entry: untyped, ?asking: bool) -> Array[String]
    def cells(agents:, warnings:, entry: nil, asking: false)
      ci, prs = github_cells(warnings)
      line = [ name, ci, prs, worktrees.to_s, change_folders.to_s, terminals(agents) ]
      entry ? line + campaign_cells(entry, asking) : line
    end

    private

    def github_cells(warnings)
      runs = gh("run", "list", "--branch", "main", "--json", "workflowName,conclusion,status", "--limit", "30")
      pulls = gh("pr", "list", "--state", "open", "--json", "number")
      warnings << "warning: gh failed for #{name}; its CI and PR cells read ?" unless runs && pulls
      [ runs ? ci_state(JSON.parse(runs)) : "?", pulls ? JSON.parse(pulls).size.to_s : "?" ]
    rescue JSON::ParserError
      warnings << "warning: gh answered unreadable JSON for #{name}"
      [ "?", "?" ]
    end

    def gh(*arguments) = self.class.capture(path, "gh", *arguments)

    # Newest run per workflow first: gh lists newest first.
    def ci_state(runs)
      newest = runs.group_by { |run| run["workflowName"] }.map { |_name, list| list.first }
      return "none" if newest.empty?
      return "red" if newest.any? { |run| %w[failure timed_out startup_failure].include?(run["conclusion"]) }

      newest.any? { |run| run["status"] != "completed" } ? "running" : "green"
    end

    def worktrees
      listing = self.class.capture(path, "git", "worktree", "list", "--porcelain").to_s
      [ listing.lines.count { |line| line.start_with?("worktree ") } - 1, 0 ].max
    end

    def change_folders
      Dir.glob(File.join(path, "{,.worktrees/*/}docs/changes/*/")).size
    end

    def terminals(agents)
      agents.filter_map { |record| "#{record.core}/#{record.terminal}" if main_checkout(record.cwd) == path }.join(",")
    end

    # The main checkout of the worktree a session works in, from git's common dir.
    def main_checkout(directory)
      common = self.class.capture(directory, "git", "rev-parse", "--path-format=absolute", "--git-common-dir")&.strip
      common && File.realpath(File.dirname(common))
    rescue SystemCallError
      nil
    end

    def campaign_cells(entry, asking)
      [ entry.status.to_s, entry.reason.to_s, WAITING.include?(entry.status) || asking ? "WAITING" : "" ]
    end
  end
end
