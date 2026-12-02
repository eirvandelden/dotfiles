# Plan: /finish removes the worktree and closes its change space

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-02). Type: feature. Delivery: autonomous. Codex review: no.

## Problem

After every merged change Etienne right-clicks the worktree in the herdr-app sidebar, picks "remove worktree" and presses enter. Nothing removes the worktree or closes its change space right after `/finish` merges the PR: the sweep (`worktree-sweep`) only runs after a `git pull` in the main checkout or a later `worktree-create`. A process inside the change space cannot close its own space either: `Panes#close_at` refuses a space that holds the own or coordinator terminal, and the sweep skips the worktree it runs from.

The pull-hook sweep also deletes a MERGED branch with `git branch -D` when the worktree is clean, even when the branch holds local commits the PR never received.

## Proposed outcome

On a personal repository, once `/finish` has merged the PR, the worktree, its local branch and its change space are gone with no mouse step and no command from Etienne. The agent's final report prints first. When something blocks the removal, the worktree stays and Etienne learns why.

## Affected users and systems

- Etienne, running `/finish` in a change-space agent pane or in the coordinator on the main checkout.
- The `finish` skill (`agents/.agents/skills/finish/SKILL.md`) and its scripts, Claude and Codex alike.
- `git/.config/git/worktree-tools`: `worktree-sweep`, `lib/sweep.rb`, `worktree-pane`.
- herdr-app: `herdr-app-pane close-at` and `HerdrAppPane::Panes`.
- The herdr TUI through `worktree-pane`'s existing dispatch.

## Constraints

- Personal change scope only: `change-scope` prints `personal` and `ship` merged in this run. Work repositories keep the pull-hook sweep.
- No work lost: a dirty worktree (untracked `docs/changes/` excepted, as today) or a branch whose local HEAD differs from the PR's head commit stays.
- Never kill a working agent other than the caller.
- `ship` stays merge-only.
- New linked files are allowed; Etienne runs the restow from main after the merge (playbook rule 12). No new dependencies, no system tools, no migrations, no deploy files.
- Removal goes through the existing sweep and `worktree-pane`/`worktree-remove` tooling; never `git worktree remove --force`.
- Ruby 4, inline RBS `#:` signatures, tests in `test/*_test.rb` with `bin/test`. The repository is public: no work references.

## In scope

- A removal step the finish skill runs after `ship` reports a merge, for the worktree of the merged branch.
- From a change-space pane: the removal detaches, waits until the caller agent stops working (capped) plus a short configurable delay, then closes the change space (caller included) and removes the worktree and branch.
- From the coordinator on the main checkout: the same removal for the named worktree.
- Outside herdr-app: the worktree and branch go; panes close through `worktree-pane`'s herdr TUI dispatch where it applies.
- The "local HEAD equals the PR's head commit" guard in `Sweep`, used by the finish step and the pull-hook sweep alike.
- A busy-agent guard before a change space closes.
- Refusals: synchronous ones print in the finish report; later ones go to a log in the git common dir and, when the agent passes `--notify <terminal>`, one `hc send` line to that terminal.
- Finish skill text (both Claude and Codex read it) and the restow note.

## Out of scope

- Work repositories, and any watcher for a reviewer's later merge.
- Changing `ship` or `ship --no-merge`; autonomous delivery never merges, so it never removes.
- Exporting `HERDR_APP_COORDINATOR` into stage panes (hand-off-plan stays as is).
- Updating the main checkout (`git pull`) after the merge.
- Running `stow`; Etienne restows by hand.

## Acceptance criteria

- Etienne runs `/finish` in the plan pane of change `foo` on a personal repository; `ship` merges PR #12; the finish report prints; once the agent's turn ends and a short delay passes, the `foo` change space closes, `.worktrees/foo` is gone and `git branch` no longer lists `foo`.
- Etienne runs `/finish` for `foo` from the coordinator on the main checkout; after the merge the `foo` change space closes and the worktree and branch are gone, while the coordinator keeps running.
- The `foo` worktree holds an uncommitted edit after the merge: the finish report says the worktree stays because it is dirty; worktree, branch and space stay.
- Branch `foo` has a local commit the PR never received: the finish report says the worktree stays because its HEAD differs from the PR's head; nothing is removed. The pull-hook sweep keeps such a worktree too.
- Another pane in the `foo` change space still runs a working agent when the delay ends: the space and worktree stay, the log records the reason, and the coordinator terminal passed as `--notify` receives one line naming `foo` and the reason.
- `/finish` runs in a plain terminal outside herdr-app: after the merge the worktree and branch go.
- `/finish` on a work repository: nothing is removed.
- `ship` stops unmerged (red CI): nothing is removed.

