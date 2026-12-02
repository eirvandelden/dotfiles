# Plan: `--no-pane` makes the change space in herdr-app; remove Rex

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-02). Type: bugfix. Delivery: autonomous. Codex review: no.

## Problem

In herdr-app, an agent that creates its worktree and carries on in its own session gets no change space. The `plan` skill (here backend) and the `worktree-first` skill run `worktree-create --no-pane`, and `--no-pane` skips everything pane-related, the change space included. The sidebar then shows nothing for that change. Evidence: slicing-95 ran `worktree-create --no-pane up-tiers` in dotfiles-work; no change space exists for `.worktrees/up-tiers`.

Rex is gone from the Mac, but the repository still carries it as a third pane backend: the `rex` stow package, Rex branches in the worktree tools and dispatchers, Rex tests and Rex prose in skills and docs.

## Proposed outcome

- In herdr-app, `worktree-create --no-pane <name>` makes the change space for the new worktree (a login shell, no focus), and never a pane beside the caller. The skills and every other `--no-pane` caller get the space without an edit.
- A new flag, `worktree-create --no-space <name>`, makes nothing on any backend. The herdr-app plan hand-off passes it, because it makes the change space itself with the plan agent as its first terminal.
- The herdr TUI behaves as today.
- The repository holds no Rex code, config, test or prose.

## Affected users and systems

- Etienne, who follows changes in the herdr-app sidebar.
- Agents that run the `plan` skill's here backend or `worktree-first` in herdr-app.
- `worktree-create`, `worktree-pane`, `herdr-app-pane` and `HerdrAppPane::Panes`, the herdr-app hand-off.
- Everything Rex: the `rex` package, `packages.conf`, install task 53, the dispatchers (`hand-off-plan`, `open-pr-dash`, `start-review`), `deliver`, `worktree-viewer`, gh-dash config, Codex rules, Claude hooks, skills, PLAYBOOK, README, GLOSSARY and the Rex tests.

## Constraints

- In herdr-app the plan hand-off makes the change space with the plan agent as its first terminal. `worktree-create` must not make one first.
- herdr TUI: a plain call still opens a pane below; `--no-pane` and `--no-space` open nothing.
- herdr-app cannot move a running terminal into another space, and a change space is the space whose first terminal was spawned in the worktree. The caller's own terminal can never be that first terminal, so the space holds a login shell.
- The change space takes no focus, and a call makes no space when one already exists.
- Permissions approved by Etienne: deleting the `rex` stow package (playbook rule 12). Claude never runs `stow`; Etienne unstows by hand. No dependency, system tool, migration or deploy file is touched.
- The repository is public: no work references in any diff.

## In scope

- `--no-pane` in herdr-app makes the change space; `--no-space` makes nothing; `--no-space` wins when both are given.
- A new `herdr-app-pane open <cwd> --change-space` placement: like `--worktree`, but when herdr-app makes no space it warns and opens nothing.
- `worktree-pane space <path>`: herdr-app runs `herdr-app-pane open <path> --change-space`; the herdr TUI and no backend do nothing.
- The herdr-app hand-off passes `--no-space`. The herdr TUI hand-off keeps `--no-pane`.
- Docs: `herdr-app-cores.md` ("Change spaces"), `worktree-first` SKILL.md, the `plan` skill's step 1 (`SKILL.md:53`: no-pane mode makes the change space in herdr-app; only the hand-off opens an agent pane), the herdr README line on `--no-pane`, the `worktree-tools` README.
- Remove all of Rex: the `rex` package; `rex` in `packages.conf`; `install/tasks/53_configure_rex_defaults.sh` and its `run_task` line in `install.sh`; `Helpers#rex_bin`; `worktree-pane-rex`, `worktree-viewer-rex`, `deliver/scripts/rex_panes.rb`; every `REX_SESSION`/`REX_BLOCK`/`rex_only_env?` branch; the three Rex-only `play-tone.sh` hooks in `claude/.claude/settings.json`; the Rex branch in gh-dash config; the `rex` allow rules in Codex rules; Rex tests and Rex assertions in shared tests; Rex prose in skills, PLAYBOOK, README, SKILLS-INDEX, `agents.md`, GLOSSARY.

## Out of scope

