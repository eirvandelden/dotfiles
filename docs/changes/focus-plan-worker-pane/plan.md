# Plan: Focus the plan worker pane so Files and Changes show the worktree

Author: Etienne van Delden. Status: accepted (2026-11-30). Type: feature. Delivery: autonomous. Codex review: yes.

## Problem

In herdr-app, Etienne starts a chat in the main checkout and brainstorms there. The plan stage then runs in a new worktree, but the Files and Changes panels follow the focused pane's folder. Focus returns to the coordinator after every pane opens, so the panels keep showing the main checkout. Etienne cannot inspect `plan.md` or the changes in the worktree. A fresh plan worker would also re-ask what the brainstorm already settled.

## Proposed outcome

- An interactive plan stage opens its worker pane in the worktree and holds focus there, so the panels show the worktree.
- The worker starts with the brainstorm decisions and interviews only what is still open.
- In herdr-app on the main checkout, the plan skill hands off to that worker by default.

## Affected users and systems

- Etienne, in herdr-app (personal and work core).
- `herdr-app-pane open`, `Panes#open`, `hand-off-plan.sh` (herdr-app), and the plan skill.
- Not affected: the herdr TUI and Rex hand-off scripts, `worktree-create`, the implement stage.

## Constraints

- Playbook §7 rules 8, 9, 11, 12, 13: this change needs no gem, system tool, migration or deploy file. No permission to approve.
- The `~/.agents/bin/hand-off-plan` wrapper passes `"$@"` through unchanged (read and checked).
- Never add a linter disable comment (rule 2).
- Glossary clash: the glossary's **Pane backend** names the tool (herdr TUI, herdr-app, Rex). The plan skill's own "pane backend" is a different thing. This plan calls the skill's one the **pane hand-off**.

## In scope

- `focus:` keyword on `Panes#open`, `--focus` on `herdr-app-pane open`.
- `hand-off-plan.sh plan` passes `--focus` unless `--auto`; new `--brainstorm <file>` option.
- Plan skill: pane hand-off by default in herdr-app on the main checkout; the coordinator writes the brainstorm file first.
- New glossary terms: **Brainstorm file**, **Focus request**, **Pane hand-off**.

## Out of scope

- A mod or a fork of the `files` and `changes` panels that follows a worktree while focus stays in the main chat.
- Installing `herdr-md` (a separate change, planned next).
- The herdr TUI and Rex hand-off scripts; the implement and review stages.
- Cleaning old brainstorm files from the shared git directory.

## Acceptance criteria

- Interactive plan hand-off: after the worker's agent is up, the worker pane holds focus.
- `plan --auto` and `implement` hand-offs leave focus on the coordinator.
- A worker whose agent never starts closes its pane, and the previously focused pane has focus again.
- A refused `pane.focus` warns on stderr; the pane stays open and its terminal address is still printed.
- `herdr-app-pane open <cwd> --worktree --focus` is a usage error.
- With `--brainstorm <file>`, the worker prompt names the file and says its decisions are agreed.
- `--brainstorm` with a missing or empty file, or with `implement`, exits 1 before any worktree exists.
- `plan` started in herdr-app (`HC_TERMINAL_ID` set, `HERDR_ENV` not `1`) on the main checkout, with no argument, uses the pane hand-off.
- Each hand-off writes its own brainstorm file, so two hand-offs for one slug never overwrite each other.
- In the live window on the personal core, the focus request moves focus to the new pane, so Files and Changes follow it. Reading the panels on both cores is left to Etienne.

## Flagged concerns

- `Panes#open` reaches five parameters (one positional, four keywords) against the playbook limit of four. Chosen side: add `focus:`, run rubocop, and if it counts keywords, move the shared body into a private `place(cwd, command, row, placement)` that answers the `opened` hash (it has the pane address), and give `open` and `open_focused(cwd, command:, row:)` one call each. No disable comment either way.
- The restore inside `split` can already raise `Refusal` before `settle`, which leaves a live pane unrecorded. That is existing behaviour and out of scope; it is proposed as a separate fix.
- Focus after settle means the panels lag for up to `HERDR_APP_READY_TIMEOUT` seconds and may flicker once. Chosen side: accept it, because a failed start then leaves the window unchanged.