## Decisions

- No mouse step after a merge; Etienne does not want to close each worktree by hand — from the brainstorm.
- Support `/finish` both from an agent pane inside the change space and from the coordinator on the main checkout — Etienne types it wherever the agent sits.
- Inside the change space, close the space after a short, configurable delay — the agent's final report prints first.
- Personal repositories only, where `ship` merges — one trigger, tied to a merge this run saw happen; work keeps the pull-hook sweep.
- A worktree that is dirty or holds commits the PR does not contain stays, with the reason printed — no work lost, same as today's sweep.
- The removal is a separate step in the finish skill, run after `ship` reports a merge — keep `ship` single-purpose: it merges, nothing else.
- Outside herdr-app (plain terminal, herdr TUI, Rex) the worktree and branch go too; only herdr-app gets the space close — the worktree should go everywhere.
- The "local HEAD equals the PR's head commit" guard lives in `Sweep`, shared by the finish step and the pull-hook sweep — one rule, and the pull sweep stops losing unpushed commits too.
- A change space with another working agent (not the caller) stays open, with the reason logged — never kill unfinished agent work; best effort, see the busy-race decision below.
- Late refusals go to a log in the git common dir plus one `hc send` line to the coordinator — the coordinator is usually the one who started the worktree and agent.
- The coordinator terminal comes from a `--notify <terminal>` argument the agent passes; without it, log only — explicit and testable, and stage panes carry no `HERDR_APP_COORDINATOR`.
- New linked files are allowed; Etienne restows after the merge — no reason given.
- Autonomous delivery, no Codex review — no reason given.
- Design: a new finish script `retire` owns the post-merge flow, with `Sweep#refusal`/`#retire` and an explicit `--including-own` flag — chosen over the minimal sweep mode and the deep `Worktree` object.
- The riskiest part is the detached process dying with its space: the herdr-app sandbox live check blocks `deliver`, and `retire` logs "started" so a killed run is visible — the core promise must be proven live, not only with stubs.
- All six new glossary terms go into `GLOSSARY.md` as written — keep the words stable.
- The detached retirement first runs `hc wait <caller>` (capped by `RETIRE_WAIT`), then the short delay; outside herdr-app only the delay — the final report must print first, and `hc wait` is built in (Codex critique, finding 6).
- The never-kill promise is best effort: the busy check reads rows fetched right before `space.close`; an agent that starts working in the milliseconds between can still die — herdr-app has no conditional close (Codex critique, finding 5).

## Open questions

None.

## Design

### Domain terms

Existing glossary terms: **Change space** (avoid: worktree space), **App space**, **Coordinator**, **Change scope**, **Change artefact**, **Stage pane**, **Row**, **hc address**.

New terms, written to `GLOSSARY.md` on acceptance:

- **Retirement** — the finish step that removes one merged change's worktree, its local branch and its change space. Avoid: cleanup, teardown.
- **Caller** — the terminal that runs `retire`, its `HC_TERMINAL_ID`. Its change space may close with it.
- **PR head** — the `headRefOid` that `gh pr view <branch> --json state,headRefOid` reports for the branch's pull request.
- **Busy agent** — a terminal in a change space, other than the caller, whose `app` is `claude-code` or `codex` and whose `status` is `working`.
- **Retire log** — `<git-common-dir>/finish-retire.log`, one line per late outcome.
- **Late refusal** — a reason the worktree stays that shows up only after `retire` detached.

### Diagrams

Before:

