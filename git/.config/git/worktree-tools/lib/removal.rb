require "open3"
require "rbconfig"
require "tempfile"
require_relative "worktree_record"

module WorktreeTools
  # The steps that take a worktree away: close its panes, run worktree-remove, git worktree remove (never --force)
  # and delete the branch. Untracked files under docs/changes/ count as clean: Git keeps the final say, since the
  # worktree removal runs with that exclusion.
  class Removal
    PANE = File.expand_path("../worktree-pane", __dir__)
    REMOVE = File.expand_path("../worktree-remove", __dir__)

    #: (String program) -> void
    def initialize(program)
      @program = program
    end

    # ["-c", "core.excludesFile=<excludes_file>"], put before every status and worktree remove call.
    #: -> Array[String]
    def artefact_exclusion
      [ "-c", "core.excludesFile=#{excludes_file}" ]
    end

    # [true, stderr] when worktree-pane closed whatever shows dir; [false, stderr] when it refused (a herdr-app
    # change space that stays open), with its reason.
    #: (String dir, bool including_own) -> [bool, String]
    def close_pane(dir, including_own)
      arguments = including_own ? [ "--including-own" ] : []
      _, stderr, status = Open3.capture3(RbConfig.ruby, PANE, "close", dir, *arguments)
      [ status.success?, stderr ]
    end

    # Why git could not delete the admin directory of the worktree at dir (a read-only .git, as in the Codex
    # sandbox), or nil when it can. git worktree remove deletes the tracked files first, so a late failure leaves
    # a worktree with only its .git file.
    #: (String dir) -> String?
    def write_blocker(dir)
      admin, status = Open3.capture2("git", "-C", dir, "rev-parse", "--absolute-git-dir", err: File::NULL)
      return "cannot find the git directory of #{dir}" unless status.success?

      probe(admin.strip)
    end

    # The sweep's removal: stops quietly at the first problem, a message on stderr. Deletes the branch with -D when
    # forced, else with -d.
    #: (String dir, String branch, forced: bool) -> void
    def sweep(dir, branch, forced:)
      closed, error = close_pane(dir, false)
      $stderr.print(error) unless error.empty?
      return warn("#{@program}: #{dir}: pane close failed, worktree kept") unless closed

      blocker = write_blocker(dir)
      return warn("#{@program}: #{dir}: #{blocker}, worktree kept") if blocker

      run_helper(dir)
      removing_worktree(dir) { |*arguments| showing_errors(*arguments) }
      showing_errors("branch", forced ? "-D" : "-d", branch)
    end

    # nil when every removal step succeeded, else the first failure.
    #: (String dir, String branch) -> String?
    def failure(dir, branch)
      error = write_blocker(dir) || helper_failure(dir) || remove_worktree(dir) || step("git branch -D", "branch", "-D", branch)
      error && "removal stopped: #{error.strip}"
    end

    private

    # git worktree remove, then the herdr-app records that named the worktree; nil on success, else the error.
    def remove_worktree(dir)
      removing_worktree(dir) { |*arguments| step("git worktree remove", *arguments) }
    end

    # Reads the record location, yields the git arguments of `worktree remove` to run them, then forgets the
    # records of a removed worktree. Answers the block's answer.
    def removing_worktree(dir)
      record = record_location(dir)
      answer = yield(*artefact_exclusion, "worktree", "remove", dir)
      forget_records(record, dir)
      answer
    end

    # The git common dir and real path of the worktree at dir, read before the removal; nil when git cannot say.
    def record_location(dir)
      common, status = Open3.capture2("git", "-C", dir, "rev-parse", "--path-format=absolute", "--git-common-dir",
                                      err: File::NULL)
      status.success? ? [ common.strip, WorktreeRecord.real(dir) ] : nil
    end

    # Deletes the records of a removed worktree; a worktree that is still there keeps them.
    def forget_records(record, dir)
      return if record.nil? || File.directory?(dir)

      WorktreeRecord.forget(*record)
    end

    def probe(admin)
      file = File.join(admin, ".removal-probe-#{Process.pid}")
      File.write(file, "")
      File.delete(file)
      nil
    rescue SystemCallError
      "cannot write #{admin}"
    end

    def helper_failure(dir)
      return unless File.executable?(REMOVE)

      _, error, status = Open3.capture3(RbConfig.ruby, REMOVE, dir)
      "worktree-remove failed: #{error}" unless status.success?
    end

    def run_helper(dir)
      Open3.capture2(RbConfig.ruby, REMOVE, dir) if File.executable?(REMOVE)
    end

    # nil when the git command succeeded, else its error text.
    def step(name, *arguments)
      _output, error, status = Open3.capture3("git", *arguments)
      "#{name} failed: #{error}" unless status.success?
    end

    def showing_errors(*arguments)
      _output, error, status = Open3.capture3("git", *arguments)
      $stderr.print(error) unless status.success?
    end

    # A temporary excludes file: the current global excludes (core.excludesFile, else
    # $XDG_CONFIG_HOME/git/ignore or ~/.config/git/ignore), then "docs/changes/". Written once per run.
    def excludes_file
      @excludes_file ||= Tempfile.new("sweep-excludes").tap do |file|
        file.puts(global_excludes)
        file.puts("docs/changes/")
        file.flush
      end
      @excludes_file.path
    end

    def global_excludes
      path = global_excludes_path
      File.exist?(path) ? File.read(path) : ""
    end

    def global_excludes_path
      configured, = Open3.capture2("git", "config", "--get", "core.excludesFile", err: File::NULL)
      return File.expand_path(configured.strip) unless configured.strip.empty?

      config_home = ENV["XDG_CONFIG_HOME"].to_s.empty? ? File.join(Dir.home, ".config") : ENV["XDG_CONFIG_HOME"]
      File.join(config_home, "git", "ignore")
    end
  end
end