## Decisions

- Hand off by default in herdr-app — "needs no new habit from Etienne".
- Autonomous delivery with a Codex review of the diff — Etienne chose both.
- Design A: focus after the agent is up, a refused focus only warns — failure never leaves a stray focus.
- The live check proves the focus move only; Etienne reads the panels and the work core himself — opening the panels from a script takes over the window Etienne is working in, and the second review round asked for the proof or an amended line.
- Panels follow focus, no mod fork — keeps herdr updates working; the fork stays an option if the panels still annoy Etienne.

## Open questions

None.

## Design

### Domain terms

- **Coordinator**, **Row**, **Own space**: as in the glossary.
- **Brainstorm file** (new): a Markdown file the coordinator writes with `Decisions`, `Rejected`, `Constraints` and `Open questions`. The coordinator creates one per hand-off with `mktemp "<git-common-dir>/herdr-app/<slug>-brainstorm-XXXXXX"` and renames it to end in `.md`, as `hand-off-plan.sh` does for reports.
- **Focus request** (new): `focus: true` or `--focus`. The new pane holds focus when `open` returns.
- **Pane hand-off** (new): the plan skill's backend that starts a fresh plan worker through `hand-off-plan`.

### Diagrams

Before: `open` runs split, restores focus, settles, and returns.

```mermaid
sequenceDiagram
  participant S as hand-off-plan.sh
  participant P as Panes
  participant W as Window
  S->>P: open(worktree, row, new_row)
  P->>W: split
  P->>W: focus(previous)
  P->>W: await_agent
```

After:

```mermaid
sequenceDiagram
  participant S as hand-off-plan.sh
  participant P as Panes
  participant W as Window
  S->>P: open(worktree, row, new_row, focus true)
  P->>W: split
  P->>W: focus(previous)
  P->>W: await_agent
  alt agent up
    P->>W: focus(new pane)
  else timeout
    P->>W: close(new pane)
    P-->>S: Refusal, previous focus already restored
  end
```

### Signatures

`HerdrAppPane::Panes` (`herdr-app/.local/share/herdr-app-pane/panes.rb`) places and closes panes beside the coordinator.

```ruby
# Existing text stays. focus: true moves focus to the new pane once its agent is up; allowed for column and
# new_row only. A refused focus warns on stderr; the pane stays and its terminal is answered.
#: (String cwd, ?command: Array[String], ?row: String?, ?placement: Symbol, ?focus: bool) -> String?
def open(cwd, command: [], row: nil, placement: :column, focus: false)

# Best effort, like close_pane: a refusal warns and answers false.
#: (String pane) -> bool
def focus_pane(pane)
```

`open` raises `ArgumentError` first when `focus` is true and the placement is not in `STAGES`. After `settle` it calls `focus_pane(opened.fetch("pane")) if focus`. `split` and `Window` do not change.

`herdr-app/.local/bin/herdr-app-pane` (script): `open_options` accepts `--focus` and returns `{ row:, placement:, focus: }`. `--focus` with `--worktree` or `--unlisted` calls `usage!` before any herdr-app or hc call. USAGE gains `[--focus]`.

`hand-off-plan.sh` (script): usage `<stage> <slug> [--auto] [--brainstorm <file>]`. Arguments are parsed in a loop. `--focus` goes into the `open` call only when `stage = plan` and `auto = 0`. With `--brainstorm`, the prompt gains, after `role_instruction`: "Etienne already decided the points in `<path>` with your coordinator. Read it first, treat its Decisions as agreed and do not ask them again; interview only the Open questions and anything it leaves out. If you cannot read it, say so in your first message and interview in full."

Plan skill (`agents/.agents/skills/plan/SKILL.md`): "Choosing a backend" gains a first rule that mirrors the dispatcher's precedence: no argument, `HC_TERMINAL_ID` set, `HERDR_ENV` not `1` and the session in the main checkout (`git rev-parse --git-dir` equals `--git-common-dir`) means the pane hand-off; say in one line which backend was chosen and why. "Pane backend" gains, for herdr-app only (the herdr TUI and Rex scripts reject `--brainstorm`): the coordinator is not in plan mode for this hand-off, so it writes the brainstorm file first, then runs `hand-off-plan plan <slug> --brainstorm <file>`.