- `dotfiles-work/test/branch_guard_live_test.rb:174`, which passes `--no-pane`: a follow-up in dotfiles-work moves it to `--no-space`. Until then, that test makes a change space when it runs inside herdr-app.
- The live machine: unstowing `rex`, unloading the `com.eirvandelden.rex-golden-ratio` LaunchAgent, trashing `~/.config/rex`. Etienne does these by hand (see Risks).
- The herdr TUI and its hand-off, apart from removing Rex mentions.
- A change space for a here plan that resumes inside its worktree and so skips `worktree-create`.

## Acceptance criteria

- An agent in herdr-app runs `worktree-create --no-pane up-tiers`: the sidebar shows a change space named `up-tiers` with a login shell in `.worktrees/up-tiers`, and the agent's own pane keeps focus.
- The same call when the change space already exists makes nothing new.
- The same call when herdr-app refuses the new space prints one warning, opens no pane beside the agent, and still prints the worktree path and exits 0.
- The herdr-app plan hand-off for slug `foo` still makes one change space whose only terminal is the plan agent.
- `worktree-create --no-space foo` in herdr-app makes no space and no pane.
- In the herdr TUI, `worktree-create --no-pane foo` opens no pane, and `worktree-create foo` opens one below.
- `worktree-create --no-pane` prints only the worktree path on stdout.
- After the change, `git grep -n -i -E '(^|[^[:alnum:]])rex([^[:alnum:]]|$)' -- ':!docs/changes'` and `git ls-files ':!docs/changes' | grep -i -E '(^|[^[:alnum:]])rex([^[:alnum:]]|$)'` print nothing, `install.sh` runs no missing task, and `bin/test` is green.
- A Claude session start, notification and stop run no `play-tone.sh` hook.

## Decisions

- Type: bugfix — the cause is clear: `--no-pane` skips the change space for session-continuing callers.
- Autonomous delivery — chosen by Etienne; no reason given.
- No Codex review — a small, test-covered script change.
- `--no-pane` makes the change space in herdr-app; a new `--no-space` makes nothing — agents and repositories that already pass `--no-pane` get the space without edits.
- When herdr-app makes no space, `--no-pane` warns and opens nothing (new `--change-space` placement) — `--no-pane` never puts a pane beside the caller.
- Only the herdr-app hand-off switches to `--no-space` — the herdr TUI hand-off keeps `--no-pane`; Rex goes.
- Remove all of Rex in this change — Etienne: "there should be no rex scripts left"; bundled on his choice, against the proposed split.
- Rex is gone from the Mac — the live links and LaunchAgent are leftovers.
- The `rex` package deletion is approved now — the delivery does not stop for rule 12.
- The dotfiles-work `--no-pane` test stays out of scope — separate repository, separate change.

## Open questions

None.

## Design

### Domain terms

Existing: **Change space**, **App space**, **Pane backend**, **Pane hand-off**, **Coordinator**. No new term. Glossary edits: **Pane backend** becomes "herdr TUI or herdr-app"; terms whose definition only describes Rex (**Jump**, **Pane state**, **Snapshot**, **Switcher**, **Switcher row**, and **Viewer** where it names the Rex layer) are removed or lose their Rex wording.

### Diagrams

Flag meaning per backend, after the change:

| Call | herdr-app | herdr TUI | none |
|---|---|---|---|
| `worktree-create <name>` | change space, login shell (unchanged) | pane below (unchanged) | nothing |
| `worktree-create --no-pane <name>` | change space, login shell; never a pane beside the caller (new) | nothing | nothing |
| `worktree-create --no-space <name>` | nothing | nothing | nothing |
| both flags | nothing (`--no-space` wins) | nothing | nothing |

```mermaid
sequenceDiagram
  participant Agent as Agent session
  participant Create as worktree-create
  participant Pane as worktree-pane
  participant CLI as herdr-app-pane
  participant Panes as Panes
  participant Window as Window
  Agent ->> Create : --no-pane name
  Create ->> Create : prepare_worktree (sweep, add, record, init)
  Create ->> Pane : space path
  Pane ->> CLI : exec open path --change-space
  CLI ->> Panes : open(path, placement: :change_space)
  Panes ->> Window : space_at(path)
  alt change space exists
    Panes -->> CLI : nil
  else none
    Panes ->> Window : open_space(name: basename, argv: login shell)
    alt space made
      Window -->> Panes : space
    else refused or late
      Panes -->> CLI : warn, nil (no pane beside the coordinator)
    end
  end
  Create -->> Agent : stdout: the path only
```

