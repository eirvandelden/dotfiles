require "fileutils"
require "tmpdir"

module WorktreeTools
  # <git-common-dir>/herdr-app/worktree-<core>.<terminal>: one line, the real path of the worktree that
  # worktree-create last made or reused in one terminal of one core. herdr-app-follow reads it to open lazygit
  # and yazi on that worktree.
  class WorktreeRecord
    SAFE_NAME = /\A[A-Za-z0-9][A-Za-z0-9_-]{0,63}\z/
    DEFAULT_CORE = "default".freeze

    # The record of the herdr-app terminal this process runs in; nil outside herdr-app, or when the core or
    # terminal name could escape the herdr-app folder.
    #: (String common_dir, ?Hash[String, String] env) -> WorktreeRecord?
    def self.own(common_dir, env = ENV)
      of(common_dir, env.fetch("HC_TERMINAL_ID", ""), env)
    end

    # The record of terminal in the core of env (HC_SESSION, else default); nil when the core or terminal name
    # could escape the herdr-app folder.
    #: (String common_dir, String terminal, ?Hash[String, String] env) -> WorktreeRecord?
    def self.of(common_dir, terminal, env = ENV)
      core = env.fetch("HC_SESSION", "")
      core = DEFAULT_CORE if core.empty?
      return unless SAFE_NAME.match?(terminal) && SAFE_NAME.match?(core)

      new(common_dir: common_dir, core: core, terminal: terminal)
    end

    # Deletes every record that names worktree's real path; answers how many it deleted. A record it cannot
    # delete stays, with a warning.
    #: (String common_dir, String worktree) -> Integer
    def self.forget(common_dir, worktree)
      target = real(worktree)
      records = Dir.glob(File.join(common_dir, "herdr-app", "worktree-*")).select do |path|
        File.file?(path) && File.read(path).strip == target
      rescue SystemCallError
        false
      end
      records.count { |path| delete(path) }
    end

    # true when path is gone; a deletion error warns and answers false.
    #: (String path) -> bool
    def self.delete(path)
      File.delete(path)
      true
    rescue SystemCallError => error
      warn("worktree record kept: #{error.message}")
      false
    end
    private_class_method :delete

    # The real path of path, or its expanded path when it does not exist.
    #: (String path) -> String
    def self.real(path)
      File.realpath(path)
    rescue SystemCallError
      File.expand_path(path)
    end

    #: (common_dir: String, core: String, terminal: String) -> void
    def initialize(common_dir:, core:, terminal:)
      @path = File.join(common_dir, "herdr-app", "worktree-#{core}.#{terminal}")
    end

    # Temp file and rename, so a reader never sees half a line; the last writer wins.
    #: (String path) -> void
    def write(path)
      FileUtils.mkdir_p(File.dirname(@path))
      temporary = "#{@path}.#{Process.pid}"
      File.write(temporary, "#{self.class.real(path)}\n")
      File.rename(temporary, @path)
    end

    # The recorded path while it is a directory, else nil.
    #: -> String?
    def worktree
      return unless File.file?(@path)

      recorded = File.read(@path).strip
      recorded if File.directory?(recorded)
    end

    # The file's mtime; nil without a file.
    #: -> Time?
    def recorded_at
      File.mtime(@path) if File.file?(@path)
    end
  end
end
