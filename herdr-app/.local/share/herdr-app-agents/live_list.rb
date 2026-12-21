require "fileutils"
require "json"
require "tempfile"
require "time"

module HerdrAppAgents
  # The live list of one core: per terminal one streak of refreshes that saw a live agent there, and the refresh
  # periods: runs of refreshes with no gap over STALE between two of them.
  class LiveList
    PRUNE = 30 * 86_400 # seconds: a streak or refresh period that ended longer ago than this is dropped
    STALE = 3_600       # seconds: a newest refresh this far before the shutdown moment means the hooks broke

    #: (String path) -> void
    def initialize(path)
      @path = path
    end

    # Under a blocking flock on the lock file beside the list. Does nothing when at is before the newest refresh,
    # or when caller is not among terminals (a core tearing down no longer lists its agents as live). Opens a
    # streak for each terminal that has none or a missed one, marks each open streak not in terminals as missed
    # at at, adds at to the refresh periods, and drops streaks and periods that ended more than PRUNE before at.
    # Writes atomically. An unreadable file restarts empty.
    #: (Array[String] terminals, at: Time, caller: String) -> void
    def refresh(terminals, at:, caller:)
      return unless terminals.include?(caller)

      locked do
        state = read || { refreshed_at: at, streaks: {}, periods: [] }
        write(at, advance(state[:streaks], terminals, at), extend_periods(state[:periods], at)) unless state[:refreshed_at] > at
      end
    end

    # Whether a refresh wrote the file; it may still be unreadable.
    #: -> bool
    def exist?
      File.exist?(@path)
    end

    # Terminals live at shutdown: since before started_at and not missed before it. nil when the file is missing or
    # unreadable, when no streak began before started_at, or when moment is set and the newest refresh before
    # started_at lies more than STALE before moment. A refresh in the new core run never makes a stale list fresh.
    #: (Time started_at, moment: Time?) -> Array[String]?
    def live_at(started_at, moment:)
      state = read
      return unless state && state[:streaks].values.any? { |streak| streak[:since] < started_at }
      return if moment && stale?(state[:periods], started_at, moment)

      state[:streaks].select { |_terminal, streak| live?(streak, started_at) }.keys
    end

    private

    #: (Hash[Symbol, Time?] streak, Time started_at) -> bool
    def live?(streak, started_at)
      streak[:since] < started_at && (streak[:missed_at].nil? || streak[:missed_at] >= started_at)
    end

    # Judges the newest refresh before started_at. A period that spans started_at has one within STALE before it,
    # and moment is before started_at, so that period is never stale.
    #: (Array[[Time, Time]] periods, Time started_at, Time moment) -> bool
    def stale?(periods, started_at, moment)
      _first, last = periods.reverse.find { |first, _last| first < started_at }
      last.nil? || [ last, started_at ].min < moment - STALE
    end

    #: (Hash[String, Hash[Symbol, Time?]] streaks, Array[String] terminals, Time at) -> Hash[String, Hash[Symbol, Time?]]
    def advance(streaks, terminals, at)
      streaks.each { |terminal, streak| streak[:missed_at] ||= at unless terminals.include?(terminal) }
      terminals.each do |terminal|
        streaks[terminal] = { since: at, missed_at: nil } if streaks[terminal].nil? || streaks[terminal][:missed_at]
      end
      streaks.reject { |_terminal, streak| streak[:missed_at] && streak[:missed_at] < at - PRUNE }
    end

    # Lengthens the newest period to at, or opens a new one when at lies more than STALE after it.
    #: (Array[[Time, Time]] periods, Time at) -> Array[[Time, Time]]
    def extend_periods(periods, at)
      kept = periods.reject { |_first, last| last < at - PRUNE }
      return kept + [ [ at, at ] ] if kept.empty? || at - kept.last.last > STALE

      kept[0...-1] + [ [ kept.last.first, at ] ]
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
      refreshed_at = Time.iso8601(fields.fetch("refreshed_at"))
      { refreshed_at: refreshed_at, periods: parse_periods(fields["periods"], refreshed_at),
        streaks: fields.fetch("streaks").to_h { |terminal, streak| [ terminal, parse(streak) ] } }
    rescue JSON::ParserError, SystemCallError, KeyError, ArgumentError, TypeError, NoMethodError
      nil
    end

    #: (Hash[String, String?] streak) -> Hash[Symbol, Time?]
    def parse(streak)
      { since: Time.iso8601(streak.fetch("since")), missed_at: streak["missed_at"] && Time.iso8601(streak["missed_at"]) }
    end

    # A file written before refresh periods existed holds one period: its newest refresh.
    #: (Array[Array[String]]? periods, Time refreshed_at) -> Array[[Time, Time]]
    def parse_periods(periods, refreshed_at)
      return [ [ refreshed_at, refreshed_at ] ] if periods.nil?

      periods.map { |first, last| [ Time.iso8601(first), Time.iso8601(last) ] }
    end

    #: (Time at, Hash[String, Hash[Symbol, Time?]] streaks, Array[[Time, Time]] periods) -> void
    def write(at, streaks, periods)
      Tempfile.create([ ".live-list", ".tmp" ], File.dirname(@path)) do |file|
        file.chmod(0o600)
        file.write(JSON.generate("refreshed_at" => stamp(at), "streaks" => streaks.transform_values { |streak| dump(streak) },
                                 "periods" => periods.map { |pair| pair.map { |time| stamp(time) } }))
        file.close
        File.rename(file.path, @path)
      end
    end

    #: (Hash[Symbol, Time?] streak) -> Hash[String, String?]
    def dump(streak)
      { "since" => stamp(streak[:since]), "missed_at" => streak[:missed_at] && stamp(streak[:missed_at]) }
    end

    #: (Time time) -> String
    def stamp(time)
      time.utc.iso8601(3)
    end
  end
end