Not checked: this repository has no Steepfile and no `sig/` directory; signatures are inline `#:` comments only.

### Complexity

With `focus: false` the window calls match today's exactly. With `focus: true` the cost is one extra `herdr-app do pane.focus`. The brainstorm check is one file test and one `realpath`. No queries.

### Invariants

1. `focus: false` produces the same window calls as today. Enforced by the single `if focus` branch in `open`.
2. Focus is never given to a pane that settle closed, and a failed start leaves the previously focused pane focused (subject to a successful restore). Enforced by the call order inside `open`.
3. A refused focus never turns a live pane into an error. Enforced by `focus_pane`.
4. `focus` with a non-stage placement is rejected before any call, in `Panes#open` and in the CLI.
5. `hand-off-plan.sh` passes `--focus` only for `plan` without `--auto`. The other hand-offs keep the previously focused pane, as today.
6. A `--brainstorm` file that is missing or empty creates no worktree.
7. The prompt names a brainstorm file if and only if the flag was given.

### Alternatives

- Skip the focus restore in `split` (design B): smaller, but a failed start leaves herdr-app on an unplanned pane, and a refused focus after a live pane could trigger a retry and a second worker. Rejected.
- A new `focused_row` placement: mixes where a pane goes with who holds focus. Rejected.
- `hand-off-plan.sh` calls `pane.focus` itself: the script then knows herdr-app internals and focus flickers. Rejected.
- Focus by default for `new_row`, with an opt-out for `--auto`: implicit; changes every `new_row` caller. Rejected.
- Decisions inline in the prompt: quoting and size limits, and the worker cannot re-read it after compaction. Rejected.
- A fixed brainstorm path with no flag: a stale file could silently suppress the interview. Rejected.
- A mod that makes Files and Changes follow the worktree: separate, optional change; needs a regenerate-and-patch script to survive herdr updates.

## Design decisions

- Flag name `--brainstorm`, not `--brief`: matches the skill that produces the file.
- The brainstorm file is optional for the pane hand-off. Without it the worker interviews in full.

## Integration points

- herdr-app: `pane.split`, `pane.focus`, `pane.close`, `status`.
- `hc get` (agent status), through `Window#await_agent`.
- The `~/.agents/bin/hand-off-plan` dispatcher.

## Files that change

- `herdr-app/.local/share/herdr-app-pane/panes.rb` — `focus:` keyword, `focus_pane`.
- `herdr-app/.local/bin/herdr-app-pane` — `--focus` option and usage.
- `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh` — option loop, `--focus`, `--brainstorm`.
- `agents/.agents/skills/plan/SKILL.md` — default pane hand-off, brainstorm file step.
- `GLOSSARY.md` — three terms.
- `test/herdr_app_panes_test.rb`, `test/herdr_app_pane_cli_test.rb`, `test/herdr_app_worker_scripts_test.rb`, and the test that reads `plan/SKILL.md` (`test/artifact_chain_skills_test.rb`, to be confirmed).

## Order of work

1. Write the acceptance test for the first criterion (interactive plan hand-off focuses the worker pane), run it, watch it fail.
2. `Panes#open` `focus:` and `focus_pane`, with unit tests.
3. CLI `--focus`, with tests.
4. `hand-off-plan.sh` option loop, `--focus` rule, `--brainstorm`, with tests.
5. Plan skill text and the tests that read it (`autonomy_contract_test.rb`, `dispatchers_test.rb`).
6. Glossary terms, then run rubocop, markdownlint and the full test run.

## Risks

- The brainstorm file is prose with no schema; a worker may re-ask.
- The panels lag until the agent is up, and may flicker once.
- After an accepted plan the worker closes its own pane; herdr-app decides where focus lands.
- `open` reaches five parameters; see Flagged concerns.
- The existing test file names inside the three files are proposals until the implementer reads them.

## Proof

