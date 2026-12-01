# Plan: Retire the work herdr core

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-01). Type: refactor. Delivery: autonomous. Codex review: no.

## Problem

herdr-app runs two herdr cores on this computer: `default` (personal) and `work`, which the default core knows as the machine `work`. Etienne wants work to be a group of spaces in the one default core, not a separate session. Today the dotfiles still start and register the work core on every install, color its spaces orange, switch the window theme per core, and document two cores. The live work spaces and their agents (6 spaces today) exist only on the work core, so stopping it today ends that work.

## Proposed outcome

- A fresh install starts and registers no `work` core.
- One command recreates every work space, with its tabs, panes and running agents, in the default core.
- The window keeps its right sidebar and the blue Solunized theme, with the stock `spaces` list; nothing in the package colors or themes by core.
- No doc, skill or glossary entry describes a `work` core as current.
- Etienne retires the live work core by hand, from a plain terminal, with the steps under "Hand steps after merge".

## Affected users and systems

- Etienne's herdr-app window and the two herdr-core sessions on his Mac.
- The installer: `install.sh` and task 27.
- The `herdr-app` stow package: layout, mods, themes, `herdr-app-migrate`.
- Agents that read the `herdr-app-tabs` skill and the `dotfiles-maintenance` references.
- Not affected: the private `dotfiles-work` overlay. It holds no herdr or `HC_SESSION` reference.

## Constraints

- The dotfiles repository is public: no work references in committed files.
- A core restart or stop ends every agent of that core. Start, stop or restart a core only from a plain terminal, never from an agent shell.
- No agent in this change starts, stops or restarts the real `default` or `work` core, or sends a `herdr-app do` command to Etienne's own window. Tests use stubs. Behaviour checks use a sandbox home and scratch cores (`dotfiles-maintenance` `references/herdr-app-look.md`, "Check the look in a sandbox").
- Edit sources in `~/Developer/dotfiles`, never the links in `~/`. No `stow` without instruction.
- Permissions: none needed. No gems, packages, system tools, migrations or deploy files.

## In scope

- A one-off command `herdr-app-migrate move --machine work` that recreates the spaces of machine `work` in the default core.
- Removing task `install/tasks/27_register_work_core.sh`, its `install.sh` line and its test.
- The look: rename layout `cores` to `right` and mod `tabs-cores` to `tabs-right`; the layout uses the stock `spaces` mod; remove `spaces-cores`, `core-look` and the two orange themes, and their tests.
- Docs: the `herdr-app-tabs` skill and its test, the `dotfiles-maintenance` skill and references `herdr-app-cores.md` and `herdr-app-look.md`, and `GLOSSARY.md`, rewritten for one core, with the hand steps to retire the live core.

## Out of scope

- The folder mod that groups work spaces (later change `space-per-change-with-folders`). That change also removes the move command.
- The generic multi-core code: `herdr-app-pane` `Machine` and the `<machine>/` address prefix, `herdr-app-agents` records and restore per core, `herdr-app-migrate build|stale|close --machine`. It stays. Only `work` examples in docs and code comments change; test fixtures keep their second core.
- Any environment isolation for work: the work core isolated nothing.
- Split geometry: moved panes split to the right in listed order. Ratios and shapes are not kept.
- A shell pane's own folder: a moved shell starts in its space folder.
- Stopping the work core, removing the machine, `stow`, the layout switch and trashing dangling links: Etienne does these by hand.

## Acceptance criteria

- The installer starts no `work` core and registers no `work` machine. Example: on a Mac, `install.sh` runs no `27_register_work_core.sh`, and that file is gone.
- After `herdr-app-migrate move --machine work`, every work space exists on this computer with the same name, folder and tab names. Example: work space `alpha` with tabs `main` (two panes) and `logs` (one pane) becomes personal space `alpha` with tab `main` of two panes, the second split right of the first, and tab `logs` of one pane.
- A pane that shows Claude or Codex on the work core, and has an agent record of core `work` under its terminal, resumes that session. Example: `work/t20` shows `claude-code` and `work/t20.json` holds session `S` with `--permission-mode auto`; the new pane runs `cd <cwd> && claude --resume S --permission-mode auto`, then a login shell.
- Every other pane gets a login shell in the space folder. Example: a shell pane, a shown agent without a record, and a shell pane with a stale record all get a shell.
- A work space whose name already exists on this computer is skipped and printed as `skipped\t<name>`; a second run of the move creates nothing.
- A work space with an empty tab refuses the whole move before any space is created.
- The move never closes or changes a work space.
- The `right` layout shows the sidebar on the right, the stock `spaces` list, and the `tabs-right` bar clear of the traffic lights; `herdr-app check` accepts every mod in the package.
- Outside `docs/changes/`, no committed file names `spaces-cores`, `core-look`, `tabs-cores`, `layouts/cores.json`, `solunized-*-orange` or `27_register_work_core`, and the `herdr-app-tabs` skill names no `work` core.