```mermaid
classDiagram
  class SweepCommand { run!(argv) --detach ; keeps the current worktree }
  class Sweep { run(default_branch:, keep:) ; MERGED -> branch -D }
  class Repository { root ; default_branch ; common_dir ; exclusively }
  class WorktreePane { open | close | label }
  class Panes { close_at(cwd) refuses own or coordinator space }
  class Shipment { run_all ; merge ; await_merged ; delete_remote_branch }
  SweepCommand --> Repository
  SweepCommand --> Sweep
  Sweep --> WorktreePane : close
  WorktreePane --> Panes : herdr-app-pane close-at
```

After:

```mermaid
classDiagram
  class RetireCLI { retire [worktree] [--notify terminal] }
  class Retirement { run() }
  class RetireReport { record(worktree, reason) }
  class ChangeScope { current() }
  class Repository { root ; default_branch ; common_dir ; exclusively }
  class Sweep { run(default_branch:, keep:) ; refusal(dir, default_branch:) ; retire(dir, default_branch:) }
  class WorktreePane { close path [--including-own] }
  class Panes { close_at(cwd, including_own:) }
  RetireCLI --> Retirement
  Retirement --> ChangeScope : personal?
  Retirement --> Repository : root, lock
  Retirement --> Sweep : refusal, retire
  Retirement --> RetireReport : late outcome
  Sweep --> WorktreePane : close --including-own
  WorktreePane --> Panes : herdr-app-pane close-at --including-own
```

From a stage pane inside the change space:

```mermaid
sequenceDiagram
  participant Agent as Caller agent
  participant R as Retirement
  participant S as Sweep
  participant P as worktree-pane / Panes
  participant L as RetireReport
  Agent ->> R : retire --notify t1m0
  R ->> S : refusal(dir)
  S -->> R : nil
  R -->> Agent : "foo goes in 10 s" (exit 0)
  R ->> R : chdir root, Process.daemon, log started
  R ->> R : hc wait caller (cap RETIRE_WAIT), sleep RETIRE_DELAY
  R ->> S : retire(dir) inside Repository#exclusively
  S ->> S : refusal(dir) again
  S ->> P : close dir --including-own
  P -->> S : closed, or busy-agent refusal
  S ->> S : worktree-remove, git worktree remove, git branch -D
  S -->> R : reason or nil
  R ->> L : record(dir, reason)
  L ->> L : append log line; hc send t1m0 on a refusal
```

From the coordinator on the main checkout the same flow runs without the announce, detach, wait and delay, and without `--including-own`: the result prints directly. A caller that sits in the change space while its working folder is on main takes this path too; the close then refuses because the space holds the own terminal, and the worktree stays with that reason.

### Signatures

`agents/.agents/skills/finish/scripts/retirement.rb` (new). It reaches the worktree-tools lib with `require_relative` across packages, as `change_scope.rb` already reaches `claude/.claude/hooks`.

```ruby
# One merged worktree that the finish step removes, with its branch and change space.
class Retirement
  class Refused < StandardError; end

  #: (worktree: String, ?notify: String?, ?delay: Float, ?wait: Float, ?scope: String?, ?caller_dir: String,
  #:  ?repository: WorktreeTools::Repository, ?sweep: WorktreeTools::Sweep, ?detach: ^() -> void) -> void
  def initialize(worktree:, notify: nil, delay: Float(ENV.fetch("RETIRE_DELAY", "5")),
                 wait: Float(ENV.fetch("RETIRE_WAIT", "300")), scope: ChangeScope.current,
                 caller_dir: Dir.pwd, repository: WorktreeTools::Repository.new("retire", time_limit: 30),
                 sweep: WorktreeTools::Sweep.new("retire", time_limit: 30), detach: -> { Process.daemon(true) })

  # Raises Refused when the change scope is not personal or Sweep#refusal names a reason. When the caller sits
  # inside the worktree: prints when it goes, detaches, logs started, runs `hc wait <caller> --timeout <wait>` (herdr-app
  # only), sleeps the delay, retires it with including_own under the repository lock and records the outcome. From
  # outside the worktree it retires without including_own and prints the outcome.
  #: -> void
  def run
end

# The late outcome of one retirement: one retire log line and, with a notify terminal, one hc send on a refusal.
class RetireReport
  #: (log: String, ?notify: String?) -> void
  def initialize(log:, notify: nil)

  # Appends "<time> <worktree> started"; Retirement#run calls it once the work detached.
  #: (String worktree) -> void
  def started(worktree)

  # Appends "<time> <worktree> removed|kept: <reason>"; sends one line to notify only when reason is not nil.
  # A failed send goes to the log. Never raises.
  #: (String worktree, String? reason) -> void
  def record(worktree, reason)
end
```

