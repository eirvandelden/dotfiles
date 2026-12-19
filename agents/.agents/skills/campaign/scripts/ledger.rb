# One campaign's ledger: which personal repositories a cross-repository change covers, where each
# stands, the worker questions and the plans offered to Etienne. It lives in
# ~/.agents/campaigns/<slug>/ledger.json, outside every repository. Every write holds a flock and
# replaces the file by rename, so the ledger is never half-written.
require "digest"
require "fileutils"
require "json"
require "open3"
require "time"
require_relative "../../../../../claude/.claude/hooks/remote_matcher"
require_relative "../../plan/scripts/plan_critique"
require_relative "../../plan/scripts/plan_metadata"

module Campaign
  class Refusal < StandardError; end

  class Ledger
    STATUSES = %i[queued adopted planning awaiting_acceptance delivering ready fixing_ci blocked_ci merged dropped].freeze
    HOLDING = %i[adopted planning awaiting_acceptance delivering fixing_ci].freeze # count toward the limit
    CLOSED = %i[merged dropped].freeze
    SHA = /\A\h{40}\z/
    ORIGIN = %r{github\.com[:/]([^/\s]+)/([^/\s]+?)(?:\.git)?\z}
    TRANSITIONS = {
      queued: %i[planning fixing_ci dropped],
      adopted: %i[planning delivering dropped],
      planning: %i[awaiting_acceptance delivering fixing_ci dropped],
      awaiting_acceptance: %i[delivering dropped],
      delivering: %i[ready fixing_ci dropped],
      ready: %i[delivering merged fixing_ci dropped],
      fixing_ci: %i[queued planning delivering ready blocked_ci dropped],
      blocked_ci: %i[dropped],
      merged: [],
      dropped: []
    }.freeze
    RESUMABLE = %i[queued planning delivering ready].freeze

    Entry = Data.define(
      :path,      #: String
      :name,      #: String
      :status,    #: Symbol
      :paused,    #: Symbol?
      :reason,    #: String?
      :terminal,  #: String?
      :head,      #: String?
      :pr         #: Integer?
    )
    Question = Data.define(
      :key,    #: String
      :repos,  #: Array[String]
      :text,   #: String
      :answer  #: String?
    )
    Offer = Data.define(
      :repos,   #: Array[String]
      :digests  #: Hash[String, String]
    )

    # Refuses an existing slug or a non-personal repository. mode is :reference or :own_plans.
    # fixes_ci: true marks a campaign whose own change fixes CI: its entries never enter fixing_ci.
    # Adopted entries may exceed the limit; new dispatches then wait.
    #: (String slug, repos: Array[String], mode: Symbol, ?fixes_ci: bool, ?adopted: Hash[String, String], ?limit: Integer, ?root: String) -> Ledger
    def self.create(slug, repos:, mode:, fixes_ci: false, adopted: {}, limit: 10, root: default_root)
      raise Refusal, "unknown mode #{mode}" unless %i[reference own_plans].include?(mode)
      raise Refusal, "campaign #{slug} already exists" if File.exist?(path_for(slug, root))

      ledger = new(slug, root)
      ledger.start(repos, mode, fixes_ci, adopted, limit)
      ledger
    end

    #: (String slug, ?root: String) -> Ledger
    def self.open(slug, root: default_root)
      raise Refusal, "no campaign #{slug}" unless File.exist?(path_for(slug, root))

      new(slug, root)
    end

    # True when an open campaign holds an entry for this origin and branch, and when a ledger for the
    # branch exists but cannot be read: the merge gate fails closed.
    #: (String origin, String branch, ?root: String) -> bool
    def self.campaign_branch?(origin, branch, root: default_root)
      match = origin.match(ORIGIN)
      return false unless match

      Dir.glob(File.join(root, branch, "ledger.json")).any? { |file| open_entry?(file, match.captures.join("/")) }
    end

    #: (String file, String name) -> bool
    def self.open_entry?(file, name)
      JSON.parse(File.read(file))["entries"].any? { |entry| entry["name"] == name && !CLOSED.include?(entry["status"].to_sym) }
    rescue JSON::ParserError, SystemCallError, TypeError, NoMethodError
      true
    end
    private_class_method :open_entry?

    # Read at call time, so a changed HOME is honoured.
    #: -> String
    def self.default_root = File.join(Dir.home, ".agents/campaigns")

    #: (String slug, String root) -> String
    def self.path_for(slug, root) = File.join(root, slug, "ledger.json")

    #: (String slug, String root) -> void
    def initialize(slug, root)
      @slug = slug
      @file = self.class.path_for(slug, root)
    end

    #: (Array[String] repos, Symbol mode, bool fixes_ci, Hash[String, String] adopted, Integer limit) -> void
    def start(repos, mode, fixes_ci, adopted, limit)
      entries = repos.map { |path| new_entry(path, adopted[path]) }
      raise Refusal, "no repositories" if entries.empty?

      FileUtils.mkdir_p(File.dirname(@file))
      transaction do |_|
        { "slug" => @slug, "mode" => mode.to_s, "fixes_ci" => fixes_ci, "limit" => limit, "entries" => entries,
          "questions" => [], "offer" => nil }
      end
    end

    #: -> Array[Entry]
    def entries = read["entries"].map { |hash| entry_from(hash) }

    #: -> Array[Question]
    def questions = read["questions"].map { |hash| question_from(hash) }

    # Refuses a transition outside the table, a new holder beyond the limit, ready without a 40-hex
    # head, fixing_ci returning anywhere but its paused status, dropped or blocked_ci without a reason.
    # pr records the pull request number, as on the move to ready.
    #: (String repo, to: Symbol, ?terminal: String?, ?head: String?, ?reason: String?, ?pr: Integer?) -> Entry
    def move(repo, to:, terminal: nil, head: nil, reason: nil, pr: nil)
      to = to.to_sym
      transaction do |data|
        entry = locate(data, repo)
        check_move(data, entry, to, head, reason)
        apply(entry, to, { "terminal" => terminal, "head" => head, "reason" => reason, "pr" => pr }.compact)
        data
      end
      entry_from(locate(read, repo))
    end

    # Adds the repository to the open question with this key, or opens a new one.
    #: (String repo, String key, String text) -> Question
    def ask(repo, key, text)
      question = nil
      transaction do |data|
        name = locate(data, repo)["name"]
        question = data["questions"].find { |item| item["key"] == key && item["answer"].nil? }
        question ? question["repos"] |= [ name ] : data["questions"] << (question = { "key" => key, "repos" => [ name ], "text" => text, "answer" => nil })
        data
      end
      question_from(question)
    end

    # Records the answer; returns the question with every asking repository.
    #: (String key, String answer) -> Question
    def answer(key, answer)
      question = nil
      transaction do |data|
        question = data["questions"].find { |item| item["key"] == key && item["answer"].nil? }
        raise Refusal, "no open question #{key}" unless question

        question["answer"] = answer
        data
      end
      question_from(question)
    end

    # Records the plans shown to Etienne in one batch, each with the sha256 of its plan.md and of
    # that plan.md with an accepted status, which a retry after a failed push recognises.
    #: (Array[String] repos) -> Offer
    def offer(repos)
      offer = nil
      transaction do |data|
        texts = repos.to_h { |repo| offered_text(locate(data, repo)) }
        digests = texts.transform_values { |text| Digest::SHA256.hexdigest(text) }
        data["offer"] = { "repos" => digests.keys, "digests" => digests, "accepted_digests" => texts.transform_values { |text| accepted_digest(text) } }
        offer = Offer.new(repos: digests.keys, digests: digests)
        data
      end
      offer
    end

    # Accepts the named entries, or every entry of the last offer still awaiting acceptance when names
    # is empty. A name matches an entry's owner/repo, or a bare repo name that is unique in the ledger;
    # an ambiguous name is refused with its candidates. Refuses an entry outside the last offer or whose
    # plan digest changed. For each in turn: writes "Status: accepted (<date>)", runs commit-plan in its
    # worktree, pushes, and moves it from awaiting_acceptance to delivering. A refused commit-plan
    # restores the plan, so a retry finds the offered digest. A plan that already holds the offered
    # text with an accepted status was committed by an earlier accept: a retry only pushes and moves it.
    #: (?Array[String] names, ?shell: untyped) -> Array[Entry]
    def accept(names = [], shell: Shell.new)
      accepted_targets(read, names).map do |entry, committed|
        accept_entry(entry, shell, committed)
        move(entry["name"], to: :delivering)
      end
    end

    # Runs commands in a directory; replaced in tests.
    class Shell
      #: (String dir, *String command) -> [String, String, bool]
      def call(dir, *command)
        stdout, stderr, status = Open3.capture3(*command, chdir: dir)
        [ stdout, stderr, status.success? ]
      end
    end

    private

    def new_entry(path, terminal)
      origin, _error, ok = Open3.capture3("git", "-C", path, "remote", "get-url", "origin")
      raise Refusal, "#{path} has no origin" unless ok.success?
      raise Refusal, "#{path} is not a personal repository" unless RemoteMatcher.personal?(origin.strip)

      { "path" => File.expand_path(path), "name" => origin.strip.match(ORIGIN).captures.join("/"),
        "status" => (terminal ? "adopted" : "queued"), "paused" => nil, "reason" => nil, "terminal" => terminal,
        "head" => nil, "pr" => nil }
    end

    def locate(data, repo)
      list = data["entries"]
      found = list.select { |entry| [ entry["path"], entry["name"] ].include?(repo) }
      found = list.select { |entry| entry["name"].split("/").last == repo } if found.empty?
      raise Refusal, "no entry #{repo}" if found.empty?
      raise Refusal, "#{repo} is ambiguous: #{found.map { |entry| entry['name'] }.join(', ')}" if found.size > 1

      found.first
    end

    def check_move(data, entry, to, head, reason)
      from = entry["status"].to_sym
      raise Refusal, "#{entry['name']}: #{from} cannot move to #{to}" unless TRANSITIONS.fetch(from).include?(to)
      raise Refusal, "#{entry['name']}: this campaign fixes CI, so no entry enters fixing_ci" if to == :fixing_ci && data["fixes_ci"]
      raise Refusal, "#{entry['name']}: fixing_ci returns only to #{entry['paused']}" if from == :fixing_ci && RESUMABLE.include?(to) && to.to_s != entry["paused"]
      raise Refusal, "#{entry['name']}: ready needs the 40-hex PR head" if to == :ready && !head.to_s.match?(SHA)
      raise Refusal, "#{entry['name']}: #{to} needs a reason" if %i[dropped blocked_ci].include?(to) && reason.to_s.strip.empty?
      raise Refusal, "#{entry['name']}: the limit of #{data['limit']} workers is reached" if new_holder?(from, to) && holders(data) >= data["limit"]
    end

    def new_holder?(from, to) = HOLDING.include?(to) && !HOLDING.include?(from)

    def holders(data) = data["entries"].count { |entry| HOLDING.include?(entry["status"].to_sym) }

    def apply(entry, to, fields)
      entry["paused"] = entry["status"] if to == :fixing_ci
      entry["status"] = to.to_s
      entry.update(fields)
    end

    def offered_text(entry)
      raise Refusal, "#{entry['name']} is not awaiting acceptance" unless entry["status"] == "awaiting_acceptance"

      text = File.read(plan_path(entry))
      problems = PlanCritique.problems(text)
      raise Refusal, "#{entry['name']}: critique is open: #{problems.first}" unless problems.empty?

      [ entry["name"], text ]
    end

    def accepted_digest(text) = Digest::SHA256.hexdigest(with_status(text, "accepted"))

    def worktree_path(entry) = File.join(entry["path"], ".worktrees", @slug)

    def plan_path(entry) = File.join(worktree_path(entry), "docs/changes", @slug, "plan.md")

    def accepted_targets(data, names)
      offer = data["offer"] or raise Refusal, "nothing was offered to Etienne"
      targets = names.empty? ? offered_waiting(data, offer) : names.map { |name| locate(data, name) }
      targets.map do |entry|
        raise Refusal, "#{entry['name']} is not in the last offer" unless offer["repos"].include?(entry["name"])

        [ entry, committed?(entry, offer) ]
      end
    end

    # False for the offered draft, true for that draft with an accepted status; refuses any other text.
    def committed?(entry, offer)
      text = File.read(plan_path(entry))
      return false if Digest::SHA256.hexdigest(text) == offer["digests"][entry["name"]]
      return true if PlanMetadata.accepted?(text) && accepted_digest(text) == offer.dig("accepted_digests", entry["name"])

      raise Refusal, "#{entry['name']}: plan.md changed since it was offered"
    end

    def offered_waiting(data, offer)
      offer["repos"].map { |name| locate(data, name) }.select { |entry| entry["status"] == "awaiting_acceptance" }
    end

    def accept_entry(entry, shell, committed)
      file = plan_path(entry)
      worktree = worktree_path(entry)
      commit_accepted(entry, shell, file, worktree) unless committed && shell.call(worktree, "git", "diff", "--quiet", "HEAD", "--", file).last
      run(entry, shell, worktree, *%w[git push -u origin HEAD])
    end

    def commit_accepted(entry, shell, file, worktree)
      draft = File.read(file)
      write_accepted(file)
      run(entry, shell, worktree, File.expand_path("../../plan/scripts/commit-plan", __dir__))
    rescue Refusal
      File.write(file, draft)
      raise
    end

    def run(entry, shell, worktree, *command)
      out, err, ok = shell.call(worktree, *command)
      raise Refusal, "#{entry['name']}: #{command.join(' ')} failed: #{(err.empty? ? out : err).strip}" unless ok
    end

    def write_accepted(file) = File.write(file, with_status(File.read(file), "accepted (#{Time.now.strftime('%Y-%m-%d')})"))

    def with_status(text, status)
      header = PlanMetadata.header(text)
      text.sub(header, header.sub(/Status: [^.\n]*/, "Status: #{status}"))
    end

    def entry_from(hash)
      Entry.new(path: hash["path"], name: hash["name"], status: hash["status"].to_sym, paused: hash["paused"]&.to_sym,
                reason: hash["reason"], terminal: hash["terminal"], head: hash["head"], pr: hash["pr"])
    end

    def question_from(hash)
      Question.new(key: hash["key"], repos: hash["repos"].dup, text: hash["text"], answer: hash["answer"])
    end

    def read = JSON.parse(File.read(@file))

    # Yields the data under an exclusive lock and stores what the block returns.
    def transaction
      FileUtils.mkdir_p(File.dirname(@file))
      File.open("#{@file}.lock", File::CREAT | File::RDWR) do |lock|
        lock.flock(File::LOCK_EX)
        data = yield(File.exist?(@file) ? read : nil)
        temp = "#{@file}.#{Process.pid}.tmp"
        File.write(temp, JSON.pretty_generate(data))
        File.rename(temp, @file)
      end
    end
  end
end