### Signatures

`WorktreeTools::Create` (`worktree-create`): sweeps worktrees, creates or reuses one, then asks the pane backend for what the flags allow.

```ruby
# CLI: worktree-create [--no-pane | --no-space] <name>
#   --no-pane:  no pane beside the caller; herdr-app still makes the change space.
#   --no-space: nothing; the caller makes the worker's pane or change space itself.
#: (Array[String] argv) -> void
def run!(argv)
```

Private: `opening(argv)` answers `:pane`, `:space` or `:nothing` without mutating `argv` (`--no-space` wins); `open_for(path, opening)` replaces `open_pane` and runs `worktree-pane open|space <path>`, discarding its stdout. `record_for_rex_block` and the `rex_only_env?` branch go.

`WorktreeTools::Pane` (`worktree-pane`): opens, closes or labels a worktree's pane, and makes its change space where the backend has one.

```ruby
USAGE = "Usage: worktree-pane open|space|close <path> | label <path> <pane-id>"
COMMANDS = %w[open space close label].freeze
# space: herdr-app execs `herdr-app-pane open <path> --change-space`; any other backend checks the arguments,
# then does nothing and exits 0.
#: (Array[String] argv) -> void
def run!(argv)
```

The Rex `exec` goes.

`herdr-app-pane` (CLI): `PLACEMENT_FLAGS` gains `"--change-space" => :change_space`; `USAGE` and the header comment name it; `--change-space --focus` is refused by the existing focus check.

`HerdrAppPane::Panes`: places and closes herdr-app panes.

```ruby
PLACEMENTS = %i[column new_row unlisted worktree change_space].freeze
SHELL_SPACES = %i[worktree change_space].freeze
# change_space: like worktree, but when no space can be made it warns and answers nil, never a pane.
#: (String cwd, ?command: Array[String], ?row: String?, ?placement: Symbol, ?focus: bool) -> String?
def open(cwd, command: [], row: nil, placement: :column, focus: false)
```

`open`, `open_in`, `open_beside` and `space_request` read `SHELL_SPACES` where they test `== :worktree` today. The branch after `space_at` moves into a private method so `open` stays under 10 lines.

`HerdrAppPane::Window`: not affected.

Checked by: steep check

### Complexity

- `--no-pane` in herdr-app: one extra `ruby` spawn and one exec, the same as a plain call today: one `herdr-app ls`, at most S `hc get` (S = spaces on the own machine), one `space.new` when none exists, and a poll of at most `HERDR_APP_SPACE_TIMEOUT` (10 s).
- `--no-pane` in the herdr TUI or no backend: one extra `ruby` spawn that makes no herdr call.
- `--no-space`: no spawn.
- No database.

### Invariants

1. `worktree-create` prints only the worktree path on stdout, with any flag — enforced by `open_for` discarding the child's stdout.
2. `--no-pane` never opens a pane beside the caller on any backend — enforced by `Pane#run!` (`space` outside herdr-app does nothing) and `Panes#open(placement: :change_space)` (no `open_beside` fallback).
3. `--no-space` makes no pane and no space — enforced by `Create#open_for` sending nothing for `:nothing`.
4. A herdr-app plan hand-off's change space has the stage agent as its first terminal — holds because the hand-off passes `--no-space`.
5. A call makes no change space when one already exists for the worktree — enforced by `Panes#open` answering nil when `space_at` finds one, for both `SHELL_SPACES`. Two concurrent calls for one worktree can still race, as a plain call can today; this change adds no serialization.
6. A change space made by `worktree-create` never takes focus — `Window#open_space` sends `focus: false`; `--change-space --focus` is a usage error.
7. No Rex reference remains outside `docs/changes/` — enforced by the grep check in Proof.

### Alternatives

- Chosen: `--no-pane` makes the change space; `--no-space` makes nothing. Fixes every existing `--no-pane` caller unedited.
- Rejected: a new `--in-session` flag for the skills, `--no-pane` unchanged. Clear names, but an agent or repository that already types `--no-pane` stays broken.
- Rejected: the skills drop `--no-pane` in herdr-app through a shell snippet. No Ruby change, but the herdr-app rule lives twice (Ruby and markdown) and agents must copy the snippet exactly.

