require "common"
require "removal"
require "json"
require "open3"

module WorktreeTools
  # Removes the worktrees under .worktrees/ whose work has merged. Run it from the repository root.
  # Untracked files under docs/changes/ count as clean: they are local change artefacts. Git keeps
  # the final say, since the status and the removal both run with that exclusion and no --force.
  class Sweep
    include Helpers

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
      @removal = Removal.new(program)
    end

    #: (default_branch: String, ?keep: Array[String]) -> void
    def run(default_branch:, keep: [])
      kept = keep.map { |path| File.realpath(path) }
      Dir.glob(".worktrees/*/").each do |dir|
        trimmed = dir.chomp("/")
        sweep_one(trimmed, default_branch) unless kept.include?(File.realpath(trimmed))
      end
    end

    # Why git could not remove the admin directory of the worktree at dir, or nil when it can.
    #: (String dir) -> String?
    def write_blocker(dir)
      @removal.write_blocker(dir)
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
      closed, error = @removal.close_pane(dir, including_own)
      return "pane close failed: #{error.strip}" unless closed

      @removal.failure(dir, branch)
    end

    private

    def sweep_one(dir, default_branch)
      return unless clean?(dir)

      branch = worktree_branch(dir)
      return warn("#{@program}: #{dir}: detached HEAD, left alone") if branch == "HEAD"

      state, head = pr_state_and_head(branch)
      return if fresh?(dir, branch, state, default_branch)
      return @removal.sweep(dir, branch, forced: true) if merged_at_head?(dir, state, head)

      @removal.sweep(dir, branch, forced: false) if reached_main?(dir, branch, state, default_branch)
    end

    def merged_at_head?(dir, state, head)
      state == "MERGED" && head == branch_sha(dir, "HEAD")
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
    def reached_main?(dir, branch, state, default_branch)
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
      output, = git(*@removal.artefact_exclusion, "-C", dir, "status", "--porcelain")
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

    def git(*arguments)
      Open3.capture2("git", *arguments, err: File::NULL)
    end
  end
end
