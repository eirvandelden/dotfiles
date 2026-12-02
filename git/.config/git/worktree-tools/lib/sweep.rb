require "common"
require "json"
require "open3"
require "rbconfig"
require "tempfile"

module WorktreeTools
  # Removes the worktrees under .worktrees/ whose work has merged. Run it from the repository root.
  # Untracked files under docs/changes/ count as clean: they are local change artefacts. Git keeps
  # the final say, since the status and the removal both run with that exclusion and no --force.
  class Sweep
    include Helpers

    PANE = File.expand_path("../worktree-pane", __dir__)
    REMOVE = File.expand_path("../worktree-remove", __dir__)
    REASONS = {
      outside: "it is not a worktree under .worktrees/",
      dirty: "it has uncommitted changes",
      detached: "its HEAD is detached",
      unmerged: "its pull request is not merged",
      head_differs: "its HEAD differs from the PR head"
    }.freeze

    #: (String program, ?time_limit: Numeric?) -> void
    def initialize(program, time_limit: nil)
      @program = program
      @time_limit = time_limit
    end

    #: (default_branch: String, ?keep: Array[String]) -> void
    def run(default_branch:, keep: [])
      kept = keep.map { |path| File.realpath(path) }
      Dir.glob(".worktrees/*/").each do |dir|
        trimmed = dir.chomp("/")
        sweep_one(trimmed, default_branch) unless kept.include?(File.realpath(trimmed))
      end
    end

    # Why the finish step must keep the worktree at dir, or nil when it may go: outside .worktrees/, uncommitted
    # changes (untracked docs/changes/ excepted), detached HEAD, PR not MERGED, HEAD differs from the PR head.
    # Stricter than run: the pushed-and-reached-main fallback does not apply here.
    #: (String dir, default_branch: String) -> String?
    def refusal(dir, default_branch:)
      reason = refusal_of(dir, default_branch)
      REASONS.fetch(reason) if reason
    end

    # Checks refusal again; when nil, closes dir's panes through `worktree-pane close <dir>` (with --including-own
    # when asked), then runs worktree-remove, git worktree remove (no --force) and git branch -D, checking each exit
    # status and stopping at the first failure. Answers the reason it stays or the failed step, nil when gone.
    #: (String dir, default_branch: String, ?including_own: bool) -> String?
    def retire(dir, default_branch:, including_own: false)
      reason = refusal(dir, default_branch: default_branch)
      return reason if reason

      branch = worktree_branch(dir)
      closed, error = close_pane(dir, including_own)
      return "pane close failed: #{error.strip}" unless closed

      removal_failure(dir, branch)
    end

    private

    def sweep_one(dir, default_branch)
      return unless clean?(dir)

      branch = worktree_branch(dir)
      return warn("#{@program}: #{dir}: detached HEAD, left alone") if branch == "HEAD"

      state, head = pr_state_and_head(branch)
      return if fresh?(dir, branch, state, default_branch)

      remove_worktree(dir, branch, state, head) if removable?(dir, branch, state, default_branch, head)
    end

    # The first of the reasons the worktree stays, as a REASONS key, or nil.
    def refusal_of(dir, default_branch)
      return :outside unless under_worktrees?(dir)
      return :dirty unless clean?(dir)

      branch = worktree_branch(dir)
      return :detached if branch == "HEAD"

      state, head = pr_state_and_head(branch)
      return :unmerged unless state == "MERGED"

      :head_differs unless head == branch_sha(dir, "HEAD")
    end

    def under_worktrees?(dir)
      File.dirname(File.realpath(dir)) == File.join(File.realpath("."), ".worktrees")
    rescue SystemCallError
      false
    end

    # A MERGED branch whose HEAD is not the PR head holds commits the PR never received: it goes only when
    # origin's default branch contains it anyway.
    def removable?(dir, branch, state, default_branch, head)
      return true if state == "MERGED" && head == branch_sha(dir, "HEAD")

      reached = pushed_under_own_name?(dir, branch) && ancestor?(dir, branch, default_branch)
      warn("#{@program}: #{dir}: HEAD differs from the PR head, left alone") if state == "MERGED" && !reached
      reached
    end

    # A branch that was never pushed under its own name has no merge to wait for: origin moving
    # past it says nothing about its work.
    def pushed_under_own_name?(dir, branch)
      output, = git("-C", dir, "config", "--get", "branch.#{branch}.merge")
      output.strip == "refs/heads/#{branch}"
    end

    def clean?(dir)
      output, = git(*artefact_exclusion, "-C", dir, "status", "--porcelain")
      output.strip.empty?
    end

    def worktree_branch(dir)
      output, = git("-C", dir, "rev-parse", "--abbrev-ref", "HEAD")
      output.strip
    end

    # [state, headRefOid] of the pull request of branch; both nil without one.
    def pr_state_and_head(branch)
      output, status = capture_output("gh", "pr", "view", branch, "--json", "state,headRefOid",
                                      time_limit: @time_limit)
      return [ nil, nil ] unless status.success?

      pr = JSON.parse(output)
      [ pr["state"], pr["headRefOid"] ]
    rescue Errno::ENOENT, JSON::ParserError
      [ nil, nil ]
    end

    def fresh?(dir, branch, state, default_branch)
      return false unless state.to_s.empty?

      branch_sha(dir, branch) == branch_sha(dir, "origin/#{default_branch}")
    end

    def branch_sha(dir, ref)
      output, = git("-C", dir, "rev-parse", ref)
      output.strip
    end

    def ancestor?(dir, branch, default_branch)
      _, status = git("-C", dir, "merge-base", "--is-ancestor", branch, "origin/#{default_branch}")
      status.success?
    end

    def remove_worktree(dir, branch, state, head)
      forced = state == "MERGED" && head == branch_sha(dir, "HEAD")
      closed, error = close_pane(dir, false)
      $stderr.print(error) unless error.empty?
      return warn("#{@program}: #{dir}: pane close failed, worktree kept") unless closed

      run_worktree_remove(dir)
      git_showing_errors(*artefact_exclusion, "worktree", "remove", dir)
      git_showing_errors("branch", forced ? "-D" : "-d", branch)
    end

    # nil when every removal step succeeded, else the first failure.
    def removal_failure(dir, branch)
      error = remove_helper(dir) ||
              git_step("git worktree remove", *artefact_exclusion, "worktree", "remove", dir) ||
              git_step("git branch -D", "branch", "-D", branch)
      error && "removal stopped: #{error.strip}"
    end

    def remove_helper(dir)
      return unless File.executable?(REMOVE)

      _, error, status = Open3.capture3(RbConfig.ruby, REMOVE, dir)
      "worktree-remove failed: #{error}" unless status.success?
    end

    # nil when the git command succeeded, else its error text.
    def git_step(name, *arguments)
      _output, error, status = Open3.capture3("git", *arguments)
      "#{name} failed: #{error}" unless status.success?
    end

    # ["-c", "core.excludesFile=<excludes_file>"], put before every status and worktree remove call.
    def artefact_exclusion
      [ "-c", "core.excludesFile=#{excludes_file}" ]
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
      configured, = git("config", "--get", "core.excludesFile")
      return File.expand_path(configured.strip) unless configured.strip.empty?

      config_home = ENV["XDG_CONFIG_HOME"].to_s.empty? ? File.join(Dir.home, ".config") : ENV["XDG_CONFIG_HOME"]
      File.join(config_home, "git", "ignore")
    end

    def git_showing_errors(*arguments)
      _output, error, status = Open3.capture3("git", *arguments)
      $stderr.print(error) unless status.success?
    end

    # [true, stderr] when worktree-pane closed whatever shows dir; [false, stderr] when it refused (a herdr-app
    # change space that stays open), with its reason.
    def close_pane(dir, including_own)
      arguments = including_own ? [ "--including-own" ] : []
      _, stderr, status = Open3.capture3(RbConfig.ruby, PANE, "close", dir, *arguments)
      [ status.success?, stderr ]
    end

    def run_worktree_remove(dir)
      return unless File.executable?(REMOVE)

      Open3.capture2(RbConfig.ruby, REMOVE, dir)
    end

    def git(*arguments)
      Open3.capture2("git", *arguments, err: File::NULL)
    end
  end
end
