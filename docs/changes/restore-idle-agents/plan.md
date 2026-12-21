# Plan: Restore resumes idle agents

Author: Claude (Opus 5.5), with Etienne. Status: accepted (2026-12-20). Type: feature. Delivery: autonomous. Codex: no.

## Problem

`herdr-app-agents restore` resumes only agents whose transcript changed in the 10 minutes before the core stopped. Etienne runs many agents that wait on him for hours. When the core ends — a deliberate stop, an `hc update`, a reboot or logout, or a crash — every agent that sat idle longer than 10 minutes is lost: its terminal comes back as a bare shell and nothing resumes it. On 2026-12-20, 85 `claude` processes ran under the default core; the current rule picked 20. Separately, a live agent whose record hook refused (1 of 81 on 2026-12-20) has no agent record, so restore can never resume it.

## Proposed outcome

After any core stop, `herdr-app-agents restore` resumes every agent that was live in a kept terminal when the core ended, however long it sat idle. A live Claude agent without an agent record gets one, so it can be resumed too. Agents that ended earlier, and terminals that were closed, stay untouched.

## Affected users and systems

- Etienne, after every core stop.
- `herdr-app-agents` (executable `herdr-app/.local/bin/herdr-app-agents`, library `herdr-app/.local/share/herdr-app-agents/`).
- Every Claude and Codex session in herdr-app: their hooks gain a refresh call (`claude/.claude/settings.json`, `codex/.codex/config.toml`).
- `GLOSSARY.md`; `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md`, section "After a core restart".

## Constraints

- The hook commands never fail an agent session and never print on stdout. Failures go to `recorder.log`.
- Never start a core from an agent shell. Hook code never calls `hc server status` or `hc server start`. Restore keeps its `AGENT_ENVIRONMENT` refusal and its socket check (`Core#running?`) before any hc call.
- `ProcessTable#running?` cannot tell which agents are live (only sessions with the id in argv match); it stays a secondary guard only.
- The record store keeps one record per terminal ever seen (694 on 2026-12-20); terminal ids are not reused. Old records stay excluded.
- herdr-app runs on macOS and SteamOS: no platform service.
- Public repository: no work names in the diff.
- Permissions approved: none needed (no dependency, system tool, migration or deploy file).

## In scope

- A per-core live list on disk, refreshed by every Claude and Codex hook call of SessionStart, prompt submit and turn end.
- Restore selects the agents live at the final refresh before the core started, instead of the 10-minute rule.
- The 10-minute rule stays only for a core without a live list, with a warning.
- Adoption of a live Claude agent without an agent record, during a refresh.
- Self-record: a refresh records its own caller from the hook payload when the caller's record is missing or names another session (Claude and Codex).
- A warning for a live terminal on the list without an agent record.
- Glossary and `herdr-app-cores.md` updates.

## Out of scope

- The `hc send` wrapping seen on 2026-12-20 (`<hc from="t2h8">…</hc>` reached 3 of 79 bare shells and zsh failed with `parse error near '\n'`). Deferred: a separate change.
- Adoption of an idle Codex agent without a record: it gets a warning; a Codex agent that fires a hook records itself.
- Starting, stopping or restarting cores; any change to `hc`.
- A SessionEnd hook, an `hc events` watcher, a timer or a launch service.

## Acceptance criteria

- An agent that had not closed itself when the core ended is restored, however long it sat idle: a Claude agent idle for three hours before a reboot is resumed in its own terminal by `herdr-app-agents restore`.
- An agent that closed itself before the core ended is not restored: an agent that ended yesterday, whose terminal stayed open as a bare shell, stays a bare shell.
- A closed terminal is still skipped: restore prints `skipped <core>/<terminal>: terminal is closed`.
- A new agent started in the new core run before restore does not erase the previous run: restore still resumes every agent that was live when the core ended.
- A live Claude agent without an agent record gets one at the next refresh, and restore resumes it after a stop.
- A live terminal on the live list with no agent record (a Codex agent the record hook refused) is skipped with `skipped <core>/<terminal>: no agent record`.
- A Codex agent whose SessionStart record was refused gets a record at its next prompt, and restore resumes it after a stop.
- A terminal whose record names an older session gets the current session's record at its next prompt.
- A core whose live list is missing, or stale (its newest refresh lies more than an hour before the newest transcript write before the core started), is restored by the 10-minute rule, with one warning line naming the core.
- A refresh that fails leaves the agent session untouched: nothing on stdout, exit status 0, one line in `recorder.log`, the previous live list kept.