`git/.config/git/worktree-tools/lib/removal.rb` (new, extracted from `Sweep`). `Sweep` and `Retirement` call these across classes, so they stay public.

```ruby
module WorktreeTools
  # The steps that take one worktree away; Sweep holds one.
  class Removal
    #: (String program) -> void
    def initialize(program)

    # ["-c", "core.excludesFile=<file>"]: treats untracked docs/changes/ as clean; goes before status and worktree remove.
    #: -> Array[String]
    def artefact_exclusion

    # [true, stderr] when worktree-pane closed every pane that shows dir; [false, stderr] when it refused.
    #: (String dir, bool including_own) -> [bool, String]
    def close_pane(dir, including_own)

    # "cannot write <admin dir>" when a create-and-delete probe in the worktree's git admin directory fails, else nil.
    #: (String dir) -> String?
    def write_blocker(dir)

    # The pull sweep's removal: pane, probe, helper, git worktree remove, branch -D (forced) or -d; warns and stops at the first problem.
    #: (String dir, String branch, forced: bool) -> void
    def sweep(dir, branch, forced:)

    # The retire removal: probe, helper, git worktree remove, branch -D; nil on success, else "removal stopped: <first failure>".
    #: (String dir, String branch) -> String?
    def failure(dir, branch)
  end
end

class Sweep
  # Delegates to Removal#write_blocker, so Retirement#run can refuse before it detaches.
  #: (String dir) -> String?
  def write_blocker(dir)
end

class Retirement
  # The seconds in the environment variable name, or default; raises Refused when it is not a number.
  #: (String name, String default) -> Float
  def self.seconds(name, default)
end
```

`agents/.agents/skills/finish/scripts/retire` (new CLI): `retire [<worktree>] [--notify <terminal>]`. The worktree defaults to `git rev-parse --show-toplevel`. `Retirement::Refused` prints `retire: <reason>` and exits 1.

`WorktreeTools::Sweep` (`git/.config/git/worktree-tools/lib/sweep.rb`): removes worktrees whose work has merged; run it from the repository root.

```ruby
# Unchanged signature. Now also keeps a MERGED worktree whose HEAD is not the PR head, and warns about it.
#: (default_branch: String, ?keep: Array[String]) -> void
def run(default_branch:, keep: [])

# Why the finish step must keep the worktree at dir, or nil when it may go: outside .worktrees/, uncommitted changes
# (untracked docs/changes/ excepted), detached HEAD, PR not MERGED, HEAD differs from the PR head. Stricter than run:
# the pushed-and-reached-main fallback does not apply here.
#: (String dir, default_branch: String) -> String?
def refusal(dir, default_branch:)

# Checks refusal again; when nil, closes dir's panes through `worktree-pane close <dir>` (with --including-own when
# asked), then runs worktree-remove, git worktree remove (no --force) and git branch -D, checking each exit status and
# stopping at the first failure. Answers the reason it stays or the failed step, nil when gone.
#: (String dir, default_branch: String, ?including_own: bool) -> String?
def retire(dir, default_branch:, including_own: false)
```

Inside `Sweep`, a private `refusal_of` answers a Symbol (`:outside`, `:dirty`, `:detached`, `:fresh`, `:unmerged`, `:head_differs`); a `REASONS` hash gives the text. A private `pr(branch)` runs one `gh pr view <branch> --json state,headRefOid` and replaces `pr_state`. `run` keeps today's `removable?` (MERGED, or pushed under its own name and an ancestor of `origin/<default>`), adds the PR-head guard to the MERGED case only (a MERGED branch whose HEAD differs still goes when the pushed-and-ancestor fallback holds, with `-d`), and warns only for `:detached` and `:head_differs`, so the pull sweep stays as quiet as today.

`HerdrAppPane::Panes` (`herdr-app/.local/share/herdr-app-pane/panes.rb`):

