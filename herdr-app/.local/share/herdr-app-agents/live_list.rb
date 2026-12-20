require "fileutils"
require "json"
require "tempfile"
require "time"

module HerdrAppAgents
  # The live list of one core: per terminal one streak of refreshes that saw a live agent there.
  class LiveList
    PRUNE = 30 * 86_400 # seconds: a streak missed longer ago than this is dropped
    STALE = 3_600       # seconds: a newest refresh this far before the shutdown moment means the hooks broke

    #: (String path) -> void
    def initialize(path)
      @path = path
    end

    # Under a blocking flock on the lock file beside the list. Does nothing when at is before the newest refresh,
    # or when caller is not among terminals (a core tearing down no longer lists its agents as live). Opens a
    # streak for each terminal that has none or a missed one, marks each open streak not in terminals as missed
    # at at, and drops streaks missed more than PRUNE before at. Writes atomically. An unreadable file restarts empty.
    #: (Array[String] terminals, at: Time, caller: String) -> void
    def refresh(terminals, at:, caller:)
      return unless terminals.include?(caller)

      locked do
        state = read
        next if state && state[:refreshed_at] > at

        write(at, advance(state ? state[:streaks] : {}, terminals, at))
      end
    end

    # Terminals live at shutdown: since before started_at and not missed before it. nil when the file is missing or
    # unreadable, when no streak began before started_at, or when moment is set and the newest refresh lies more
    # than STALE before it.
    #: (Time started_at, moment: Time?) -> Array[String]?
    def live_at(started_at, moment:)
      state = read
      return unless state

      streaks = state[:streaks]
      return unless streaks.values.any? { |streak| streak[:since] < started_at }
      return if moment && state[:refreshed_at] < moment - STALE

      streaks.select { |_terminal, streak| live?(streak, started_at) }.keys
    end

    private

    #: (Hash[Symbol, Time?] streak, Time started_at) -> bool
    def live?(streak, started_at)
      streak[:since] < started_at && (streak[:missed_at].nil? || streak[:missed_at] >= started_at)
    end

    #: (Hash[String, Hash[Symbol, Time?]] streaks, Array[String] terminals, Time at) -> Hash[String, Hash[Symbol, Time?]]
    def advance(streaks, terminals, at)
      streaks.each { |terminal, streak| streak[:missed_at] ||= at unless terminals.include?(terminal) }
      terminals.each do |terminal|
        streaks[terminal] = { since: at, missed_at: nil } if streaks[terminal].nil? || streaks[terminal][:missed_at]
      end
      streaks.reject { |_terminal, streak| streak[:missed_at] && streak[:missed_at] < at - PRUNE }
    end

    #: () { () -> void } -> void
    def locked(&)
      FileUtils.mkdir_p(File.dirname(@path))
      File.open(@path.sub(/\.json\z/, ".lock"), File::CREAT | File::RDWR, 0o600) do |lock|
        lock.flock(File::LOCK_EX)
        yield
      end
    end

    #: -> Hash[Symbol, untyped]?
    def read
      fields = JSON.parse(File.read(@path))
      { refreshed_at: Time.iso8601(fields.fetch("refreshed_at")),
        streaks: fields.fetch("streaks").to_h { |terminal, streak| [ terminal, parse(streak) ] } }
    rescue JSON::ParserError, SystemCallError, KeyError, ArgumentError, TypeError, NoMethodError
      nil
    end

    #: (Hash[String, String?] streak) -> Hash[Symbol, Time?]
    def parse(streak)
      { since: Time.iso8601(streak.fetch("since")), missed_at: streak["missed_at"] && Time.iso8601(streak["missed_at"]) }
    end

    #: (Time at, Hash[String, Hash[Symbol, Time?]] streaks) -> void
    def write(at, streaks)
      Tempfile.create([ ".live-list", ".tmp" ], File.dirname(@path)) do |file|
        file.chmod(0o600)
        file.write(JSON.generate("refreshed_at" => at.utc.iso8601(3), "streaks" => streaks.transform_values { |streak| dump(streak) }))
        file.close
        File.rename(file.path, @path)
      end
    end

    #: (Hash[Symbol, Time?] streak) -> Hash[String, String?]
    def dump(streak)
      { "since" => streak[:since].utc.iso8601(3), "missed_at" => streak[:missed_at]&.utc&.iso8601(3) }
    end
  end
end
