#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# fleet-status prints one line per personal repository under a code root. gh and ps are stubs on
# PATH: gh answers from <home>/gh/<repo>/<subcommand>, keyed by the repository it runs in.
class FleetStatusTest < Minitest::Test
  CLI = File.expand_path("../agents/.agents/bin/fleet-status", __dir__)
  SESSION = "11111111-2222-4333-8444-555555555555".freeze
  DEAD_SESSION = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee".freeze
  GREEN = [ { workflowName: "ci", conclusion: "success", status: "completed" } ].freeze
  RED = [ { workflowName: "lint", conclusion: "success", status: "completed" },
          { workflowName: "ci", conclusion: "failure", status: "completed" },
          { workflowName: "ci", conclusion: "success", status: "completed" } ].freeze

  def setup
    @home = Dir.mktmpdir("home")
    @root = File.join(@home, "Developer")
    @bin = File.join(@home, "bin")
    FileUtils.mkdir_p([ @root, @bin ])
    install_stubs
    %w[alpha beta gamma].each { |name| repository(name, "eirvandelden") }
    %w[work-one work-two].each { |name| repository(name, "employer") }
    answer("alpha", "run", GREEN)
    answer("beta", "run", RED)
    answer("gamma", "run", GREEN)
    %w[alpha beta gamma].each { |name| answer(name, "pr", []) }
    answer("beta", "pr", [ { number: 1 }, { number: 2 } ])
  end

  def teardown
    FileUtils.rm_rf(@home)
  end

  def test_lists_personal_repositories_with_ci_state
    stdout, stderr, status = fleet

    assert(status.success?, stderr)
    assert_equal(%w[alpha beta gamma], stdout.lines.drop(1).map { |line| line.split.first })
    assert_match(/\Aalpha\s+green\s+0\b/, line(stdout, "alpha"))
    assert_match(/\Abeta\s+red\s+2\b/, line(stdout, "beta"))
  end

  def test_marks_unknown_cells_when_gh_fails
    FileUtils.touch(File.join(@home, "gh/gamma/fail"))

    stdout, stderr, status = fleet

    assert(status.success?, stderr)
    assert_match(/\Agamma\s+\?\s+\?\s/, line(stdout, "gamma"))
    assert_match(/\Aalpha\s+green/, line(stdout, "alpha"))
    assert_equal(1, stderr.lines.count { |warning| warning.include?("gamma") })
  end

  def test_lists_running_agents_under_the_main_checkout
    worktree = File.join(@root, "alpha/.worktrees/feature")
    system("git", "-C", File.join(@root, "alpha"), "worktree", "add", "-q", "-b", "feature", worktree, exception: true)
    record("default", "t5", SESSION, worktree)
    record("default", "t6", DEAD_SESSION, File.join(@root, "beta"))

    stdout, stderr, status = fleet

    assert(status.success?, stderr)
    assert_match(%r{default/t5}, line(stdout, "alpha"))
    refute_match(/t6/, stdout)
    assert_match(/\Aalpha\s+green\s+0\s+1\b/, line(stdout, "alpha"))
  end

  def test_campaign_mode_adds_ledger_columns
    ledger("release", [ entry("alpha", "awaiting_acceptance", nil), entry("gamma", "dropped", "not wanted") ])

    stdout, stderr, status = fleet("--campaign", "release")

    assert(status.success?, stderr)
    assert_equal(%w[alpha gamma], stdout.lines.drop(1).map { |row| row.split.first })
    assert_match(/awaiting_acceptance\s+WAITING\z/, line(stdout, "alpha"))
    assert_match(/dropped\s+not wanted\z/, line(stdout, "gamma"))
    assert_match(/\Arepo\s+ci\s+prs\s+worktrees\s+changes\s+agents\s+status\s+reason\s+waiting\z/, stdout.lines.first.strip)
  end

  private

  def fleet(*arguments)
    environment = { "HOME" => @home, "PATH" => "#{@bin}:#{ENV.fetch('PATH')}", "XDG_STATE_HOME" => File.join(@home, "state"),
                    "PS_BIN" => File.join(@bin, "ps"), "GH_ANSWERS" => File.join(@home, "gh") }
    Open3.capture3(environment, CLI, "--root", @root, *arguments)
  end

  def line(stdout, name) = stdout.lines.find { |row| row.start_with?("#{name} ") }.strip

  def repository(name, owner)
    path = File.join(@root, name)
    FileUtils.mkdir_p(path)
    system("git", "init", "-q", "-b", "main", path, exception: true)
    system("git", "-C", path, "remote", "add", "origin", "git@github.com:#{owner}/#{name}.git", exception: true)
    system("git", "-C", path, "-c", "user.name=T", "-c", "user.email=t@example.com", "commit", "-q", "--allow-empty", "-m", "init", exception: true)
  end

  def answer(name, kind, data)
    folder = File.join(@home, "gh", name)
    FileUtils.mkdir_p(folder)
    File.write(File.join(folder, kind), JSON.generate(data))
  end

  def record(core, terminal, session, cwd)
    folder = File.join(@home, "state/herdr-app/agents", core)
    FileUtils.mkdir_p(folder)
    fields = { core: core, terminal: terminal, kind: "claude", session_id: session, cwd: File.realpath(cwd),
               transcript_path: "/tmp/none.jsonl", flags: [], recorded_at: "2026-12-19T10:00:00.000Z", resumed_at: nil }
    File.write(File.join(folder, "#{terminal}.json"), JSON.generate(fields))
  end

  def entry(name, status, reason)
    { "path" => File.join(@root, name), "name" => "eirvandelden/#{name}", "status" => status, "paused" => nil,
      "reason" => reason, "terminal" => nil, "head" => nil, "pr" => nil }
  end

  def ledger(slug, entries)
    folder = File.join(@home, ".agents/campaigns", slug)
    FileUtils.mkdir_p(folder)
    File.write(File.join(folder, "ledger.json"), JSON.generate("slug" => slug, "mode" => "own_plans", "fixes_ci" => false,
                                                                 "limit" => 10, "entries" => entries, "questions" => [], "offer" => nil))
  end

  def install_stubs
    File.write(File.join(@bin, "gh"), <<~SH)
      #!/bin/sh
      dir="$GH_ANSWERS/$(basename "$PWD")"
      [ -e "$dir/fail" ] && { echo "gh: network down" >&2; exit 1; }
      cat "$dir/$1"
    SH
    File.write(File.join(@bin, "ps"), "#!/bin/sh\necho \"4242 1 claude --resume #{SESSION}\"\n")
    FileUtils.chmod(0o755, [ File.join(@bin, "gh"), File.join(@bin, "ps") ])
  end
end