```ruby
# Closes the change space of cwd. Refuses when it holds the coordinator, or the own terminal without
# including_own, or a busy agent in a terminal other than the own one, read from rows fetched right before
# space.close. Unchanged with no change space.
#: (String cwd, ?including_own: bool) -> Integer
def close_at(cwd, including_own: false)
```

CLIs: `herdr-app-pane close-at <cwd> [--including-own]`; `worktree-pane close <path> [--including-own]` forwards the flag only to `herdr-app-pane close-at` and drops it for the herdr TUI path.

Not checked: the dotfiles repository has no Steepfile; signatures are inline RBS comments only.

### Complexity

- Synchronous check: one `git remote get-url` (change scope), one `gh pr view` (30 s limit), about six local git calls. Constant in the number of worktrees. No fetch.
- Late path: the same re-check, then today's `close_at` cost (one `herdr-app ls`, one `hc get` per own space, one `space.close`, T `hc get` per poll up to `HERDR_APP_SPACE_CLOSE_TIMEOUT`). The busy check reads the `status` and `app` of rows `ls` already returned: no extra call. Then `worktree-remove`, two git calls, one log append, at most one `hc send`.
- Wall time from a change-space pane: `hc wait` until the caller stops working (≤ `RETIRE_WAIT`, 300 s), `RETIRE_DELAY` (5 s), lock wait, gh (≤ 30 s), space close (≤ 10 s).
- `Sweep#run`: still one gh call per worktree (two fields instead of one), plus one `git rev-parse` per MERGED worktree. O(W).

### Invariants

1. A MERGED worktree whose local HEAD is not the PR head is never removed, by `retire`, the pull-hook sweep or `worktree-create`. Enforced by `Sweep#refusal` (`:head_differs`); a missing `headRefOid` counts as different.
2. A dirty worktree is never removed. Enforced by `Sweep#refusal` (`:dirty`), re-checked under the lock, and by `git worktree remove` without `--force`.
3. A change space with a busy agent other than the own terminal at the moment of the check never closes; the check reads rows fetched right before `space.close` (best effort: no conditional close exists). Enforced by `Panes#close_change_space`, for every caller, the pull-hook sweep included.
4. A change space holding a coordinator other than the own terminal never closes. Enforced by `Panes#close_change_space`; only the own terminal is excused, and only with `including_own`.
5. Nothing is removed outside the personal change scope. Enforced by `Retirement#run`, before any `Sweep` call.
6. The main checkout and any folder outside `.worktrees/` are never retired. Enforced by `Sweep#refusal` (`:outside`).
7. A worktree goes only after its panes closed, and the branch only after the worktree went. Enforced by `Sweep#retire`, which checks each step's exit status and stops at the first failure.
11. The synchronous path never passes `--including-own`, so a caller it does not detach for cannot close its own space. Enforced by `Retirement#run`.
8. At most one sweep or retirement changes a repository at a time. Enforced by `Repository#exclusively`.
9. A detached retirement writes a "started" line to the retire log before it sleeps, then exactly one outcome line; each late refusal sends at most one `hc send`, and only with `--notify`. Enforced by `RetireReport#record`.
10. A synchronous refusal prints and exits 1 before anything detaches. Enforced by the order in `Retirement#run`.

### Alternatives

- **Minimal sweep mode** (`worktree-sweep --detach <worktree> --notify t`, `HERDR_APP_CLOSES_OWN=1` passed down by environment): smallest diff and no restow. Rejected: Etienne chose new files and a separate finish step, and the environment variable hides the "close the own space" permission across three processes.
- **Deep `Worktree` object** (`Worktree`, `Stay`, `PullRequest`, `ArtefactExclusion`, `RetireLog`, `worktree-retire`): one object owns the "may this worktree go" rule. Rejected: it rewrites the pull sweep's internals, adds four lib files and one executable, and goes beyond what this change needs.
- **Chosen: a new finish script `retire`** that owns the post-merge flow, with `Sweep#refusal`/`#retire` and an explicit `--including-own` flag as its primitives.

## Design decisions

