# Plan: lazygit and yazi open on the agent's worktree

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-17). Type: feature. Delivery: autonomous. Codex: yes.

## Problem

Etienne often starts a Claude or Codex session in the main checkout, and that session puts its change in a worktree under `.worktrees/<slug>`. When he presses `; g` (lazygit split right) or `; f` (yazi split right) beside that agent, the tool opens on the main checkout, not on the change's worktree. He cannot see the agent's work in lazygit or yazi without navigating to the worktree by hand. No record says which worktree a main-checkout agent works in: the old per-pane record left with the herdr path on 2026-11-18 (commit 968134af).

## Proposed outcome

`; g` and `; f` beside an agent that made or reused a worktree open lazygit and yazi in that worktree, with no extra keystrokes. Where no record applies, both keys behave as today.

## Affected users and systems

- Etienne, in herdr-app, on macOS and SteamOS.
- `worktree-create` (git package): every caller that runs it inside a herdr-app terminal — the `worktree-first` skill, `hand-off-plan` (run from the coordinator's terminal), the `; w n` worktree prompt.
- Worktree removal (`retire` and the sweep): they must drop records that point at the removed worktree.
- `herdr-app/.config/herdr-app/keys.json`: the `; g` and `; f` bindings.
- Claude and Codex agents in herdr-app terminals.

## Constraints

- Personal repository. Keep the design simple; built-ins first. Keys are Dvorak with arrow keys; no hjkl.
- No new dependency. `fzf` and `gum` are not used.
- Follow the helper-script pattern of `; f` (`yazi-column`) and `; w n` in `keys.json` argv.
- A record lives in the git common dir under `herdr-app/`, beside the row records (`stage-panes-<row>`, `plan-pane-<row>`). Nothing lands under `XDG_STATE_HOME`: `test/worktree_create_test.rb` `test_it_records_nothing_per_pane` keeps holding.
- Approved permissions: none needed. The new launcher needs `stow -t "$HOME" herdr-app` after merge; only Etienne runs stow (playbook rule 12). The delivery's live check runs the worktree's script by absolute path, so it needs no stow.
- New scripts have tests (`bin/test`) and pass rubocop or shellcheck. The `keys.json` change is configuration; its proof is a check.

## In scope

- `worktree-create` records, per herdr-app terminal (`HC_TERMINAL_ID`), the latest worktree it made or reused. Claude and Codex callers both.
- A launcher that finds the agent beside it, reads that agent's record, and runs a command (lazygit or yazi-column) in the recorded worktree; else in the pane's folder.
- `; g` and `; f` in `keys.json` run through that launcher.
- Removal of a worktree (retire and sweep) deletes the records that point at it.
- A glossary term for the record.

## Out of scope

- The vs-main gap (lazygit shows only uncommitted changes, not the branch's whole change against main). Split off into its own plan.
- `; shift-g` and `; shift-f` (new tabs): they stay plain `lazygit` and `yazi`.
- A picker over worktrees, and lazygit's built-in Worktrees tab.
- gh-dash and review mods.
- lazygit config (`lazygit/.config/lazygit/config.yml`).
- Running `stow` or reloading herdr-app config.

## Acceptance criteria

- A Claude agent in the main checkout runs `worktree-first` for change `x`. With that agent's pane focused, `; g` opens lazygit in `.worktrees/x`.
- The same agent: `; f` opens yazi in `.worktrees/x`.
- A Codex agent in the main checkout runs `worktree-create y`. `; g` beside it opens lazygit in `.worktrees/y`.
- The coordinator hands off plan `a`, then plan `b`. `; g` beside the coordinator opens `.worktrees/b`.
- A tab holds two agents, one with worktree `a`, one with worktree `b` recorded later. `; g` beside either agent, or beside a shell in that tab, opens `.worktrees/b`: the worktree recorded last in that tab (amended 2026-12-17).
- `; g` in a tab whose agents made no worktree opens lazygit in the pane's folder, as today. So does `; g` in a tab with no agent.
- Change `x` is retired. Its record is gone, and `; g` beside that agent opens the pane's folder.
- `; g` in a change space, whose pane already sits in the worktree, opens that worktree, as today.
- `; shift-g` and `; shift-f` open plain lazygit and yazi in a new tab, as today.

## Decisions

- One plan for the lazygit worktree and vs-main setup — brainstorm decision, later overridden by the split below.
- Stay with lazygit and gh-dash, no review mod — they stay in the terminal and are fully keyboard-driven.
- Split the two gaps into two plans; this plan covers only "lazygit opens on the worktree" — each gap can ship alone.
- Follow the agent's record: `worktree-create` records the worktree per terminal, and the launcher reads the record of the agent beside it — no extra keystrokes, and never the wrong worktree when several changes run at once.
- No record applies (no agent, no worktree, worktree gone): open lazygit in the pane's folder — `; g` never gets worse than today.
- A terminal that made several worktrees keeps only the latest in its record — zero keystrokes; the coordinator's newest hand-off wins.
- Keep `; shift-g` plain — less code; `; g` covers the agent's worktree.
- Two agents in one tab: follow the agent that had focus; when the focused pane is not an agent, the newest record in the tab — matches how `; g` is pressed beside an agent. Superseded on 2026-12-17 by the last decision.
- Clean records on retirement — no stale record files.
- Same rule for yazi `; f` — files and git agree.
- Record for Codex agents too, verified and tested — `; g` beside Codex works the same.
- Deliver autonomously with Codex — Codex critiques the plan and reviews the code.
- Agreed: design A, `herdr-app-follow` with a focus hop to find the source pane — the only design that tells an agent source from a shell source. Its focus hop was dropped on 2026-12-17 by the last decision.
- If the step-1 probe shows the focus hop flickers, resizes panes or lands on the wrong pane: stop before any code and ask Etienne with a `Decision needed:` line — the hop is design A's premise.
- Drop the focus hop: `; g` and `; f` open the newest agent record in the tab, so with two agents in one tab the newest worktree wins (2026-12-17, after two live probes showed that `herdr-app do pane.go` answers ok but never moves focus) — smallest change; the tab rule worked live, and the main-space tabs hold one agent each.

## Open questions

None.

## Design

### Amendment (2026-12-17): no focus hop

Both live probes showed that `herdr-app do pane.go` answers ok but never moves focus, so `Window#neighbour` always answered nil. The hop is removed: `Window#neighbour`, the harness `pane.go` and the source-pane branch of `Follow#folder` go. `Follow#folder` answers the newest fresh record among the agent terminals of the own tab, else nil. `Window#tab_of` and `Window#started_at` stay. No focus moves, so no flicker and no focus-restore invariant. The glossary term **Source pane** goes. The rest of this section is updated to match.

### Domain terms

- **Worktree record** (new) — `<git-common-dir>/herdr-app/worktree-<core>.<terminal>`: one line, the real path of the worktree that `worktree-create` last made or reused in that terminal of that core. `<core>` is `HC_SESSION`, or `default` when it is empty or unset. Avoid: agent record (taken: the XDG session record), pane record.
- Existing: Core, Terminal address, Row record, Files split, Retirement, Change space, Coordinator, Worktree prompt.

### Diagrams

Before: `; g`/`; f` run `lazygit`/`yazi-column` in the pane's folder; `worktree-create` records nothing; removal touches no record.

```mermaid
classDiagram
  class Create { +run!(argv) }
  class Removal { +sweep(dir, branch, forced) +failure(dir, branch) }
  class WorktreeRecord {
    +own(common_dir, env)$ WorktreeRecord?
    +forget(common_dir, worktree)$ Integer
    +write(path)
    +worktree() String?
    +recorded_at() Time?
  }
  class Window { +tab_of(terminal) +started_at(address) }
  class Follow { +folder() String? }
  class herdr_app_follow { <<script>> }
  Create --> WorktreeRecord : write 1
  Removal --> WorktreeRecord : forget 0..n
  herdr_app_follow --> Follow : folder
  Follow --> Window : tab rows, created_ms
  Follow --> WorktreeRecord : read 1..n
```

```mermaid
sequenceDiagram
  participant K as keys.json "; g"
  participant L as herdr-app-follow
  participant F as Follow
  participant W as Window
  participant R as WorktreeRecord
  K->>L: pane.split right, argv [herdr-app-follow, lazygit]
  L->>F: folder
  F->>W: tab_of(own)
  F->>R: the newest fresh record among the tab's agent terminals
  R-->>F: path or nil
  L->>L: chdir(path) when given, exec lazygit
```

### Signatures

`WorktreeTools::WorktreeRecord` (new, `git/.config/git/worktree-tools/lib/worktree_record.rb`) — the worktree one terminal of one core last made or reused.

```ruby
#: (String common_dir, ?Hash[String, String] env) -> WorktreeRecord?
def self.own(common_dir, env = ENV)          # nil outside herdr-app or for an unsafe core or terminal name
#: (String common_dir, String terminal, ?Hash[String, String] env) -> WorktreeRecord?
def self.of(common_dir, terminal, env = ENV) # terminal's record in env's core (HC_SESSION, else default); own and Follow use it
#: (String common_dir, String worktree) -> Integer
def self.forget(common_dir, worktree)        # deletes every record naming worktree's real path; answers the count;
                                             # a record it cannot delete stays, with a warning
#: (String path) -> String
def self.real(path)                          # File.realpath, else the expanded path; Removal reads it before removal
#: (common_dir: String, core: String, terminal: String) -> void
def initialize(common_dir:, core:, terminal:)
#: (String path) -> void
def write(path)                              # temp file and rename; last writer wins
#: -> String?
def worktree                                 # the recorded path while it is a directory, else nil
#: -> Time?
def recorded_at                              # the file's mtime, nil without a file
```

`HerdrAppPane::Window` (`panes.rb`) gets two public methods.

```ruby
#: (String terminal) -> Array[Hash[String, untyped]]
def tab_of(terminal)                         # rows of the terminal's own tab, from its herdr.tab label
```

`Window` also gets `started_at(address) -> Time?` (and `Terminal#created_at`), the terminal's `created_ms` from `hc get`: `Follow` needs it for the stale-record check. Added during implementation; proof: `test_started_at_reads_created_ms` in `test/herdr_app_window_test.rb`.

`HerdrAppPane::Follow` (new, `herdr-app/.local/share/herdr-app-pane/follow.rb`) — picks the folder for a command beside an agent.

```ruby
#: (own: String, common_dir: String?, ?env: Hash[String, String], ?window: Window) -> void
def initialize(own:, common_dir:, env: ENV, window: Window.new)
#: -> String?
def folder   # the newest record among the tab's agent terminals.
             # A record older than its terminal's created_ms is stale and never counts;
             # neither does a record of a terminal without a known created_ms.
             # Refusal or a record that cannot be read (SystemCallError): nil.
```

`herdr-app/.local/bin/herdr-app-follow <command>...` (new, about 10 lines): reads the common dir (nil outside git), asks `Follow#folder`, `chdir`s when it is non-nil, and `exec`s the command. A `SystemCallError` from `chdir` (the worktree vanished or denies access) keeps the original folder. It loads `worktree_record.rb` relative to its real path, as `retirement.rb` loads the worktree-tools lib.

`WorktreeTools::Create#run!`: inside `repository.exclusively`, after `prepare_worktree`, `WorktreeRecord.own(repository.common_dir)&.write(path)`. In every mode (`--no-pane`, `--no-space`, none). A write error warns and never fails the create.

`WorktreeTools::Removal`: `sweep` and `failure` read the common dir and real path before removal, then call `WorktreeRecord.forget` once the directory is gone.

`keys.json`: `; g` argv `["herdr-app-follow", "lazygit"]`; `; f` argv `["herdr-app-follow", "yazi-column"]`. `; shift-g` and `; shift-f` unchanged.

Not checked: dotfiles has no Steepfile or Gemfile, so no Steep check runs; signatures are inline RBS comments only.

### Complexity

- `worktree-create`: one file write and rename, inside the existing lock.
- `; g`/`; f`: a constant ~3 process calls (`git rev-parse`, `hc get`, `herdr-app ls`), plus one `hc get` and one stat per agent terminal with a record, of T records for T terminals in the tab. About 0.2–0.4 s before the tool draws.
- Removal: one read per record in the common dir, R records (usually under 10).

### Invariants

- Only a fresh record of an agent terminal in the own tab counts; none means the pane's folder. Enforced in `Follow#folder`.
- `; g` and `; f` always start their command, never worse than today: a refusal, no git repository or no record runs it in the pane's folder. Enforced by the rescue in `Follow#folder` and the CLI guard.
- The launcher never moves focus (amendment 2026-12-17).
- A shell terminal's record never applies: the tab fallback reads only the records of agent terminals (`app` is `claude-code` or `codex`). Enforced in `Follow#folder`.
- A record written before its terminal started (a reused terminal address) never applies. Enforced in `Follow#folder`: the record's mtime must not be older than the terminal's `created_ms` from `hc get`, and a terminal without a known `created_ms` (no field, or `hc get` refuses) never applies.
- A record names an existing directory, or `worktree` answers nil. Enforced in `WorktreeRecord#worktree`.
- A record file name cannot escape `herdr-app/`: core and terminal match `/\A[A-Za-z0-9][A-Za-z0-9_-]{0,63}\z/`. Enforced in `WorktreeRecord.own`.
- After a retirement or a sweep, no record names the removed worktree. Enforced in `Removal`.
- Nothing is written under `XDG_STATE_HOME`. Existing test `test_it_records_nothing_per_pane`.

### Alternatives

- **Chosen: `herdr-app-follow` + `Follow`, source pane by a focus hop.** Exact: it tells an agent source from a shell source with herdr-app's own neighbour rule. Costs a short focus hop and ~7 calls. Its hop was dropped on 2026-12-17: `pane.go` from the CLI never moves focus. What remains is the tab rule.
- **Rejected: `herdr-app-pane beside` subcommand in `Panes`, source from `ls` row order** (fewest public methods). `Panes` is already 569 lines and would get a second job; nothing confirms that `ls` lists a split right after its source.
- **Rejected: logic in the bin's top-level method, record forgotten in `Removal#close_pane`** (least change). The selection rule gets only a subprocess test, and the record goes before the removal is known to succeed.
- **Rejected for the source pane: `herdr-app status` "agent", resolving in `keys.json`.** `status.agent` has no documented meaning after focus moves and cannot tell a shell source; `keys.json` has no argument templating.

## Design decisions

- Design A agreed by Etienne at the design gate: `herdr-app-follow` and `Follow`, source pane by a focus hop.
- The record key includes the core (`HC_SESSION`, else `default`), as the agent record does: terminal addresses are per core.
- A record is forgotten only after `git worktree remove` left the directory gone, in both `Removal#sweep` and `Removal#failure`; a failed removal keeps the record.
- `worktree-create` writes the record in every opening mode. The worktree prompt (`; w n`) therefore leaves a record for its closed terminal; retirement removes it.
- A record write error warns on stderr and never fails `worktree-create` (for example a read-only `.git` in the Codex sandbox).
- Two agents in one tab: the newest fresh record wins, whichever pane `; g` is pressed beside (amendment 2026-12-17).
- "The newest record in the tab" counts only agent terminals' records, so a tab with no agent opens the pane's folder, as the acceptance criteria say (critique round 1).
- A reused terminal address is detected by comparing the record's mtime with the terminal's `created_ms`; the writer stays unchanged (critique round 1).

## Integration points

- herdr-app CLI: `herdr-app ls`, through `HerdrAppPane::CommandLine` (`HERDR_APP_BIN`, `HC_BIN` for tests).
- hc: `hc get <terminal> --json` for the `herdr.tab` label.
- git: `git rev-parse --path-format=absolute --git-common-dir`.
- Callers of `worktree-create`: the `worktree-first` skill, `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh`, the `; w n` worktree prompt.
- Callers of `Removal`: `lib/sweep.rb` (sweep and `Sweep#retire`), `agents/.agents/skills/finish/scripts/retirement.rb`.
- Stow: the new `herdr-app/.local/bin/herdr-app-follow` and `follow.rb` need `stow -t "$HOME" herdr-app` after merge, by Etienne. `herdr-app-follow` loads the git package's `worktree_record.rb` by real path, so the git package must be stowed too (it already is).

## Files that change

- `git/.config/git/worktree-tools/lib/worktree_record.rb` — new: `WorktreeRecord`.
- `git/.config/git/worktree-tools/worktree-create` — writes the record after the worktree is ready.
- `git/.config/git/worktree-tools/lib/removal.rb` — forgets records of a removed worktree.
- `herdr-app/.local/share/herdr-app-pane/panes.rb` — `Window#tab_of`, `Window#started_at`.
- `herdr-app/.local/share/herdr-app-pane/follow.rb` — new: `Follow`.
- `herdr-app/.local/bin/herdr-app-follow` — new launcher.
- `herdr-app/.config/herdr-app/keys.json` — `; g` and `; f` argv through `herdr-app-follow`.
- `test/herdr_app_harness.rb` — a `created_ms` per terminal in the stub `hc get`.
- Tests: new `test/worktree_record_test.rb`, `test/herdr_app_follow_test.rb`; changed `test/worktree_create_test.rb`, `test/worktree_sweep_test.rb`, `test/finish_retire_test.rb`, `test/herdr_app_window_test.rb`, `test/herdr_app_keys_test.rb`.
- `GLOSSARY.md` — **Worktree record**, written on acceptance by the plan skill; **Source pane** removed again by the amendment.

## Order of work

1. (Done 2026-12-17: failed, see the amendment in `## Design`.) Live probe, before any code, in a throwaway change space in the running default core (no sandbox core): after a right split, `herdr-app do pane.go '{"direction":"left"}'` from the new pane lands on the source pane, for a lone pane, the middle of three, a stacked column and the `right` layout; focus returns with `pane.focus` without a visible flicker or a golden-ratio resize; a zoomed source; and a Codex shell sees `HC_TERMINAL_ID`. Record each result with `delivery-evidence record --kind check`. A failed probe is a `Decision needed:` line, not a workaround.
2. Write the acceptance test `test/herdr_app_follow_test.rb` `test_a_claude_agents_new_worktree_opens_beside_it`: run `worktree-create x` with the agent's `HC_TERMINAL_ID`, then `herdr-app-follow pwd` against the stub harness beside that agent; watch it fail.
3. `WorktreeRecord` with `test/worktree_record_test.rb`.
4. `worktree-create` writes the record; extend `test/worktree_create_test.rb`.
5. `Removal` forgets records; extend `test/worktree_sweep_test.rb` and `test/finish_retire_test.rb`.
6. `Window#tab_of` and `Window#neighbour`, the harness `pane.go`; extend `test/herdr_app_window_test.rb`.
7. `Follow` and `herdr-app-follow`; finish `test/herdr_app_follow_test.rb`; the acceptance test goes green.
8. `keys.json` `; g` and `; f`; update `test/herdr_app_keys_test.rb` `LEADER_MAP`.
9. `bin/test`, rubocop and shellcheck through lefthook; fix everything.
10. Amendment: remove `Window#neighbour`, the harness `pane.go` and the source-pane branch of `Follow#folder`, with their tests; update the two-agent and no-record tests to the tab rule; remove **Source pane** from `GLOSSARY.md`.
11. Live check: in a throwaway change space, run the worktree's `herdr-app-follow` by absolute path from a split beside an agent with a record, and beside one without; record the results.

## Risks

- Two agents in one tab: `; g` opens the newest worktree, also beside the other agent. Accepted on 2026-12-17.
- hc may reuse terminal addresses after a core restart. `Follow` ignores a record older than the terminal's `created_ms`, so a new agent never inherits an old record.
- `herdr-app-follow` reaches into the git package by path: both packages must be stowed. `retirement.rb` already does the same.
- Start-up cost of about 0.2–0.4 s on `; g` and `; f`.
- Rejected: a picker, lazygit's Worktrees tab, the newest worktree without a record, `status.agent`, `ls` row order (see `### Alternatives`).

## Proof

- A Claude agent in the main checkout made worktree `x`; `; g` beside it opens `.worktrees/x` → `test/herdr_app_follow_test.rb` `test_a_claude_agents_new_worktree_opens_beside_it` (chained: `worktree-create`, then `herdr-app-follow`); live: check step 11.
- `; f` beside the same agent opens yazi in `.worktrees/x` → `test/herdr_app_keys_test.rb` `LEADER_MAP` row for `; f` (argv `herdr-app-follow yazi-column`) and `test/herdr_app_follow_test.rb` `test_a_claude_agents_new_worktree_opens_beside_it`.
- A Codex agent's `worktree-create y` opens beside it → `test/herdr_app_follow_test.rb` `test_a_codex_agents_new_worktree_opens_beside_it` (chained, `app` `codex`, named core `work` with the same terminal address as a `default` record); `test/worktree_create_test.rb` `test_records_the_worktree_for_the_calling_terminal`; check: step 1 probe, `HC_TERMINAL_ID` in a Codex shell.
- The coordinator hands off `a`, then `b`; `; g` opens `b` → `test/worktree_create_test.rb` `test_a_second_worktree_replaces_the_terminals_record`.
- Two agents in one tab; the newest record wins beside either agent or a shell → `test/herdr_app_follow_test.rb` `test_the_newest_record_in_the_tab_wins` (named by the implementer; one test per source kind is welcome).
- No record, or no agent in the tab: the pane's folder → `test/herdr_app_follow_test.rb` `test_a_tab_without_records_runs_in_the_pane_folder`, `test_a_shells_record_in_a_tab_without_agents_runs_in_the_pane_folder`, `test_a_record_older_than_its_terminal_runs_in_the_pane_folder`, `test_a_vanished_worktree_runs_in_the_pane_folder`, `test_outside_herdr_app_runs_in_the_pane_folder`, `test_outside_git_runs_in_the_pane_folder`, `test_a_refusal_runs_in_the_pane_folder`.
- Retired change `x` leaves no record → `test/worktree_sweep_test.rb` `test_the_sweep_forgets_the_record_of_a_removed_worktree`, `test/finish_retire_test.rb` `test_retire_forgets_the_record_of_the_retired_worktree`; a failed removal keeps it → `test/worktree_sweep_test.rb` `test_a_kept_worktree_keeps_its_record`.
- `; g` in a change space opens that worktree → `test/herdr_app_follow_test.rb` `test_a_tab_without_records_runs_in_the_pane_folder`; live: check step 11.
- `; shift-g` and `; shift-f` unchanged → check: `bin/test test/herdr_app_keys_test.rb`, their `LEADER_MAP` rows untouched.
- Invariant: the launcher never moves focus → `test/herdr_app_follow_test.rb`: the stub harness logs no `pane.go` or `pane.focus` call.
- Invariant: a record name cannot escape `herdr-app/`, enforced by `WorktreeRecord.own` → `test/worktree_record_test.rb` `test_own_refuses_an_unsafe_terminal_name`.
- Invariant: a record write error never fails `worktree-create` → `test/worktree_create_test.rb` `test_an_unwritable_record_folder_still_prints_the_path`.
- Invariant: nothing under `XDG_STATE_HOME` → `test/worktree_create_test.rb` `test_it_records_nothing_per_pane` (existing).

Per changed file, the unit tests expected:
- `lib/worktree_record.rb`: `WorktreeRecord.own answers nil outside herdr-app`, `.own uses default for an empty HC_SESSION`, `.own refuses an unsafe terminal name`, `#write replaces the line`, `#worktree answers nil for a gone directory`, `#recorded_at answers the mtime`, `.forget deletes every record naming the worktree`, `.forget leaves other records`.
- `panes.rb` (`Window`): `#tab_of answers the rows of the own tab`, `#started_at reads created_ms`.
- `follow.rb`: the `Follow#folder` cases in the Proof lines above.
- `worktree-create`, `removal.rb`: the Proof lines above.

Test setup: temporary git repositories with linked worktrees, as `worktree_create_test` builds them; the `HerdrAppHarness` stub world for `herdr-app` and `hc`, extended with a `created_ms` per terminal in `hc get`; `HC_TERMINAL_ID` and `HC_SESSION` injected per test; no live herdr-app in the suite.

---
Domain skills applied: software-design, glossary, diagrams, object-oriented-design, ruby-style.

## Critique

### Round 1 (Codex gpt-6.1-sol, medium)

- The tab fallback takes the newest record for any shell source, so a tab with no agent but a shell's record would open that worktree, against the acceptance criteria → fixed (the fallback reads only agent terminals' records; new test `test_a_shells_record_in_a_tab_without_agents_runs_in_the_pane_folder`)
- A reused terminal address lets a new agent inherit an old record, and a directory check cannot catch it → fixed (`Follow` ignores a record whose mtime is older than the terminal's `created_ms`; new test `test_a_record_older_than_its_terminal_runs_in_the_pane_folder`)
- The launcher's `chdir` can fail after `Follow#folder` checked the directory (retired in between, or no access) → fixed (`herdr-app-follow` rescues `SystemCallError` and runs in the original folder; new test `test_a_vanished_worktree_runs_in_the_pane_folder`)
- `Window#neighbour` can leave focus on the source pane when the status read after the hop refuses → fixed (restore in an `ensure`; new test `test_neighbour_focuses_the_own_pane_again_when_status_refuses`; the invariant names a refused restore as the one exception)
- The acceptance proof used a prepared record, so nothing proved that `worktree-create` writes what the launcher reads, or that a Codex source counts → fixed (chained create-then-launch tests for `claude-code` and `codex`, the Codex one in a named core with a clashing terminal address)
