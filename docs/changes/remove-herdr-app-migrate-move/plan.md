# Plan: Remove herdr-app-migrate move

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-02). Type: chore. Delivery: autonomous. Codex review: no.

## Problem

`herdr-app-migrate move` rebuilt the spaces of one machine on this computer. It existed only to retire the `work` core. The `work` core is retired and Etienne finished the hand steps. The command, its class, its tests and its runbook section are now dead weight that a reader still has to understand.

## Proposed outcome

`herdr-app-migrate` knows `build`, `stale` and `close` only. `move` is an unknown command: it prints the usage line and exits 1. The runbook no longer describes the retirement. Nothing that only the move used stays behind.

## Affected users and systems

- Etienne, as the only user of `herdr-app-migrate`.
- `herdr-app/.local/bin/herdr-app-migrate` and its library under `herdr-app/.local/share/herdr-app-migrate/`.
- `test/herdr_app_migration_test.rb` and `test/herdr_app_migrate_cli_test.rb`.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md`.

## Constraints

- `build`, `stale` and `close` keep their behaviour and their tests.
- Edit sources in `~/Developer/dotfiles` (this worktree), never the links in `~/`. No `stow` without instruction.
- Permissions: none needed. No gems, packages, system tools, migrations or deploy files.

## In scope

- Remove the `move` function, its `when "move"` branch and `move` from the command whitelist in `herdr-app-migrate`.
- Remove `move` from the `USAGE` string and from the header comment of `herdr-app-migrate`.
- Remove `listed_space` from the require list, and the `herdr-app-agents/agent_record` require, which only `move` used.
- Delete `herdr-app/.local/share/herdr-app-migrate/listed_space.rb` whole: only `move` reads `HerdrAppMigration::ListedSpace`.
- Delete `HerdrAppListedSpaceTest`, `listed_space` from the library require list, and the `agent_record` require from `test/herdr_app_migration_test.rb`.
- Delete the two move tests, the move usage test, and the move-only `seed_work_spaces` helper and `SESSION` constant from `test/herdr_app_migrate_cli_test.rb`.
- Add one CLI test: `move` is an unknown command.
- Delete the whole "Retire the work core" section of `herdr-app-cores.md`.

## Out of scope

- `Machine`, `Workspace`, `Pane::SHELL_IN`, `StaleSpaces`, `CommandLine`, `TuiSession`: `build`, `stale` and `close` still use them.
- `HerdrAppAgents::AgentRecord#resume_line` and `RecordStore`: `herdr-app-agents` still uses them.
- Any other section of `herdr-app-cores.md`, including "Stale spaces" and "Migration from the TUI".
- Stowing, restowing or trashing links in `~/`. After merge, Etienne may find a dangling `~/.local/share/herdr-app-migrate/listed_space.rb` link; that cleanup is his.

## Acceptance criteria

- Running `herdr-app-migrate move --machine work` prints the usage line, exits 1 and creates no space.
- The usage line names `build`, `stale` and `close`, and no longer names `move`.
- `herdr-app-migrate build`, `stale` and `close` behave as before: their existing tests stay green.
- The runbook has no "Retire the work core" section and no mention of `herdr-app-migrate move`.

## Decisions

- Delete the `herdr-app-migrate move` subcommand ("yes, let's delete herdr-app-migrate move") — the work core is retired and the hand steps are done, so the command has no use left.
- Type is `chore` — a removal with a clear scope.
- Keeping `move` for later is rejected — the work core no longer exists, and PR #308 deferred only this removal.
- Delete the whole "Retire the work core" runbook section — the retirement is done; git history keeps the old steps.
- Autonomous delivery — Etienne chose it over step-by-step; no reason given beyond the choice.
- No Codex review — a deletion chore with a small diff; the Claude reviewer suffices.

## Open questions

None.

## Design

### Domain terms

Machine, Core, Agent record (GLOSSARY.md). No new terms.

### Diagrams

Before: `herdr-app-migrate` → `build` → `TuiSession`, `Workspace`, `Machine`; `stale`/`close` → `StaleSpaces`; `move` → `HerdrAppAgents::RecordStore`; `move` → `ListedSpace` → `Machine`, `Pane::SHELL_IN`, `HerdrAppAgents::AgentRecord`. After: `move` and both of its outgoing edges are gone; every other edge stays.

### Signatures

Removed: `move(from)` in the executable; `HerdrAppMigration::ListedSpace.listed`, `#initialize`, `#move_to`. No new or changed signatures.