## Design decisions

- `opening` replaces `argv.delete("--no-pane")`, which mutated the method's parameter (playbook §2).
- The three `play-tone.sh` hooks go with Rex: the script exits unless `REX_SESSION` is set, so they play nothing today.
- Type stays `bugfix` although the Rex removal is a chore: Etienne bundled it, and the bugfix test rule applies to the `--no-pane` fix.

## Integration points

- herdr-app (`space.new`, `herdr-app ls`, `hc get`) through `HerdrAppPane::Window`, unchanged.
- The worktree sweep's `close-at`, which closes change spaces that `--no-pane` now makes.
- `~/.agents/bin/hand-off-plan`, `open-pr-dash`, `start-review` dispatchers, `deliver`, gh-dash, Codex rules, Claude hooks.
- dotfiles-work, through stowed `worktree-create` (out of scope, see Risks).

## Files that change

- `git/.config/git/worktree-tools/worktree-create` — `--no-space`, `opening`, `open_for`; drop Rex recording.
- `git/.config/git/worktree-tools/worktree-pane` — `space` command; drop the Rex hand-over.
- `git/.config/git/worktree-tools/lib/common.rb` — drop `rex_only_env?` and `rex_bin`.
- `git/.config/git/worktree-tools/worktree-viewer`, `README.md` — drop Rex; document the flags.
- `git/.config/git/worktree-tools/worktree-pane-rex`, `worktree-viewer-rex` — delete.
- `herdr-app/.local/bin/herdr-app-pane` — `--change-space`.
- `herdr-app/.local/share/herdr-app-pane/panes.rb` — `:change_space`, `SHELL_SPACES`.
- `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh` — pass `--no-space`; update the comment.
- `herdr/.config/herdr/README.md` — the `--no-pane` sentence.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` — "Change spaces": both flags.
- `agents/.agents/skills/worktree-first/SKILL.md` — no-pane mode makes the change space in herdr-app; drop Rex.
- `agents/.agents/skills/plan/SKILL.md:53` — step 1: no-pane mode makes the change space in herdr-app; the pane hand-off is the only plan path that opens an agent pane.
- `rex/` — delete the package.
- `packages.conf`, `install.sh` (the task 53 `run_task` line), `install/tasks/53_configure_rex_defaults.sh` (delete) — drop Rex.
- `test/install_tasks_test.rb` (new) — every task `install.sh` runs exists and is executable.
- `agents/.agents/bin/hand-off-plan`, `open-pr-dash`, `start-review` — drop the Rex branch and usage text.
- `agents/.agents/skills/deliver/scripts/deliver`, `rex_panes.rb` (delete) — drop Rex.
- `agents/.agents/skills/{plan,implement,review,deliver}/SKILL.md`, `plan/references/autonomous-delivery.md`, `agents/.agents/PLAYBOOK.md`, `SKILLS-INDEX.md`, `README.md`, `agents.md`, `GLOSSARY.md` — drop Rex prose.
- `claude/.claude/settings.json` — drop the three `play-tone.sh` hooks.
- `github/.config/gh-dash/config.yml`, `codex/.codex/rules/default.rules`, `codex/.codex/config.toml` (comment) — drop Rex.
- `test/rex_*_test.rb`, `test/rex_harness_compat.rb`, `test/worktree_pane_rex_test.rb`, `test/worktree_viewer_rex_test.rb` — delete.
- `test/worktree_create_test.rb`, `worktree_pane_test.rb`, `worktree_pane_herdr_app_test.rb`, `herdr_app_panes_test.rb`, `herdr_app_pane_cli_test.rb` — new tests; drop Rex cases.
- Other shared tests that mention Rex (`agent_coexistence_config_test.rb`, `agent_worktree_test.rb`, `deliver_test.rb`, `herdr_app_worker_scripts_test.rb` (rename `test_auto_changes_the_prompt_as_in_rex`, keep its assertions), `herdr_app_panes_test.rb:792`, `dispatchers_test.rb`, `gh_dash_config_test.rb`, `herdr_app_harness.rb`, `herdr_worker_scripts_test.rb`, `state_dirs_install_test.rb`, `stow_package_roots_test.rb`, `worktree_viewer_test.rb`, `artifact_chain_skills_test.rb`) — drop Rex cases and assertions only.

## Order of work

1. Write `test_worktree_create_with_no_pane_makes_the_change_space_with_a_shell` in `test/worktree_pane_herdr_app_test.rb`, run it, watch it fail (no `new space` opening).
2. `herdr-app-pane --change-space` and `Panes` `:change_space`, with their unit tests.
3. `worktree-pane space`, with its tests.
4. `worktree-create --no-space` and `opening`/`open_for`, with their tests. Step 1's test turns green.
5. The herdr-app hand-off passes `--no-space`; the existing hand-off test stays green.
6. Docs for the fix: `herdr-app-cores.md`, `worktree-first`, the `plan` skill's step 1, herdr README, `worktree-tools` README.
7. Remove Rex, one commit per area: worktree tools; dispatchers and `deliver`; config (settings.json hooks, gh-dash, Codex rules and comment); `packages.conf`, install task and the `rex` package; skills, PLAYBOOK, README, SKILLS-INDEX, `agents.md`, GLOSSARY; tests.
8. Run the grep check, `bin/test`, and the lefthook linters (rubocop, shellcheck, yamllint, markdownlint) on every touched file.
9. Live check in herdr-app: run this worktree's `worktree-create --no-pane` against a scratch repository with `HERDR_APP_PANE` set to this worktree's `herdr-app/.local/bin/herdr-app-pane`, so the new `--change-space` flag is the one exercised, not the stowed CLI. See the change space appear in the sidebar with focus unchanged, then record it with `delivery-evidence`. Close the scratch space afterwards.

## Risks

- Live leftovers after the merge: `~/.config/rex` links and the loaded `com.eirvandelden.rex-golden-ratio` LaunchAgent (last exit 4). Before `/finish`, Etienne runs from the main checkout: `launchctl bootout gui/$(id -u)/com.eirvandelden.rex-golden-ratio`, then `stow -D -t "$HOME" rex`, then trashes any dangling links under `~/.config/rex` and `~/Library/LaunchAgents`. The PR body lists these steps.
- Stow from a worktree: the fix only takes effect once `git` and `herdr-app` are stowed from main after the merge; both change together.
- dotfiles-work's live test passes `--no-pane`: inside herdr-app it makes a change space for a temporary worktree until the follow-up lands.
- Any other "make nothing" copy of a hand-off that still passes `--no-pane` would now make a login-shell space first. Only the herdr-app hand-off exists in this repository; the grep in Proof covers it.
- The here plan's `worktree-create` call can wait up to 10 s for `space.new`.
- A space that herdr-app shows after the timeout holds only a login shell; the sweep's `close-at` removes it later.
- A large bundled diff: the Rex removal goes in separate commits so a reviewer can read the fix on its own.

## Proof

- An agent in herdr-app runs `worktree-create --no-pane up-tiers` and gets a change space with a login shell, no focus → `test/worktree_pane_herdr_app_test.rb` `test_worktree_create_with_no_pane_makes_the_change_space_with_a_shell`
- The call makes nothing when the change space exists → `test/worktree_pane_herdr_app_test.rb` `test_worktree_create_with_no_pane_makes_nothing_when_the_change_space_exists`
- herdr-app refuses the space: one warning, no pane, path printed, exit 0 → `test/worktree_pane_herdr_app_test.rb` `test_worktree_create_with_no_pane_warns_and_opens_nothing_when_herdr_app_makes_no_space` (real command chain; asserts one stderr warning, stdout equal to the path, exit 0, no split)
- herdr-app shows the space only after the timeout: same contract → `test/worktree_pane_herdr_app_test.rb` `test_worktree_create_with_no_pane_warns_and_opens_nothing_when_the_space_comes_too_late`
- The herdr-app plan hand-off makes one change space whose only terminal is the plan agent → `test/herdr_app_worker_scripts_test.rb` `test_plan_hand_off_opens_a_change_space_and_shows_it` (existing)
- `--no-space` makes no space and no pane in herdr-app → `test/worktree_pane_herdr_app_test.rb` `test_worktree_create_with_no_space_makes_no_change_space`
- herdr TUI: `--no-pane` opens no pane; a plain call opens one below → `test/worktree_create_test.rb` `test_no_pane_flag_skips_opening_a_pane` (existing), `test_inside_herdr_it_opens_a_pane_rooted_in_the_new_worktree` (existing), `test/worktree_pane_test.rb` `test_space_does_nothing_inside_herdr`
- `--no-pane` prints only the path → asserted in `test_worktree_create_with_no_pane_makes_the_change_space_with_a_shell`
- No Rex reference remains and the suite is green → check: `git grep -n -i -E '(^|[^[:alnum:]])rex([^[:alnum:]]|$)' -- ':!docs/changes'` and `git ls-files ':!docs/changes' | grep -i -E '(^|[^[:alnum:]])rex([^[:alnum:]]|$)'` print nothing; `bin/test` exits 0
- `install.sh` runs only tasks that exist → `test/install_tasks_test.rb` `test_every_task_install_sh_runs_exists_and_is_executable`
- No `play-tone.sh` hook runs → `test/agent_coexistence_config_test.rb` `test_claude_hooks_run_no_play_tone_script`
- Invariant: `--no-space` wins over `--no-pane`, enforced by `Create#opening` → `test/worktree_create_test.rb` `test_no_space_wins_over_no_pane`
- Invariant: a change space made by `worktree-create` never takes focus, enforced by `herdr-app-pane`'s focus check → `test/herdr_app_pane_cli_test.rb` `test_change_space_refuses_focus`
- Live: a change space appears in the herdr-app sidebar for a scratch worktree, focus stays, with `HERDR_APP_PANE` pointing at this worktree's CLI → check: `delivery-evidence record --kind check --name no-pane-change-space`