## Decisions

- "If an agent hadn't closed itself, it should be restored" — the rule every criterion follows; restoring an agent that closed itself after the last refresh is the accepted side of the error.
- Cover deliberate stops (`hc server stop`, `hc update`), reboots and logouts, and core crashes — Etienne loses agents in all three.
- Keep the list of live agents current from the agent hooks (no `hc events` watcher, no timer) — no daemon to keep alive.
- Refresh on every SessionStart, prompt submit and turn end, with no throttle — freshest list; `hc ls` is cheap.
- A core with no live list falls back to the 10-minute rule — safety net if the hooks break.
- Adopt a live Claude agent without an agent record during a refresh, from `~/.claude/sessions/<pid>.json`; Codex gaps only warn — so that agent can be restored; Codex has no per-pid session file.
- Leave the `hc send` tag finding out of this plan — "ignore for now".
- Type: feature — Etienne's choice.
- Delivery: autonomous, without Codex — fresh-Claude critique and Claude-only review.
- Add a self-record from the hook payload and keep Claude process-file adoption (critique round 1) — Codex gaps and stale records heal at the agent's next prompt; adoption still covers an idle Claude agent that fires no hook.
- Design A, a streak per terminal (`since`, `missed_at`) in one live list per core — the only design of three that stays right when Etienne resumes agents by hand before he runs restore.

## Open questions

None.

## Design

### Domain terms

Existing: Agent record, Bare shell, Core, Own core, Terminal, Terminal address, Transcript, Resume line, Hook lineage.

New (written to `GLOSSARY.md` on acceptance):

