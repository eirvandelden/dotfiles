# Delivery account: restore-idle-agents

## Behaviour delivered

`herdr-app-agents restore` resumes every agent that had not closed itself when the core ended, however long it sat idle. Claude and Codex hooks (SessionStart, UserPromptSubmit, Stop) run `herdr-app-agents refresh`, which keeps a per-core live list (`<state>/herdr-app/agents/<core>/.live-list.json`): one streak per terminal plus the refresh periods. Restore picks the terminals live at the final refresh before the core started. A live Claude agent without an agent record is adopted from its Claude process file; any agent records itself from its own hook payload when its record is missing or names another session. A missing or stale live list falls back to the 10-minute rule with one warning; a live terminal without a record gets `skipped <core>/<terminal>: no agent record`.

## Evidence

- Live check in the running default core, no core stop or restart: the live list held 111 terminals, equal to the 111 live agent rows of `hc ls --json`. Restore would resume 110 of them, where the old 10-minute rule picks 15. The one left, `t2fh`, is a Claude session with no transcript yet.
- A real core stop and restore was not run: restarting a core from an agent shell is forbidden. The CLI tests prove the typing of resume lines after a restart.

## Check results

- `bin/test test/herdr_app_agents_test.rb test/herdr_app_agents_cli_test.rb`: 72 + 47 runs, 0 failures.
- `bin/test` (full suite, with `FPATH` unset): 123 files, 0 failed. One earlier run, while a reviewer pane ran in parallel, reported 1 failed file without naming it; two later runs passed.
- rubocop: 12 files, no offenses. markdownlint: clean.

## Review outcome

- Plan critique (fresh Claude), round 1: 5 findings, all fixed in the plan.
- Code review round 1: 2 Important, 4 Nit. Five fixed; the Codex `trusted_hash` finding dismissed by Etienne's decision (trust after merge, follow-up PR).
- Round 2: 3 Nit, all fixed. Round 3: no findings.

## Deviations from the plan

- The stale check uses refresh periods instead of `refreshed_at`, because a refresh in the new core run made a stale list look fresh. Glossary term added: Refresh period. Recorded in `plan.md`.
- `LiveList#exist?` added so a core with a live list but no records still warns.

## Limitations and follow-ups

- Codex hooks need Etienne's trust after merge: start `codex` once, accept the hook trust prompt, then a small follow-up PR commits the new `trusted_hash` lines in `codex/.codex/config.toml`. Until then Codex sessions do not refresh the live list.
- The local full suite needs `FPATH` unset: this herdr-app core exports a dead zsh 5.9.2 Cellar `FPATH`, which also breaks `test/rv_ci_fallback_test.rb` on main. Restarting the core from a plain terminal without `FPATH` fixes it.
- Deferred by Etienne: the `hc send` `<hc from=…>` wrapping seen in 3 of 79 bare shells.
