require "json"
require "time"
require_relative "agent_record"
require_relative "command_line"
require_relative "core"

module HerdrAppAgents
  # The Claude process file of one running Claude process: <claude home>/sessions/<pid>.json.
  class ClaudeProcess
    #: (Integer? pid, ?home: String) -> void
    def initialize(pid, home: ENV.fetch("CLAUDE_CONFIG_DIR", File.expand_path("~/.claude")))
      @pid = pid
      @home = home
    end

    # An agent record of kind claude, or nil unless all hold: state.address?(terminal) and
    # state.interactive?("claude"); the file's pid equals pid, kind is "interactive", entrypoint is "cli";
    # sessionId matches AgentRecord::SESSION_ID; exactly one <home>/projects/*/<sessionId>.jsonl exists.
    # cwd from state.cwd, flags from AgentRecord.flags_of("claude", state.foreground_argv); built through AgentRecord.parse.
    #: (core: String, terminal: String, state: TerminalState, now: Time) -> AgentRecord?
    def record(core:, terminal:, state:, now:)
      return unless @pid && state.address?(terminal) && state.interactive?("claude")

      file = process_file
      transcript = file && transcript_of(file["sessionId"])
      return unless transcript

      AgentRecord.parse(JSON.generate(
        "core" => core, "terminal" => terminal, "kind" => "claude", "session_id" => file["sessionId"], "cwd" => state.cwd,
        "transcript_path" => transcript, "flags" => AgentRecord.flags_of("claude", state.foreground_argv),
        "recorded_at" => now.utc.iso8601(3), "resumed_at" => nil
      ))
    rescue Refusal
      nil
    end

    private

    #: -> Hash[String, untyped]?
    def process_file
      file = JSON.parse(File.read(File.join(@home, "sessions", "#{@pid}.json")))
      file if file.is_a?(Hash) && file["pid"] == @pid && file["kind"] == "interactive" && file["entrypoint"] == "cli"
    rescue JSON::ParserError, SystemCallError
      nil
    end

    #: (untyped session_id) -> String?
    def transcript_of(session_id)
      return unless session_id.is_a?(String) && AgentRecord::SESSION_ID.match?(session_id)

      found = Dir.glob(File.join(@home, "projects", "*", "#{session_id}.jsonl"))
      found.first if found.one?
    end
  end
end