Per changed file, the unit tests expected:
- `worktree-create`: `test_no_space_flag_opens_no_pane_in_herdr`, `test_no_space_flag_still_records_the_worktree`, `test_no_space_flag_is_recognised_before_the_name_too`, `test_no_space_wins_over_no_pane`.
- `worktree-pane`: `test_space_runs_herdr_app_pane_open_change_space`, `test_space_does_nothing_inside_herdr`, `test_space_does_nothing_outside_any_backend`, `test_space_without_a_path_prints_usage_and_exits_one`.
- `herdr-app-pane`: `test_open_accepts_change_space`, `test_change_space_refuses_focus`.
- `panes.rb`: `test_change_space_open_makes_a_change_space_with_a_login_shell`, `test_change_space_open_does_nothing_when_the_space_exists`, `test_change_space_open_warns_and_opens_nothing_when_no_space_can_be_made`.

Test setup: the existing `HerdrAppHarness` (stub `herdr-app` and `hc`, real `herdr-app-pane`), the `worktree_create_test.rb` git fixture and herdr stub, and the logging `herdr-app-pane` stub (`HERDR_APP_PANE`).

---
Domain skills applied: software-design, glossary, diagrams, dotfiles-maintenance, object-oriented-design.

## Critique

### Round 1 (Codex gpt-6.1-sol, medium)