- Detach, wait and delay only when the caller's working folder is inside the target worktree; otherwise retire synchronously, without `--including-own`, and print the result. The interview left this open; it keeps the coordinator's output direct, and a caller in the space whose folder is elsewhere gets a safe refusal.
- The finish skill runs `retire` after `ship` unless `ship` stopped before the merge (red, pending or missing checks, refused merge). A failed remote-branch delete after a merge still runs `retire`; `retire` checks MERGED itself.
- A busy agent is `working` only; `blocked` is not busy. Follows the agreed decision wording.
- The coordinator runs `ship` in a subshell inside the worktree (`ship` reads `HEAD`), spelling the path out in full (the consent guard cannot expand variables after `cd`), and then runs `retire <main>/.worktrees/<slug>` from main.
- Rex left the repository on main (`11e2cc6b`) after acceptance: its `worktree-pane` path and test are gone, so this change touches neither. The Decision that names Rex still holds for the plain terminal and the herdr TUI.
- Live check, Codex: its `workspace-write` sandbox denies writes to `.git`, and `git worktree remove` deleted the tracked files before it failed on `.git/worktrees/<name>`. `retire` now probes the admin directory with a create-and-delete before it detaches or removes, and `Sweep#retire` probes again before any removal step, so a refusal keeps the worktree whole.
- Live check, shell caller: `hc wait` returns only when the terminal stops working, so a plain shell ran to the full `RETIRE_WAIT`. `retire` runs `hc wait` only when `hc get <terminal> --json` reports a status record, which exists only while an agent runs there; a shell goes straight to the delay.
- No conflict with `## Decisions`.

## Integration points

- `gh pr view <branch> --json state,headRefOid` after `ship` deleted the remote branch; the existing sweep already relies on this lookup.
- `hc send <terminal> <line>` for a late refusal.
- `herdr-app-pane close-at` through `worktree-pane close`.
- `ChangeScope.current` from `change_scope.rb`.
- The pull-hook sweep (lefthook post-merge/post-rewrite) and `worktree-create`, which share `Sweep`.

## Files that change

- `agents/.agents/skills/finish/scripts/retire` (new) — CLI for the retirement.
- `agents/.agents/skills/finish/scripts/retirement.rb` (new) — `Retirement`, `RetireReport`.
- `agents/.agents/skills/finish/SKILL.md` — personal section 2: after `ship` merged (also when only its remote-branch delete failed), run `retire [--notify <coordinator>]`; the coordinator form; the `--dry-run` list; the restow note (`stow -R -t "$HOME" agents` from main after the merge); auto mode and work never retire.
- `git/.config/git/worktree-tools/lib/sweep.rb` — `refusal`, `retire`, the PR-head guard, reason-returning private helpers.
- `git/.config/git/worktree-tools/worktree-pane` — forward `--including-own` to herdr-app only.
- `git/.config/git/worktree-tools/README.md` — the PR-head rule and the close flag.
- `herdr-app/.local/share/herdr-app-pane/panes.rb` — `including_own:` and the busy-agent refusal.
- `herdr-app/.local/bin/herdr-app-pane` — `close-at --including-own`, usage text.
- `GLOSSARY.md` — the agreed terms, at acceptance.
- Tests: `test/finish_retire_test.rb` (new), `test/worktree_sweep_test.rb`, `test/worktree_create_test.rb` (gh stub only), `test/herdr_app_panes_test.rb`, `test/herdr_app_pane_cli_test.rb`, `test/worktree_pane_herdr_app_test.rb`, `test/worktree_pane_test.rb`.

## Order of work

1. Write the acceptance test `test_retires_a_merged_clean_worktree_its_branch_and_space` in `test/finish_retire_test.rb`, run it, watch it fail (no `retire`).
2. Regression test first for the data-loss bug: `test_keeps_a_merged_worktree_whose_head_differs_from_the_pr_head` in `test/worktree_sweep_test.rb`, watch it fail; switch the gh stubs (sweep and create tests) to `state,headRefOid`, head defaulting to the branch tip.
3. `Sweep`: `pr`, `refusal`, the PR-head guard in `run`, then `retire`.
4. `Panes#close_at(including_own:)` and the busy-agent refusal; `herdr-app-pane close-at --including-own`.
5. `worktree-pane close --including-own` forwarding.
6. `retirement.rb` and `retire`: scope check, synchronous refusal, detach-only-inside, lock, `RetireReport`.
7. The remaining acceptance tests; `SKILL.md` and README text.
8. Full suite `bin/test`, linters (`lefthook run pre-commit`: rubocop, shellcheck, yamllint, no-hardwrap).
9. Live check in a herdr-app sandbox: a detached `retire` survives its change space closing (see Risks). This check blocks `deliver`; record it with `delivery-evidence`.