## Decisions

- Retire the `work` herdr core and its machine registration; work becomes a folder of spaces in the default core (later change `space-per-change-with-folders`) — Etienne wants work to be a folder, not a separate session.
- This change comes first and removes only the work-core machinery; it does not add the folder mod — keeps the change small and independent.
- The work core only grouped spaces; plan no replacement for environment isolation — Etienne confirmed it isolated nothing.
- Recreate the work spaces and their running agents in the default core — keep the work in progress.
- Build a one-off move command for that, not a hand runbook — no reason given.
- Keep it simple: lean on built-in herdr-app commands and existing code; no new clash logic, no geometry — Etienne: "we are leveraging mostly built in functionality, so keep it simple".
- Same spaces, tabs and panes; panes split to the right, geometry not kept — all work and agents survive; shape may differ.
- Keep the right sidebar; rename `cores` to `right` and `tabs-cores` to `tabs-right`; stock `spaces` replaces `spaces-cores`; `core-look` and the orange themes go — one core has no work pair; names stop saying cores.
- Keep the generic multi-core code — smaller diff; a later remote machine still works; the move reuses it.
- Keep the move command and the retirement in one plan and one PR — Etienne chose one PR over a split.
- Remove the move command in the folder change — no separate chore.
- The folder change needs only stock `spaces` in the layout from this change — nothing else to prepare.
- Design B, `ListedSpace` on the existing `Machine` and `RecordStore` — one new class, no existing class changes, so the later deletion is clean.
- Accept the check-then-quit window after the move: check each resumed agent, then quit the originals — no agent is lost if a resume fails.
- Autonomous delivery, no Codex review — fewer touch points; default reviewer only.

## Open questions

None.

## Design

### Domain terms

Glossary terms used: Core, Machine, Space, Personal space, herdr-app address, hc address, Agent record, Resume line, Personal pair.

No new glossary terms: the move command is temporary. In code and docs, a "listed space" is a space as `herdr-app ls` lists it, and a "shown agent" is a listed terminal whose `app` is `claude-code` or `codex`.

Glossary edits on acceptance (one commit, `docs: glossary terms for retire-work-core`):
- Remove **Owned theme**, **Hand pick**, **Work mark**, **Work pair** and **Work space**; `core-look` was their only user, and the folder change defines its own term for work spaces.
- **Core**: example `default` only.
- **Machine**: "or a core that `hc machine add` registered with the default core"; no `work` example.
- **herdr-app address**: example `<machine>/t25`.
- **Dist themes**: `solunized-{light,dark}-blue.json`.

### Diagrams

Before: two cores, the window themes and colors by machine.

```mermaid
classDiagram
  class Task27["install task 27"]
  class WorkCore["work core"]
  class DefaultCore["default core"]
  class CoresLayout["layouts/cores.json"]
  Task27 --> WorkCore : starts
  Task27 --> DefaultCore : hc machine add work
  CoresLayout --> spaces_cores : sidebar list, work mark
  CoresLayout --> core_look : theme pair per machine
  CoresLayout --> tabs_cores : tabs bar
```

After: one core; the move command exists until the folder change.