Not checked: the dotfiles repository has no Steepfile.

### Complexity

Not affected: removal only.

### Invariants

`Machine` stays the only sender of create commands; `build` still sends no closing command (`HerdrAppBuildSendsNoClosingCommandTest`).

### Alternatives

- Keep `move` behind a hidden flag: rejected, the work core is gone.
- Keep `listed_space.rb` for a future machine move: rejected, no reader; git history keeps it.

## Design decisions

None beyond `## Decisions`.

## Integration points

- `herdr-app` CLI (`herdr-app ls`, `herdr-app do`): no longer called by a move.
- `herdr-app-agents` record store: no longer read by `herdr-app-migrate`.

## Files that change

- `herdr-app/.local/bin/herdr-app-migrate` — drop `move`, its branch, whitelist entry, usage text, header mention, `listed_space` and `agent_record` requires.
- `herdr-app/.local/share/herdr-app-migrate/listed_space.rb` — delete.
- `test/herdr_app_migration_test.rb` — delete `HerdrAppListedSpaceTest`, `listed_space` from the library require list, and the `agent_record` require.
- `test/herdr_app_migrate_cli_test.rb` — delete move tests and move-only helpers; add the unknown-command test.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` — delete "Retire the work core".

## Order of work

1. Replace `test_move_without_a_machine_exits_1_with_the_usage_line` with `test_move_is_an_unknown_command`. Run it, watch it fail (the usage line still names `move`, and `move --machine work` exits 0).
2. Remove `move` from `herdr-app-migrate`. The new test passes.
3. Delete the two remaining move CLI tests, `seed_work_spaces` and `SESSION`.
4. Delete `listed_space.rb`. In the migration test, delete `HerdrAppListedSpaceTest`, `listed_space` from the library require list, and the `agent_record` require.
5. Delete the runbook section.
6. Run `bin/test test/herdr_app_migrate_cli_test.rb`, `bin/test test/herdr_app_migration_test.rb`, then `bin/test`, rubocop and markdownlint on touched files. `grep -rn "HerdrAppMigration::ListedSpace\|ListedSpace\b" herdr-app test` finds nothing; neither require list in `herdr-app-migrate` or `test/herdr_app_migration_test.rb` names `listed_space`. The unrelated `listed_space` helper in `herdr-app/.local/share/herdr-app-pane/panes.rb` stays.

## Risks

- A hidden reader of `ListedSpace` or of the `agent_record` require breaks: the grep in step 6 and the full suite catch it.
- A blind grep for `listed_space` hits `panes.rb`, whose private `listed_space(terminal)` helper is unrelated: leave it.
- A stowed link to `listed_space.rb` dangles after merge: out of scope, noted for Etienne.

## Proof

- `move --machine work` prints the usage line, exits 1, creates no space → `test/herdr_app_migrate_cli_test.rb` `test_move_is_an_unknown_command`
- The usage line names build, stale and close but not move → `test/herdr_app_migrate_cli_test.rb` `test_move_is_an_unknown_command`
- build, stale and close behave as before → `bin/test test/herdr_app_migrate_cli_test.rb` and `bin/test test/herdr_app_migration_test.rb`, existing tests green
- The runbook has no retirement section or move mention → check: `grep -n "Retire the work core\|migrate move" agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` prints nothing
- Invariant: build sends no closing command, enforced by `Machine` → `test/herdr_app_migration_test.rb` `test_build_sends_no_closing_or_tui_changing_command`

Per changed file, the unit tests expected:
- `herdr-app/.local/bin/herdr-app-migrate`: `move is an unknown command`.

Test setup: the existing CLI stub and `migrate` helper; no records seeded.

---
Domain skills applied: ruby-style, glossary.

## Critique

### Round 1 (Codex gpt-6.1-sol, medium)

- Step 4 leaves the `listed_space` require in `test/herdr_app_migration_test.rb` line 9, so deleting the file breaks the whole test file with LoadError → fixed (In scope, Files that change and step 4 now remove `listed_space` from that require list)
- Step 6's grep for `listed_space` can never come back clean, because `herdr-app-pane/panes.rb` has an unrelated `listed_space` helper → fixed (step 6 greps for the `ListedSpace` class and checks both require lists; Risks names the `panes.rb` helper as one to leave)
- The Design diagram shows `ListedSpace` reading `RecordStore`, but the `move` function reads the store and `ListedSpace` only consumes `AgentRecord` objects → fixed (the diagram now has `move` reading `RecordStore`, and `ListedSpace` depending on `AgentRecord`)