## Risks

- The detached process may die with the space if hc kills more than the terminal's session. `Process.daemon` calls `setsid`; the order is close, then remove, so the worst case is a clean merged worktree that the next pull sweep collects. Verify live in a sandbox before delivery.
- Codex's command sandbox denies writes to `.git`. The live check found `git worktree remove` half-removing the worktree there. `retire` now probes write access to the worktree's git admin directory first and refuses with `cannot write <path>; run retire outside the Codex sandbox`, synchronously, exit 1, nothing removed; the finish skill tells Codex to run `retire` outside the sandbox. The sandbox may also reap a detached child: check the retire log when the worktree stays.
- The pull-hook sweep changes behaviour: a merged worktree with a busy agent, or with a HEAD that differs from the PR head, now stays. Both are conservative.
- A race: an agent can start working between the busy check and `space.close`. The window is milliseconds; agreed as best effort.
- `hc wait` also ends on a message typed into the caller; the delay then starts early. A report can still be cut off in that case.
- Outside herdr-app the caller's working folder disappears under the running agent.
- The new script needs a restow; until then `/finish` cannot call `retire`. The skill must report a missing `retire` and stop, not fail silently.
- `sweep.rb` grows past the ~100-line class target; extract a collaborator if rubocop or review flags it.

## Proof

- `/finish` from a change-space pane retires worktree, branch and space after the delay → `test/finish_retire_test.rb` `test_retires_a_merged_clean_worktree_its_branch_and_space`, `test_prints_when_the_worktree_goes_and_returns_before_the_removal`
- `/finish` from the coordinator on main retires the named worktree, the coordinator keeps running → `test/finish_retire_test.rb` `test_retires_the_named_worktree_from_the_main_checkout_without_waiting`
- A dirty worktree stays, the reason prints → `test/finish_retire_test.rb` `test_keeps_a_dirty_worktree_and_says_why`
- A branch with commits the PR lacks stays, from `retire` and from the pull sweep → `test/finish_retire_test.rb` `test_keeps_a_worktree_whose_head_differs_from_the_pr_head`; `test/worktree_sweep_test.rb` `test_keeps_a_merged_worktree_whose_head_differs_from_the_pr_head`
- A working agent in the space keeps space and worktree; the log and the notify terminal get one line → `test/herdr_app_panes_test.rb` `test_close_at_keeps_a_space_with_a_working_agent`; `test/finish_retire_test.rb` `test_logs_a_late_refusal_and_sends_one_line_to_the_notify_terminal`
- Outside herdr-app the worktree and branch go → `test/finish_retire_test.rb` `test_retires_outside_herdr_app`
- A work repository retires nothing → `test/finish_retire_test.rb` `test_refuses_a_work_repository_and_removes_nothing`
- An unmerged PR (ship stopped) retires nothing → `test/finish_retire_test.rb` `test_refuses_an_unmerged_pr_and_removes_nothing`
- The detached retirement waits for the caller to stop working before the delay → `test/finish_retire_test.rb` `test_waits_for_the_caller_with_hc_wait_before_the_delay`
- A caller in the space with its folder on main gets a refusal, not a killed pane → `test/finish_retire_test.rb` `test_synchronous_retire_never_closes_the_own_space`
- Invariant: a failed removal step stops the next one and is reported → `test/worktree_sweep_test.rb` `test_retire_answers_a_failed_worktree_remove_and_keeps_the_branch`
- Invariant: the pull sweep keeps its pushed-and-reached-main fallback → `test/worktree_sweep_test.rb` existing fallback tests stay green
- The skill runs `retire` only after `ship` merges, never in auto mode or on work → `test/delivery_contract_test.rb` `test_finish_personal_retires_after_ship_merges`, `test_finish_auto_mode_and_work_never_retire`
- Invariant: the main checkout is never retired, enforced by `Sweep#refusal` → `test/finish_retire_test.rb` `test_refuses_the_main_checkout`
- Invariant: a distinct coordinator's space never closes, enforced by `Panes#close_change_space` → `test/herdr_app_panes_test.rb` `test_close_at_including_own_keeps_a_space_that_holds_another_coordinator`
- Invariant: one retirement at a time, enforced by `Repository#exclusively` → `test/finish_retire_test.rb` `test_waits_for_a_running_sweep_to_release_the_lock`
- Invariant: a late refusal without `--notify` only logs → `test/finish_retire_test.rb` `test_logs_a_late_refusal_without_notify`
- A read-only git admin directory refuses `retire` before it detaches, with every tracked file intact → `test/finish_retire_test.rb` `test_refuses_before_it_detaches_when_the_admin_directory_is_read_only`; `test/worktree_sweep_test.rb` `test_retire_keeps_every_file_when_the_admin_directory_is_read_only`
- A shell caller goes straight to the delay, without `hc wait` → `test/finish_retire_test.rb` `test_goes_straight_to_the_delay_when_the_caller_terminal_runs_no_agent`
- Live: a detached `retire` outlives its closed change space → check: herdr-app sandbox run, recorded with `delivery-evidence`.