```mermaid
classDiagram
  class ListedSpace {
    +listed(machine_name, records:, command_line:)$ Array~ListedSpace~
    +move_to(machine) Array~String~
  }
  class Machine {
    +space?(name) bool
    +new_space(name:, folder:, tab:, argv:) Created
    +new_tab(space:, name:, folder:, argv:) Created
    +split(pane:, direction:, argv:) Created
  }
  class RecordStore {
    +records() Array~AgentRecord~
  }
  class AgentRecord {
    +core String
    +terminal String
    +resume_line() String
  }
  class CommandLine {
    +json(command) Hash
  }
  ListedSpace --> Machine : sends creates to
  ListedSpace --> AgentRecord : uses resume line of
  ListedSpace --> CommandLine : herdr-app ls
  RecordStore --> AgentRecord : loads
  class RightLayout["layouts/right.json"]
  RightLayout --> spaces : stock sidebar list
  RightLayout --> tabs_right : tabs bar
```

```mermaid
sequenceDiagram
  participant Bin as herdr-app-migrate move
  participant Store as RecordStore
  participant LS as ListedSpace
  participant M as Machine("")
  Bin->>Store: records
  Bin->>LS: listed("work", records:)
  LS->>LS: herdr-app ls, keep machine == "work", refuse empty tabs
  loop each listed space
    Bin->>LS: move_to(M)
    LS->>M: space?(name)
    alt name exists
      LS-->>Bin: ["skipped\t<name>"]
    else
      LS->>M: new_space(first tab, first row argv)
      LS->>M: split(previous pane, "right", argv) per further row
      LS->>M: new_tab(...) then splits, per further tab
      LS-->>Bin: one line per terminal row
    end
  end
```

ER and state diagrams: not affected; no database and no new states.

### Signatures

`HerdrAppMigration::ListedSpace` — new, `herdr-app/.local/share/herdr-app-migrate/listed_space.rb`. One space of a machine as `herdr-app ls` lists it, rebuilt as a personal space with shells and resumed agents.

```ruby
AGENTS = %w[claude-code codex].freeze
# The resume line arrives as $1, so no listed text is part of the outer shell string; the agent's exit leaves a login shell.
AGENT_THEN_SHELL = 'exec "${SHELL:-/bin/sh}" -l -i -c "$1"'.freeze

# The listed spaces whose "machine" is machine_name, each with the agent records of core machine_name.
# Refusal, before anything is created, when a listed space has no tab or a tab has no terminal.
#: (String machine_name, records: Array[HerdrAppAgents::AgentRecord], ?command_line: CommandLine) -> Array[ListedSpace]
def self.listed(machine_name, records:, command_line: CommandLine.new)

#: (Hash[String, untyped] row, Array[HerdrAppAgents::AgentRecord] records) -> void
def initialize(row, records)

# Skips when machine has a space with this name: answers ["skipped\t<name>"].
# Else builds the space, its tabs in order, and each tab's further terminals as right splits of the pane made before.
# Answers one "<space>\t<tab>\t<listed terminal>\t<new pane>\t<claude-code <session> resumed|shell>" line per row.
# A Refusal after space.new reads "space <name> is incomplete: ...".
#: (Machine machine) -> Array[String]
def move_to(machine)
```

Private: `argv(row)` — a shown agent with a record keyed by its hc address gets `["sh", "-c", AGENT_THEN_SHELL, "sh", "#{record.resume_line}; exec \"${SHELL:-/bin/sh}\" -l"]`; any other row gets `["sh", "-c", Pane::SHELL_IN, "sh", folder]`. `fill(machine, tab, first_pane)` splits the further rows of one tab.

`herdr-app/.local/bin/herdr-app-migrate` — changed: requires `listed_space` and `../share/herdr-app-agents/agent_record` through the real path, as the file does today; the command whitelist gains `move`; `USAGE` gains `move`.

```ruby
# Rebuilds every space of machine `from` as a personal space; resumes shown agents from their agent records.
#: (String from) -> void
def move(from)
```

One `Machine.new("")` serves the whole run, so its `@built` also catches two work spaces with one name.

Reused unchanged: `Machine`, `CommandLine`, `Refusal`, `Pane::SHELL_IN`, `HerdrAppAgents::RecordStore#records`, `AgentRecord#core`, `#terminal`, `#resume_line`. Untouched: `Layout`, `Tab`, `Workspace`, `AgentSession`, `TuiSession`, `StaleSpaces`.

Not checked: this repository has no Steepfile; the unit tests, the CLI test and rubocop are the checks.

### Complexity