- Deleting install task 53 breaks `install.sh`, whose `run_task` exits on a missing task → fixed (In scope and Files that change drop the `run_task` line; new `test/install_tasks_test.rb` checks every scheduled task exists and is executable)
- The Rex inventory misses `Helpers#rex_bin` and Rex references in `herdr_app_worker_scripts_test.rb` and `herdr_app_panes_test.rb:792` → fixed (all three added to Files that change)
- `git grep -E '\brex\b'` matches nothing on macOS, so the check gives false assurance → fixed (portable boundary pattern, over contents and file names, in Acceptance criteria and Proof)
- The design does not enforce "never made twice" under concurrent calls → fixed (Constraint and invariant 5 narrowed to "no space when one already exists"; no serialization added, because a plain call has the same race today and Etienne asked for no new machinery)
- A `Panes` unit test cannot prove the `worktree-create` process contract on refusal → fixed (two integration tests through the real command chain, for refusal and for a late space, assert one warning, the path on stdout, exit 0 and no split)
- The live check can exercise the stowed `herdr-app-pane`, which lacks `--change-space` → fixed (step 9 and the live Proof line set `HERDR_APP_PANE` to this worktree's CLI)
- The `plan` skill's step 1 says the here backend opens no pane, which the fix contradicts → fixed (step 1 of `plan/SKILL.md` joins the docs in scope and Files that change)
