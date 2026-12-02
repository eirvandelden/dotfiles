# Delivery account: remove-herdr-app-migrate-move

## Behaviour delivered

`herdr-app-migrate` knows `build`, `stale` and `close` only. `herdr-app-migrate move --machine work` prints the usage line, which no longer names `move`, and exits 1 before any herdr-app call. `HerdrAppMigration::ListedSpace` (`listed_space.rb`), its tests, the move CLI tests, the move-only test helpers, the `listed_space` and `agent_record` requires, and the runbook section "Retire the work core" are gone.

## Evidence

- Check `move-is-unknown`: ran `herdr-app/.local/bin/herdr-app-migrate move --machine work` from the worktree; it printed the usage line without `move` and exited 1.
- New test `test_move_is_an_unknown_command` failed before the change (exit 0) and passes after.

## Check results

- Tests: `bin/test`, 140 files, 0 failed (evidence `full-suite`, at 7ec16a88).
- Lint: rubocop on the three touched Ruby files, no offenses (evidence `rubocop`).
- Lint: markdownlint with the repository's no-hardwrap config, as CI `lint.yml` runs it, on the runbook and `plan.md`: clean (evidence `markdownlint`). The implement stage first ran markdownlint with its default rules, which reported 3 MD038 errors on lines this change does not touch; that is not the repository's linter, so the coordinator recorded the evidence again with CI's command.
- Brakeman and Bundler Audit: not applicable, the repository has no Gemfile.

## Review outcome

- Plan critique, Codex gpt-6.1-sol medium: 3 findings, all fixed before acceptance.
- Review round 1 (Claude reviewer): one nit, the CLI test helper still passed `XDG_STATE_HOME`, which only the move read. Fixed in "Stop passing XDG_STATE_HOME to herdr-app-migrate in its CLI test".
- Review round 2 (Claude reviewer): no open findings.
- Codex review: not enabled (`Codex review: no`).

## Limitations

- `build`, `stale` and `close` were not run against a live herdr-app core; the CLI tests cover them with a stub.
- After merge and restow, `~/.local/share/herdr-app-migrate/listed_space.rb` may be a dangling link; Etienne trashes it.