S listed spaces, of which C are created (not skipped); T' tabs and P' terminal rows in the created spaces; R valid record files.

- `herdr-app ls`: 1 (listed) + 1 (`Machine` names, memoised, sent on the first `space?`) + T' (`Machine` finds the first pane after each `space.new` and `tab.new`).
- `herdr-app do`: exactly P' create commands. A skipped space costs none.
- Records: one glob and 2R file reads per run (`RecordStore#load` reads each file once to parse and once in `written_at`), then a linear `find` over the records of the source core per row (a handful of records, so no index).

### Invariants

- A run creates no space when any listed space has no tab or a tab with no terminal. Enforced by `ListedSpace.listed`, which builds every space before the first move.
- No space is built under a name this computer already lists or the same run built. Enforced by `Machine#space?`.
- Only a shown agent with a record of the source core and the same hc address is resumed; every other row gets a login shell. Enforced by `ListedSpace#argv`.
- No listed text or record field enters the outer `sh -c` string: the resume line and the folder travel as positional parameters, and the resume line is `AgentRecord#resume_line`, Shellwords-quoted from validated fields. Enforced by `AGENT_THEN_SHELL` and `Pane::SHELL_IN`.
- The move sends only `space.new`, `tab.new` and `pane.split`, never a close. Enforced by `Machine`, which has no close method.
- Assumption, unchecked: the machine name equals the core name of the record folder (`work`).

### Alternatives

- **A: reuse the TUI build path.** A `ListedMachine` source yields `Workspace`s, `Layout.row` invents unit rectangles so the guillotine cut yields right splits, and `AgentSession` gains `flags`. Gives `--dry-run` for free. Rejected: it changes TUI code, couples to the cut algorithm through fake geometry, and stretches TUI terms, all for a command the next change deletes.
- **B: `ListedSpace` on `Machine` (chosen).** One new class, one CLI branch, no existing class changes.
- **Hand runbook, no code.** Rejected by Etienne in favour of a command.

## Design decisions

- No `--dry-run`. `stale --machine ''` lists every personal space, not only the moved ones, so the runbook saves that listing before the move. To undo a wrong run, Etienne closes only the ids that are new in a second listing, or the id an "incomplete" refusal names, with `close --machine ''`, then runs the move again. A half-built space is skipped on rerun until Etienne closes it, as `build` does today.
- A stale record for a terminal that shows an agent resumes the recorded session; no check that the record matches the shown process. Acceptable for a one-off run that Etienne checks pane by pane.
- `references/herdr-app-cores.md` keeps its file name; its title and sections change. Keeps links stable for the short time before the folder change.

## Integration points

- herdr-app CLI: `herdr-app ls`; `herdr-app do space.new|tab.new|pane.split` through `Machine`.
- `herdr-app-agents` agent records under `<state>/herdr-app/agents/work/`.
- `hc` is not called by the move.

## Files that change

- `herdr-app/.local/share/herdr-app-migrate/listed_space.rb` — new: `ListedSpace`.
- `herdr-app/.local/bin/herdr-app-migrate` — `move` command, requires, usage; header comment names the move.
- `test/herdr_app_migration_test.rb` — `ListedSpace` unit tests.
- `test/herdr_app_migrate_cli_test.rb` — the move integration test; stub seeds a work space and `XDG_STATE_HOME` records.
- `install/tasks/27_register_work_core.sh` — deleted.
- `install.sh` — drop the `run_task "27_register_work_core.sh"` line.
- `test/herdr_app_work_core_test.rb` — deleted with the task it tests.
- `herdr-app/.config/herdr-app/layouts/cores.json` → `layouts/right.json` — renamed; `tabs-cores` → `tabs-right`, `spaces-cores` → `spaces`, `core-look` block removed.
- `herdr-app/.config/herdr-app/mods/tabs-cores/` → `mods/tabs-right/` — renamed; asset paths in `main.js` follow the new name.
- `herdr-app/.config/herdr-app/mods/spaces-cores/`, `mods/core-look/` — deleted.
- `herdr-app/.config/herdr-app/themes/solunized-{light,dark}-orange.json` — deleted.
- `test/herdr_app_look_test.rb` — drop core-look, work-mark, orange and `spaces-cores` tests; rename `cores`/`tabs-cores`; keep sidebar, cards, blue-theme and tabs-clone tests.
- `test/herdr_app_package_test.rb` — file list and layout-mod tests follow the renames and removals; the `spaces-cores` tests go.
- `agents/.agents/skills/herdr-app-tabs/SKILL.md` and `test/herdr_app_tabs_skill_test.rb` — "Your own core" names `default` only.
- `agents/.agents/skills/dotfiles-maintenance/SKILL.md` — reference lines for one core.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` — drop "The work core" and "The cores layout"; add the move command and the hand steps; rewrite "After a core restart" for the one `default` core ("after the core runs") and "Migration, per side" with `--machine ''` and a neutral `<machine>` example in place of `--machine work`; the leader section stays.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-look.md` — drop the orange themes, theme pair per core, hand-pick rule and work mark; `tabs-right`; sandbox steps without a work machine.
- `herdr-app/.local/share/herdr-app-pane/machine.rb` and other code comments with a `work` example — neutral machine name.
- `GLOSSARY.md` — edits listed under Domain terms.