Per changed file, the unit tests expected:

- `retirement.rb`: `RetireReport#record appends one line and survives a failed send`, `Retirement#run logs started before the delay`, `Retirement#run asks worktree-pane to close including own`, `rechecks after the delay and keeps a worktree dirtied meanwhile`.
- `lib/sweep.rb` (in `test/worktree_sweep_test.rb`): `refusal names uncommitted changes`, `refusal names a detached head`, `refusal names an unmerged pr`, `refusal is nil at the pr head`, `retire answers the pane close reason and keeps the worktree`, `warns when a merged worktree's head differs`.
- `panes.rb`: `close_at including_own closes a space that holds the own terminal`, `close_at including_own ignores the own working agent`.
- `herdr-app-pane`: `close-at --including-own reaches the class`, `close-at refuses an unknown flag`.
- `worktree-pane`: `close --including-own forwards the flag to close-at` (herdr-app), `ignores it in herdr`.

Test setup: the existing `GitFixture` origin-and-clone, PATH stubs for `gh` (`state,headRefOid`), `HERDR_APP_PANE` and `hc` (`wait` and `send`), `RETIRE_DELAY=0`, an injected no-op `detach` for in-process tests, and a stubbed `change-scope` origin URL.

---
Domain skills applied: software-design, glossary, diagrams, ruby-style, object-oriented-design.

## Critique

### Round 1 (Codex gpt-6.1-sol, medium)

- Detachment keys on the caller's working folder, but a caller can sit in the change space with its folder on main and kill itself on a synchronous close → fixed (the synchronous path never passes `--including-own`, so the close refuses with the own-terminal reason; invariant 11 and `test_synchronous_retire_never_closes_the_own_space`)
- Removal steps ignore exit status, so `retire` can report success while a worktree or branch remains → fixed (`Sweep#retire` checks each step's status, stops at the first failure and answers it; invariant 7 and `test_retire_answers_a_failed_worktree_remove_and_keeps_the_branch`)
- The shared refusal drops the existing pushed-and-reached-main fallback of the pull sweep → fixed (`run` keeps `removable?` with its fallback; only `refusal` for `retire` requires MERGED; the PR-head guard applies to the MERGED case only)
- `ship` prints `Merged PR` only after the remote-branch delete, so a failed delete after a merge skips retirement → fixed (the skill runs `retire` unless `ship` stopped before the merge; `retire` checks MERGED itself)
- The busy-agent check races `space.close`, which contradicts "never kill" → fixed (Etienne agreed best effort: the check reads rows fetched right before `space.close`; Decision and invariant 3 reworded)
- A fixed delay cannot guarantee the final report prints first → fixed (Etienne chose `hc wait <caller>` capped by `RETIRE_WAIT`, then the delay; new Decision and `test_waits_for_the_caller_with_hc_wait_before_the_delay`)
