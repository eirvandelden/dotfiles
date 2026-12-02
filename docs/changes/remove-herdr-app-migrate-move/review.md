# Review: remove-herdr-app-migrate-move

## Round 1 — 2026-12-02T09:25Z — f0e2ae80

No REVIEW.md or REVIEW.local.md in the repository; the reviewer defaults applied. Checks: `bin/test` 97 runs, 0 failures; rubocop on the three touched Ruby files, no offenses; markdownlint (no-hardwrap config) on the runbook and plan.md, clean.

Bugs: none. `move` now fails the command whitelist and aborts with the usage line before any herdr-app call. No reader of `HerdrAppMigration::ListedSpace` or of the `agent_record` require remains in `herdr-app` or `test`. `build`, `stale` and `close` paths are unchanged.

Security: none. Removal only; no new input, shell string or file write.

Compliance:

- `move --machine work` prints the usage line, exits 1, creates no space → `test_move_is_an_unknown_command` (exit 1, `assert_empty(creates)`).
- The usage line names build, stale and close, not move → `test_move_is_an_unknown_command` (`assert_match` on `build.*stale\|close`, `refute_match(/move/)`).
- build, stale and close behave as before → existing tests in both files, green.
- The runbook has no retirement section or move mention → grep for "Retire the work core" and "migrate move" prints nothing.
- Invariant, build sends no closing command → `test_build_sends_no_closing_or_tui_changing_command`, present and green.
- Every Proof test exists. Deleted tests (`HerdrAppListedSpaceTest`, two move CLI tests, the move usage test) cover only the removed command, as the plan's In scope lists; no build, stale or close test was weakened, skipped or deleted.

Design: no new public method, so no unsigned signature. No Law of Demeter chain or N+1 loop added. No glossary `Avoid:` word in the diff.

- [ ] Nit: the `migrate` test helper still passes `XDG_STATE_HOME` in its env. Commit acb3b8c1 added it for `move`'s `RecordStore`; nothing `herdr-app-migrate` loads reads it now, which contradicts the plan's "Nothing that only the move used stays behind" — `test/herdr_app_migrate_cli_test.rb:191` → fixed (Stop passing XDG_STATE_HOME to herdr-app-migrate in its CLI test)

## Round 2 — 2026-12-02T10:45Z — 7ec16a88

No REVIEW.md or REVIEW.local.md in the repository; the reviewer defaults applied. `origin/main` has no commits beyond the branch base. Checks: `bin/test` 140 files, 0 failed; `test/herdr_app_migrate_cli_test.rb` 12 runs and `test/herdr_app_migration_test.rb` 52 runs, 0 failures; rubocop on the three touched Ruby files, no offenses.

Round 1 nit verified: `migrate` no longer passes `XDG_STATE_HOME`. No file under `herdr-app/.local/share/herdr-app-migrate` or `herdr-app-migrate` itself names `XDG_STATE_HOME`, `RecordStore` or `agent_record`, so the inherited value reaches no reader. `git grep` for `ListedSpace`, `listed_space` and `migrate move` outside `docs/changes` finds only the unrelated `panes.rb` helper the plan names.

Bugs: none. Security: none. Compliance: every Proof item still holds, as in round 1. Design: none.

No open findings.