## Order of work

1. Write `test_move_rebuilds_the_work_spaces_on_this_computer_and_resumes_their_agents` in `test/herdr_app_migrate_cli_test.rb`; run it; watch it fail on the unknown `move` command.
2. Write the `ListedSpace` unit tests; build `listed_space.rb` red/green, one test at a time.
3. Wire `move` into `herdr-app-migrate`; the acceptance test goes green.
4. Delete task 27, its `install.sh` line and its test.
5. Rename the layout and the tabs clone, switch to stock `spaces`, delete `spaces-cores`, `core-look` and the orange themes; update the look and package tests; run them.
6. Update the skill, its test, the references, code comments and the glossary.
7. Check: `bin/test`, rubocop, shellcheck, yamllint, markdownlint, `herdr-app check` per mod, and the grep criterion.
8. Sandbox check of the move and the `right` layout; record the evidence.

## Hand steps after merge

Etienne runs these from a plain terminal, never from an agent shell:

1. Pull `main` in the main checkout. Restow the `herdr-app` package with `-t "$HOME"`. Find dangling links under `~/.config/herdr-app` and `~/.local/share/herdr-app-migrate` and trash them.
2. `herdr-app do layout.switch --name right`.
3. Save `herdr-app-migrate stale --machine ''`. Run `herdr-app-migrate move --machine work`. Read the printed lines.
4. Give every original work agent a verified replacement before step 5. Check each resumed agent against its work pane. A space printed as `skipped`, or a work agent whose pane got a shell (no record), moves by hand: create the space, or run `claude --resume <id>` or `codex resume <id>` in its pane. Then quit each work agent. Until then one session runs in two processes; type in neither copy.
5. `herdr-app-migrate stale --machine work`, then `herdr-app-migrate close --machine work <ids>`.
6. `HC_SESSION=default hc machine rm work`.
7. `HC_SESSION=work hc server stop`.
8. Trash `~/.local/state/herdr-app/agents/work` and `~/.config/herdr-app/layouts/.state/cores.json`.

## Risks

- Resuming a live session twice: both copies can write. Mitigated by step 4: check, then quit the originals before typing.
- A stale record resumes an older session for a terminal that now runs a new one. Etienne sees it in step 4 and resumes by hand.
- Stow leaves dangling links for the removed mods and the renamed layout; step 1 trashes them.
- The window shows `cores` until step 2; between restow and step 2 the layout file is gone and herdr-app falls back to its default layout.
- Rejected: a split into two PRs, a hand runbook, reuse of the TUI builders, and dropping the generic multi-core code.

## Proof