- Interactive plan hand-off focuses the worker pane → `test/herdr_app_worker_scripts_test.rb` `test_plan_hand_off_passes_focus`
- `plan --auto` and `implement` keep the previously focused pane → `test/herdr_app_worker_scripts_test.rb` `test_auto_plan_and_implement_do_not_pass_focus`
- A worker that never starts closes its pane and the previous focus is restored → `test/herdr_app_panes_test.rb` `test_open_with_focus_restores_focus_when_the_agent_never_starts`
- A refused `pane.focus` warns and keeps the pane → `test/herdr_app_panes_test.rb` `test_open_with_focus_warns_when_the_focus_is_refused`
- A refused `pane.focus` still prints the terminal and exits 0 → `test/herdr_app_pane_cli_test.rb` `test_refused_focus_prints_the_terminal_and_exits_zero`
- `--worktree --focus` is a usage error → `test/herdr_app_pane_cli_test.rb` `test_focus_with_worktree_is_a_usage_error`
- `--brainstorm` names the file in the prompt → `test/herdr_app_worker_scripts_test.rb` `test_brainstorm_file_is_named_in_the_prompt`
- A missing or empty brainstorm file, or `--brainstorm` with `implement`, exits 1 before a worktree exists → `test/herdr_app_worker_scripts_test.rb` `test_brainstorm_errors_create_no_worktree`
- Pane hand-off is the default in herdr-app on the main checkout, with the dispatcher's precedence and a unique brainstorm file per hand-off → `test/artifact_chain_skills_test.rb` `test_plan_skill_defaults_to_the_pane_hand_off_in_herdr_app`
- The worker pane holds focus after a focus request, so the panels follow it → check: in herdr-app on the personal core, run `herdr-app-pane open <worktree> --new-row --focus` with a short-lived agent and read `focused_pane` from `herdr-app status`; reading the panels and the work core is left to Etienne (see Decisions)
- Invariant: `focus: false` makes the same window calls as today, enforced by the single `if focus` branch → `test/herdr_app_panes_test.rb` `test_open_without_focus_makes_the_same_window_calls` (asserts the full call sequence, not only focus actions)
- Invariant: focus with a non-stage placement is rejected before any call, enforced in `open` and the CLI → `test/herdr_app_panes_test.rb` `test_open_with_focus_refuses_a_non_stage_placement`

Per changed file, the unit tests expected:
- `panes.rb`: `Panes#open` focuses after settle, `Panes#open` refuses focus on non-stage placements, `Panes#open` warns when focus is refused.
- `herdr-app-pane`: `--focus` reaches `open` as `focus: true`; absent means `focus: false`.
- `hand-off-plan.sh`: option loop accepts `--auto` and `--brainstorm`; rejects anything else.

Test setup: the existing fake herdr-app world in `test/herdr_app_harness.rb` and the PATH stubs in `test/herdr_app_worker_scripts_test.rb`. No new fixtures.

---
Domain skills applied: software-design, glossary, diagrams, ruby-style.

## Critique

### Round 1 (Codex)

- The worker tests target the herdr TUI suite, not herdr-app → fixed (Proof, Files and Test setup now name `test/herdr_app_worker_scripts_test.rb`)
- A refused focus restore inside `split` can abort opening a live pane before `settle` → dismissed: existing behaviour that this change does not touch; recorded under Flagged concerns as a separate fix
- "Focus never moves" contradicts the harness, where `pane.split` focuses the new pane first → fixed (criterion, invariant 2 and the diagram now promise that the previous focus is restored)
- Unfocused hand-offs keep the previously focused pane, not necessarily the coordinator → fixed (criteria and invariant 5 say "previously focused pane")
- The `open_focused` fallback cannot get the pane address from `open` → fixed (the fallback is now a private `place` that answers the `opened` hash)
- The backend rule ignores `HERDR_ENV` precedence and sends `--brainstorm` to unsupported scripts → fixed (the rule mirrors the dispatcher and the brainstorm step is herdr-app only)
- Writing the brainstorm file conflicts with plan mode → fixed (the pane hand-off runs outside plan mode in the coordinator, stated in the skill text)
- A fixed brainstorm filename allows concurrent overwrites → fixed (one `mktemp` file per hand-off, with a criterion)
- The proof does not verify the panels show the worktree → fixed (a live check on both cores, with `herdr-app shot`)
- Some proof lines exceed their tests → fixed (a CLI stdout and exit test, a full call-sequence test, and the skill assertions moved to the skill contract test)
- `Checked by: steep check` has no Steepfile behind it → fixed (replaced by a `Not checked:` line)