- **Live list** — `<state>/herdr-app/agents/<core>/.live-list.json`: per terminal in which a refresh saw a live agent, one streak; plus the time of the newest refresh. Avoid: snapshot, heartbeat.
- **Streak** — one run of refreshes that saw a live `claude-code` or `codex` agent in one terminal: `since` (the refresh that first saw it) and `missed_at` (the first later refresh that did not, or null).
- **Refresh** — one hook call that runs `hc ls --json` for the own core, updates its live list and adopts Claude agents. Avoid: sync, poll.
- **Adoption** — a refresh writes an agent record for a live Claude terminal that has no record file, from its Claude process file. It never replaces a record.
- **Self-record** — a refresh run by an agent's own UserPromptSubmit or Stop hook writes that agent's record from the hook payload, through the record path, when its terminal has no record or one that names another session.
- **Claude process file** — `<claude home>/sessions/<pid>.json`, which each running Claude Code process writes, with `pid`, `sessionId`, `kind` and `entrypoint`. `<claude home>` is `CLAUDE_CONFIG_DIR`, else `~/.claude`. Avoid: session file (taken by Agent record's avoid list).
- **Live at shutdown** — a terminal whose streak has `since` before the core started, and no `missed_at` before it.

Changed:

- **Restore window** and **Shutdown moment** — now used only for a core whose live list does not cover the shutdown: missing, unreadable, no streak before the core started, or stale (newest refresh more than `LiveList::STALE` before the shutdown moment).

### Diagrams

```mermaid
classDiagram
  class LiveList { +refresh(terminals, at:, caller:) +live_at(started_at, moment:) }
  class ClaudeProcess { +record(core:, terminal:, state:, now:) }
  class RecordStore { +write() +records() +exclusively() +note() +live_list(core) +recorded?(core, terminal) +session_id(core, terminal) +cores() }
  class Core { +own(env)$ +of_socket()$ +running?() +started_at(now) +terminal(t) +agent_terminals() +resume() }
  class Shutdown { WINDOW = 600; +moment() +running() }
  class TerminalState
  class AgentRecord
  class SessionStart
  RecordStore --> LiveList : builds one per core
  RecordStore --> AgentRecord : loads and writes
  ClaudeProcess --> AgentRecord : builds through parse
  ClaudeProcess --> TerminalState : reads pid, argv, cwd
  Shutdown --> AgentRecord : selects by live terminals or window
  SessionStart --> Core : own(env)
  Core --> TerminalState : hc get
```

```mermaid
stateDiagram-v2
  [*] --> Seen : refresh sees agent (since = at)
  Seen --> Seen : refresh sees agent
  Seen --> Missed : refresh misses it (missed_at = at)
  Missed --> Seen : refresh sees agent again (since = at, missed_at = null)
```

Refresh (SessionStart, UserPromptSubmit, Stop):

```mermaid
sequenceDiagram
  participant Hook as herdr-app-agents refresh
  participant Core
  participant Store as RecordStore
  participant List as LiveList
  participant Claude as ClaudeProcess
  Hook ->> Core : Core.own(ENV), running? (socket only)
  Hook ->> Hook : at = now, taken before hc ls
  Hook ->> Core : agent_terminals (one hc ls --json)
  Hook ->> Store : live_list(core)
  Hook ->> List : refresh(terminals, at:, caller: HC_TERMINAL_ID)
  Hook ->> Store : session_id(core, caller)
  Hook ->> Hook : self-record through SessionStart#record when missing or another session
  loop each claude-code terminal without a record file
    Hook ->> Core : terminal(t) (hc get)
    Hook ->> Claude : record(core:, terminal:, state:, now:)
    Hook ->> Store : write(record) when one comes back
  end
```

Restore, per core:

```mermaid
sequenceDiagram
  participant Restore as herdr-app-agents restore
  participant Core
  participant List as LiveList
  participant Shutdown
  Restore ->> Core : running?, started_at(now)
  Restore ->> List : live_at(started_at, moment: Shutdown#moment)
  List -->> Restore : terminals, or nil (warn once, 10-minute rule)
  Restore ->> Restore : warn "no agent record" per live terminal without a record file
  Restore ->> Shutdown : new(records, started_at:, live:).running
  Restore ->> Core : resume(record) unless ProcessTable#running?
```

### Signatures

`LiveList` (new, `live_list.rb`): the live list of one core; owns its file format, its lock and the streak rules.

```ruby
PRUNE = 30 * 86_400 # seconds: a streak missed longer ago than this is dropped
STALE = 3_600       # seconds: a newest refresh this far before the shutdown moment means the hooks broke

#: (String path) -> void
def initialize(path)

# Under a blocking flock on <core>/.live-list.lock. Does nothing when at is before refreshed_at, or when
# caller is not among terminals (a core tearing down no longer lists its agents as live). Opens a streak (since: at, missed_at: nil) for each terminal that has none or a missed one; sets
# missed_at: at on each open streak not in terminals; drops streaks missed more than PRUNE before at.
# Writes atomically (temp file, mode 0600, rename). An unreadable file restarts from empty.
#: (Array[String] terminals, at: Time, caller: String) -> void
def refresh(terminals, at:, caller:)

# Terminals live at shutdown: since < started_at and (missed_at nil or missed_at >= started_at).
# nil when the file is missing or unreadable, when no streak began before started_at, or when moment
# (Shutdown#moment, the newest transcript write before started_at) is set and refreshed_at < moment - STALE.
#: (Time started_at, moment: Time?) -> Array[String]?
def live_at(started_at, moment:)
```

`ClaudeProcess` (new, `claude_process.rb`): the Claude process file of one running Claude process.

```ruby
#: (Integer? pid, ?home: String) -> void
def initialize(pid, home: ENV.fetch("CLAUDE_CONFIG_DIR", File.expand_path("~/.claude")))

# An agent record of kind claude, or nil unless all hold: state.address?(terminal) and
# state.interactive?("claude"); the file's pid equals pid, kind is "interactive", entrypoint is "cli";
# sessionId matches AgentRecord::SESSION_ID; exactly one <home>/projects/*/<sessionId>.jsonl exists.
# cwd from state.cwd, flags from AgentRecord.flags_of("claude", state.foreground_argv); built through AgentRecord.parse.
#: (core: String, terminal: String, state: TerminalState, now: Time) -> AgentRecord?
def record(core:, terminal:, state:, now:)
```

`Core` (`core.rb`), touched: one herdr-core session, reached through hc.

```ruby
# The core of HC_TERMINAL_SOCKET; Refusal when HC_SESSION is set and names another core.
# Moved from SessionStart#checked_core.
#: (Hash[String, String] env) -> Core
def self.own(env)

# The live terminals of `hc ls --json` whose agent is claude-code or codex and whose address matches
# AgentRecord::TERMINAL, as address => agent. Refusal on an unreadable answer. Never calls hc server.
#: -> Hash[String, String]
def agent_terminals
```

`RecordStore` (`agent_record.rb`), touched: the agent records under `<state>/herdr-app/agents`.

```ruby
#: (String core) -> LiveList
def live_list(core)          # <root>/<core>/.live-list.json; the records glob already skips dot files

#: (String core, String terminal) -> bool
def recorded?(core, terminal) # one File.exist?, no parse

#: (String core, String terminal) -> String?
def session_id(core, terminal) # the record's session id; nil when missing or unreadable

#: -> Array[String]
def cores                     # folder names under root that match Core::NAME
```

`Shutdown` (`shutdown.rb`), touched: the last shutdown of one core.

```ruby
#: (Array[AgentRecord] records, started_at: Time, ?live: Array[String]?) -> void
def initialize(records, started_at:, live: nil)

# With live: records whose terminal is in live and that are not touched_since?(started_at).
# Without live: the existing restore-window rule, unchanged.
#: -> Array[AgentRecord]
def running
```

`SessionStart` (`session_start.rb`), touched: `checked_core` becomes `@cores.own(@env)`. Public interface unchanged.

Executable `herdr-app-agents`:

- `refresh claude|codex` (new): reads the hook payload from stdin (empty on a TTY); returns without `HC_TERMINAL_ID`; `Core.own(ENV)`; returns when `Core#running?` is false; takes `at = Time.now` before `agent_terminals`; `live_list(core).refresh(terminals, at:, caller:)`; self-record: when `session_id(core, caller)` is nil or differs from the payload's `session_id`, runs `SessionStart.new(kind, payload, ENV).record` and writes the result; then adoption for each `claude-code` terminal where `recorded?` is false. One never-fail wrapper, shared with `record`: rescue StandardError, `store.note`, nothing on stdout, exit 0. Each of the three steps has its own rescue, so one failure does not skip the others.
- `record claude|codex`: unchanged, then the same refresh in the same process without the self-record step (the record just ran), in its own rescue, so a refused record still refreshes. The SessionStart hook commands stay byte for byte, so Codex's trust hash for them stays valid.
- `restore`: loops over `store.cores`. Per running core: `live_at(started_at, moment: Shutdown.new(records, started_at:).moment)`; nil warns `herdr-app-agents: core <name> has no live list: using the 10-minute rule`; each live terminal without a record file warns `herdr-app-agents: skipped <core>/<terminal>: no agent record`; `Shutdown.new(records, started_at:, live:)`; the `ProcessTable#running?` check moves from before grouping to the selected records.
- `USAGE` becomes `record claude|codex | refresh claude|codex | restore`.

Hook wiring:

- `claude/.claude/settings.json`: new `UserPromptSubmit` and `Stop` entries, each `"$HOME/.local/bin/herdr-app-agents" refresh claude >/dev/null 2>&1 || true`, timeout 10. (UserPromptSubmit stdout reaches the model context, so the shell redirects too.)
- `codex/.codex/config.toml`: new `[[hooks.UserPromptSubmit]]` and `[[hooks.Stop]]` blocks with `refresh codex`, after checking the Codex hook docs for both events, their matcher rules and their payload fields (`session_id`, `transcript_path`). The `trusted_hash` lines Codex writes into the tracked `[hooks.state]` table after Etienne trusts the new hooks get committed in this change.

Not checked: dotfiles has no Steep setup; signatures are inline `#:` comments, as in the existing files.

### Complexity

- Refresh: 1 `hc ls --json`; 1 flock, 1 read and 1 atomic write of the live list (O(T), T streaks, about 80 bytes each, pruned after 30 days); 1 read of the caller's record; 1 `File.exist?` per live Claude terminal. A self-record adds the record path's 1 `hc get` and 1 `ps`, only when the caller's record is missing or stale. Adoption adds 1 `hc get`, 1 JSON read and 1 glob per Claude terminal without a record file (1 of 81 on 2026-12-20; 0 once adopted). No `ps`, no `hc server`.
- SessionStart: today's 1 `hc get` and 1 `ps`, plus one refresh.
- Restore: unchanged hc calls (1 `hc server status` per running core, 1 `hc get` and at most 1 `hc send` per selected record, 1 `ps` per run), plus 1 live-list read and 1 `File.exist?` per live terminal per core.

### Invariants

1. A hook call never fails and never writes to stdout. Enforced by the shared never-fail wrapper and the hook command's redirect. CLI test: a malformed `hc ls` answer gives empty stdout, exit 0, one `recorder.log` line.
2. Hook code never calls `hc server`. `refresh` reaches hc only through `Core#agent_terminals` and `Core#terminal`, after the socket check. CLI test: the calls log holds only `ls` and `get`; with a stopped core it holds nothing.
3. A refresh in the new core run never removes the previous run's live terminals: it only sets `missed_at` at or after the core start, and `live_at` reads `missed_at >= started_at` as live. Enforced by `LiveList#refresh` and `#live_at`. Unit test.
4. A refresh older than the newest refresh changes nothing; `at` is taken before `hc ls`, so a slow answer never carries a newer time than it saw. Enforced by the guard under the flock in `LiveList#refresh` and the executable's order. Unit test.
5. A refresh whose `hc ls` answer does not list its caller as a live agent changes nothing, so a core tearing down cannot mark every agent missed. Enforced by `LiveList#refresh`. Unit test.
6. A stale live list (newest refresh more than an hour before the shutdown moment) falls back to the 10-minute rule. Enforced by `LiveList#live_at`. Unit and CLI tests.
7. An agent missed by a refresh before shutdown is not restored. Enforced by `LiveList#live_at`. CLI test.
8. A self-record runs only the existing record path (lineage, `interactive?`, field checks), for the caller only. Enforced by the executable. CLI tests.
9. Adoption never replaces a record and writes only for an interactive `cli` Claude whose process file names the terminal's foreground pid. Enforced by `RecordStore#recorded?` in the executable and `ClaudeProcess#record`. Unit and CLI tests.
10. A core whose live list does not cover the shutdown uses the 10-minute rule and gets exactly one warning. Enforced by `live_at` returning nil and the executable. CLI test.
11. The existing restore guards still hold: `AGENT_ENVIRONMENT` refusal, `Core#running?`, `exclusively`, `ProcessTable#running?`, `touched_since?`, bare-shell-only typing. Existing tests stay green.

### Alternatives

- **C — empty mark files** (`<core>/live/<terminal>`, mtime = last sighting; restore takes the newest mark before start with 10 s slack). Lock-free and cheapest. Rejected: when Etienne resumes every agent of the final refresh by hand before restore, their marks move past the start, the moment slides back to an older refresh, and agents that closed themselves get resumed.
- **B — two snapshots** (current and previous, rotated when a kept terminal's shell pid changes). Deepest module, two public methods. Rejected: `hc ls --json` answers `address, agent, cwd, state, status, turn, where`, no pid, so the rotation never fires and the first refresh of the new run erases the old one.
- **A — streaks** chosen.

## Design decisions

- SessionStart refreshes inside `record` rather than through a second hook entry: one Ruby boot, and the existing Codex trust hash stays valid.
- `ProcessTable#running?` moves after the selection, so it filters only the records restore would type.
- Streaks missed more than 30 days ago are pruned, so the live list stays small; such a streak can never be live at a later shutdown.
- The streak lock blocks (no retry loop): the critical section is one small read and write, well inside the hook's 10 s timeout.
- Deviation found in review round 1 (2026-12-21): the stale check `refreshed_at < moment - STALE` failed once any agent in the new core run refreshed before restore, because `refreshed_at` then holds a new-run time. The live list now also keeps refresh periods: runs of refreshes with no gap over `STALE`, pruned after `PRUNE`. `live_at` judges the newest refresh before `started_at` (the end of the newest period that began before it, capped at `started_at`) against `moment - STALE`. A per-streak `seen_at` was rejected: when the new run sees every terminal of the final refresh again, the time of that refresh is lost. A file without valid periods is unreadable and restarts empty. Glossary term added: Refresh period.
- Deviation found in review round 1: `LiveList#exist?` (public, `#: -> bool`) tells restore that a core has a live list, so a core with a live list but no agent records still warns `no agent record` per live terminal.

## Integration points

- `hc ls --json`, `hc get <t> --json` and `hc send` of the own core; `hc server status` only in restore. Probed live on 2026-12-20 in the default core: `{"hidden_finished": 77, "terminals": [{"address": "t117", "agent": "claude-code", "cwd": "…", "state": "live", "status": "done", "turn": 10, "where": "…"}, {"address": "t3x", "agent": "zsh", "cwd": "…", "state": "live", "turn": 0, "where": "…"}]}`. 81 terminals had `agent: claude-code`, with `status` done 57, idle 20, working 4: an idle agent keeps its `agent` value. No Codex terminal was live, so its `agent` value is unverified (step 0).
- Hook payloads of UserPromptSubmit and Stop (Claude and Codex): `session_id` and `transcript_path`, read by the self-record.
- Claude Code's process files (`~/.claude/sessions/<pid>.json`) and transcripts (`~/.claude/projects/*/<id>.jsonl`): undocumented formats, read defensively.
- Claude hooks `SessionStart`, `UserPromptSubmit`, `Stop`; Codex hooks `SessionStart`, `UserPromptSubmit`, `Stop`.

## Files that change

- `herdr-app/.local/share/herdr-app-agents/live_list.rb` — new: `LiveList`.
- `herdr-app/.local/share/herdr-app-agents/claude_process.rb` — new: `ClaudeProcess`.
- `herdr-app/.local/share/herdr-app-agents/core.rb` — `Core.own`, `Core#agent_terminals`.
- `herdr-app/.local/share/herdr-app-agents/agent_record.rb` — `RecordStore#live_list`, `#recorded?`, `#cores`.
- `herdr-app/.local/share/herdr-app-agents/shutdown.rb` — `live:` keyword.
- `herdr-app/.local/share/herdr-app-agents/session_start.rb` — uses `Core.own`.
- `herdr-app/.local/bin/herdr-app-agents` — `refresh`, refresh after `record`, restore per core with the live list, shared never-fail wrapper, usage.
- `claude/.claude/settings.json`, `codex/.codex/config.toml` — the refresh hook entries.
- `test/herdr_app_agents_test.rb`, `test/herdr_app_agents_cli_test.rb`, `test/herdr_app_agents_harness.rb` — tests; the hc stub answers `ls --json`; a fixture Claude home holds `sessions/` and `projects/`.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` — "After a core restart" describes the live list, refresh, adoption and the fallback.
- `GLOSSARY.md` — the new and changed terms.

## Order of work

0. Probe without touching a core's lifecycle: start one throwaway Codex and one throwaway Claude with `hc run --bg --no-parent --no-notify`, read their `hc ls --json` rows (the Codex `agent` value; a just-started Claude listed as `claude-code`, which the caller guard needs at SessionStart), then end both with `hc kill`. Quote the rows in the test harness comment. A different shape is a `Decision needed:` line.
1. Write the acceptance test for the first criterion (`test_restore_resumes_an_agent_idle_for_three_hours`), run it, watch it fail.
2. Harness: the hc stub answers `ls --json`; a fixture Claude home.
3. `Core#agent_terminals` and `Core.own` (moved from `SessionStart`), with unit tests.
4. `LiveList` with unit tests: streak open, miss, reopen, out-of-order refresh, prune, unreadable file, `live_at`.
5. `Shutdown` `live:` keyword; `RecordStore#live_list`, `#recorded?`, `#cores`.
6. Executable `refresh` and refresh after `record`; never-fail wrapper; CLI tests for invariants 1 and 2.
7. Restore through the live list, the fallback warning and the no-record warning; first acceptance test green; remaining acceptance tests.
8. Self-record in `refresh`, then `ClaudeProcess` and adoption, with unit and CLI tests.
9. Hook wiring in Claude and Codex config (check Codex hook docs first). After Etienne trusts the new Codex hooks (a manual step, asked with `AskUserQuestion`), commit the new `trusted_hash` lines.
10. Docs: `herdr-app-cores.md`, `GLOSSARY.md`.
11. `bin/test`, rubocop, shellcheck, markdownlint through lefthook; re-read the diff.
12. Live check in the default core without restarting it: run `herdr-app-agents refresh` from an agent hook (start one throwaway agent), then read `.live-list.json` and compare it with `hc ls --json`. Never stop or restart a core from an agent shell.

## Risks

- A refresh that runs while a stop tears the core down may see agents already gone. The caller guard (invariant 5) drops such an answer when the caller itself is no longer listed live; an answer that still lists the caller but not some others marks those missed. Small: killed agents fire no hooks, and `hc ls` fails once the socket is gone.
- A single agent in a turn longer than an hour, with no other hook activity in the core, makes the list look stale at a crash; restore then uses the 10-minute rule for that core (degraded, never wrong in the other direction).
- An agent that closes itself after the last refresh is resumed once (accepted).
- Restore trusts that a terminal's record names the session that ran there at shutdown. A session whose record hook failed and that never fired a later hook leaves an older record, and restore resumes the older session. The self-record closes this at the next prompt; adoption closes it for an idle Claude terminal without a record.
- Claude's process file and transcript layout are undocumented and may change; adoption then returns nil and restore warns `no agent record`.
- Codex may ask Etienne to trust the two new hook entries once: a manual step. The coordinator asks him with `AskUserQuestion` when that happens.
- `hc ls --json` names a Codex agent `codex`: assumed from the glossary's Busy agent term; the implementer checks it against a live Codex terminal.
- Rejected: a pre-stop snapshot (misses crashes and reboots), a wider window (still misses long idles), a SessionEnd marker (Codex has none; unreliable on kill), an `hc events` watcher and a timer (a daemon to keep alive).

## Proof

- Idle agent restored → `test/herdr_app_agents_cli_test.rb` `test_restore_resumes_an_agent_idle_for_three_hours`
- Agent that closed itself not restored → `test/herdr_app_agents_cli_test.rb` `test_restore_leaves_an_agent_missed_before_the_shutdown`
- Closed terminal skipped → `test/herdr_app_agents_cli_test.rb` `test_restore_names_a_closed_terminal` (existing, run with a live list)
- New run does not erase the previous one → `test/herdr_app_agents_cli_test.rb` `test_restore_keeps_the_previous_run_after_a_refresh_in_the_new_run`
- Claude adoption → `test/herdr_app_agents_cli_test.rb` `test_refresh_adopts_a_claude_terminal_without_a_record` and `test_restore_resumes_an_adopted_claude_agent`
- No agent record warning → `test/herdr_app_agents_cli_test.rb` `test_restore_names_a_live_terminal_without_a_record`
- Fallback → `test/herdr_app_agents_cli_test.rb` `test_restore_uses_the_window_and_warns_once_without_a_live_list`
- Codex self-record → `test/herdr_app_agents_cli_test.rb` `test_refresh_records_a_codex_caller_without_a_record`
- Stale record replaced → `test/herdr_app_agents_cli_test.rb` `test_refresh_replaces_a_record_naming_another_session_of_the_caller`
- Stale list fallback → `test/herdr_app_agents_cli_test.rb` `test_restore_uses_the_window_when_the_live_list_is_stale`
- Failed refresh → `test/herdr_app_agents_cli_test.rb` `test_refresh_survives_a_malformed_hc_answer`
- Invariant: hook code never calls `hc server`, enforced by `refresh` reaching hc only through `Core#agent_terminals` and `Core#terminal` → `test/herdr_app_agents_cli_test.rb` `test_refresh_calls_only_hc_ls_and_get` and `test_refresh_makes_no_hc_call_for_a_stopped_core`
- Invariant: a new-run refresh keeps the previous run's streaks, enforced by `LiveList` → `test/herdr_app_agents_test.rb` `test_live_list_live_at_keeps_streaks_missed_after_the_start`
- Invariant: an older refresh changes nothing, enforced by `LiveList#refresh` → `test/herdr_app_agents_test.rb` `test_live_list_refresh_ignores_an_older_refresh`
- Invariant: an answer without the caller changes nothing, enforced by `LiveList#refresh` → `test/herdr_app_agents_test.rb` `test_live_list_refresh_ignores_an_answer_without_the_caller`
- Invariant: adoption never replaces a record → `test/herdr_app_agents_cli_test.rb` `test_refresh_keeps_an_existing_record`
- Hook wiring → check: `ruby -rjson -e 'JSON.parse(File.read("claude/.claude/settings.json"))'` passes; one throwaway Claude session and one throwaway Codex session in the default core each change `.live-list.json` (step 12 of Order of work).

Per changed file, the unit tests expected:

- `live_list.rb`: `LiveList#refresh opens a streak`, `marks a missed streak`, `reopens a missed streak`, `ignores an older refresh`, `prunes streaks missed over 30 days ago`, `restarts from an unreadable file`, `ignores an answer without the caller`; `LiveList#live_at returns nil without a file`, `returns nil when the newest refresh predates the shutdown moment by over an hour`, `returns nil when no streak began before the start`, `keeps streaks missed after the start`, `drops streaks missed before the start`.
- `claude_process.rb`: `ClaudeProcess#record builds a record from the process file`, `refuses another pid`, `refuses print mode or a non-cli entrypoint`, `refuses a missing or ambiguous transcript`, `refuses a terminal that is not interactive claude`.
- `core.rb`: `Core#agent_terminals keeps live claude-code and codex terminals`, `refuses an unreadable answer`; `Core.own names the socket's core`, `refuses a conflicting HC_SESSION`.
- `agent_record.rb`: `RecordStore#recorded?`, `#session_id reads the record's session or nil`, `#cores lists core folders only`, `#live_list points into the core folder`, `#records skips the live list`.
- `shutdown.rb`: `Shutdown#running with live keeps listed terminals only`, `drops records touched since the start`, `without live keeps the window rule` (existing tests).

Test setup: the existing harness world (hc stub, ps stub, core socket listener) gains an `ls` answer per core and a fixture `CLAUDE_CONFIG_DIR` with `sessions/<pid>.json` and `projects/<dir>/<id>.jsonl`. Times are set by writing streak files and transcript mtimes directly.

---
Domain skills applied: software-design, glossary, diagrams, ruby-style, object-oriented-design.

## Critique

### Round 1 (claude -p --model opus)

- A broken hook leaves the live list stale, not missing, so the 10-minute fallback never fires and restore resumes agents that closed themselves days ago → fixed (`LiveList::STALE`; `live_at` takes `moment:` and returns nil when the newest refresh lies more than an hour before the shutdown moment; acceptance criterion, invariant 6, unit and CLI tests added; a one-hour tolerance instead of the critic's ten minutes, because one long working turn would otherwise trip it)
- Self-records from the hook payload cover Codex and stale records, which process-file adoption misses → fixed (Etienne chose to add the self-record and keep process-file adoption; `refresh claude|codex`, `RecordStore#session_id`, two acceptance criteria, invariant 8, Decision and glossary term added)
- The `hc ls --json` answer shape is assumed, not probed → fixed (the live probe of 2026-12-20 is quoted under Integration points: top-level `agent`, `claude-code`, `state: live`, idle agents keep `agent`; step 0 probes the Codex value and a just-started Claude before the harness is built)
- A refresh during teardown can still mark every agent missed before the start → fixed (`LiveList#refresh` takes `caller:` and ignores an answer that does not list the caller as a live agent; invariant 5 and a unit test added; Risks updated)
- Invariant 4 needs `at` taken before `hc ls`, and Codex writes `trusted_hash` lines into the tracked `config.toml` → fixed (the executable takes `at` before `agent_terminals`, shown in the refresh diagram and invariant 4; step 9 commits the new `trusted_hash` lines after Etienne trusts the hooks)