- The installer starts and registers no work core → check: `git grep -n 27_register_work_core -- ':!docs/changes'` prints nothing and `install/tasks/27_register_work_core.sh` does not exist.
- Same spaces, folders, tab names and right splits → `test/herdr_app_migrate_cli_test.rb` `test_move_rebuilds_the_work_spaces_on_this_computer_and_resumes_their_agents`
- A shown agent with a record resumes with its flags → same test, plus `test/herdr_app_migration_test.rb` `test_a_shown_agent_with_a_record_resumes_its_session`
- Every other pane gets a shell → `test/herdr_app_migration_test.rb` `test_a_shown_agent_without_a_record_gets_a_shell`, `test_a_shell_row_with_a_record_gets_a_shell`, `test_a_record_of_another_core_is_ignored`
- A clashing name is skipped; a second run creates nothing → `test/herdr_app_migration_test.rb` `test_a_name_this_computer_lists_is_skipped`; second run in the CLI test
- An empty tab refuses before any create → `test/herdr_app_migration_test.rb` `test_listed_refuses_a_space_with_an_empty_tab`
- The move never closes a work space → CLI test asserts `calls.log` holds only `ls`, `space.new`, `tab.new` and `pane.split`
- The `right` layout: sidebar right, stock `spaces`, `tabs-right` → `test/herdr_app_look_test.rb` `test_the_sidebar_is_the_last_child_of_the_root`, `test_the_sidebar_keeps_the_spaces_and_agents_lists`, `test_the_tabs_bar_shows_the_cloned_tabs_mod`; `test/herdr_app_package_test.rb` `test_herdr_app_loads_every_mod_through_links`; check: sandbox shots per `references/herdr-app-look.md`
- No committed file names the removed names → check: `git grep -n -E 'spaces-cores|core-look|tabs-cores|layouts/cores\.json|solunized-(light|dark)-orange|27_register_work_core' -- ':!docs/changes'` prints nothing
- The skill names no work core → `test/herdr_app_tabs_skill_test.rb` `test_the_skill_states_how_hc_session_names_the_own_core` (rewritten)
- Invariant: no listed text in the outer shell string, enforced by `ListedSpace#argv` → `test/herdr_app_migration_test.rb` `test_a_shown_agent_with_a_record_resumes_its_session` asserts `argv[2] == AGENT_THEN_SHELL`
- Behaviour check, sandbox: a scratch core registered as a machine of a sandbox core holds one space with two tabs and a recorded agent; `HERDR_APP_HOME=<sandbox> herdr-app-migrate move --machine <scratch>` builds it on the sandbox's own machine → evidence recorded with `delivery-evidence`.

Per changed file, the unit tests expected:
- `herdr-app/.local/share/herdr-app-migrate/listed_space.rb`: `ListedSpace.listed keeps only the named machine's spaces`, `refuses a space with an empty tab`, `#move_to sends space.new with name, folder, first tab and machine ""`, `sends tab.new per further tab`, `splits further rows right of the pane made before`, `resumes a shown agent with a record`, `gives a shell otherwise`, `skips a listed name`, `wraps a split refusal as an incomplete space`.
- `herdr-app/.local/bin/herdr-app-migrate`: covered by the CLI test; `move` without `--machine` exits 1 with the usage line.

Test setup: the existing `FakeCommandLine` and app doubles in `test/herdr_app_migration_test.rb`; `RecordStore.new(root: tmpdir)` filled with `RecordStore#write`; the CLI test's `herdr-app` stub seeded with one `work` space and `XDG_STATE_HOME` pointing at a temp folder. No test reaches a real core or window.

---
Domain skills applied: software-design, glossary, diagrams, ruby-style, dotfiles-maintenance.

## Critique

### Round 1 (Codex gpt-6.1-sol, medium)

- Hand steps 4 to 7 can retire the work core while a skipped space or a recordless agent has no replacement, which breaks the promise that all agents survive. → fixed (hand step 4 now requires a verified replacement for every original agent and moves skipped spaces and recordless agents by hand before step 5)
- `stale|close --machine ''` lists every personal space, so it does not identify the spaces the move created. → fixed (the runbook saves the `stale` listing before the move; a wrong run closes only the new ids or the id an incomplete refusal names)
- The `herdr-app-cores.md` restore section says "after both cores run" and the migration section names `--machine work`, and the plan kept both. → fixed (Files that change now rewrites both for the one default core with neutral examples)
- Removing **Owned theme** leaves **Hand pick** defined through it. → fixed (Hand pick is removed with the other theme terms)
- `Checked by: steep check` has no Steepfile behind it. → fixed (Signatures now say not checked: no Steepfile; tests and rubocop are the checks)
- The complexity counts ignore skipped spaces and claim one read per record file, while `RecordStore#load` reads each file twice. → fixed (counts use created spaces only and 2R record reads)
