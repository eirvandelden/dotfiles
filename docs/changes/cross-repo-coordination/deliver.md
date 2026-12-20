# Delivery account: cross-repo-coordination

Plan: `docs/changes/cross-repo-coordination/plan.md` (accepted 2026-12-19, autonomous, Codex: no). Coordinator: herdr-app terminal t29t.

## Behaviour delivered

- `fleet-status` prints one line per personal repository under `~/Developer`: `main` CI, open PRs, worktrees, change folders and live agent terminals. A failed `gh` call shows `?` and one warning. `--campaign <slug>` adds each repository's ledger status and a waiting-on-Etienne mark.
- The `campaign` skill runs one change across many personal repositories from one coordinator: discovery that Etienne confirms, adoption of running sessions, at most 10 repositories in progress, one question per question key, and either one reference plan or one plan per repository (own-plans mode, accepted in batches).
- `Campaign::Ledger` and `campaign-ledger` keep each repository's status, questions, offers and accepts consistent under `flock` with a temp-file rename. `accept` commits, pushes and moves each entry on its own, and a retry after a failed push picks up a plan it already committed.
- `ReferencePlan` lets `commit-plan` and `deliver` accept a repository plan that repeats an accepted, critique-closed reference plan with `Deviations: none`, without a second "accepted".
- The merge gate: on a campaign branch a merge passes only as the exact command `cd <worktree> && <path>/ship --approved-head <sha40>` with a head Etienne ticked in `AskUserQuestion`, and a deliver worker only as `ship --no-merge`, alone. `ship --approved-head` checks the PR head and merges with `--match-head-commit`. Any other command that names `ship` or a merge there is refused, and so is a merge that names an open campaign repository by `-R`, `--repo`, a GitHub URL, `GH_REPO` or an API merge path.
- `hand-off-plan.sh` gains `plan --reference`, a `deliver` stage, the campaign worker protocol (`Question:` and `Answer:`), and code-root launches through `HERDR_APP_CODE_ROOT`.
- The playbook (rule 17, §7a), `core-values.yml`, the plan, finish and deliver skills, `SKILLS-INDEX.md` and `GLOSSARY.md` describe campaigns and their gates.

## Evidence

- Tests: `bin/test` with `FPATH` unset, 130 files, 0 failed (`bin-test`).
- Lint: rubocop on every changed Ruby file and script, 24 files, no offenses; shellcheck on `hand-off-plan.sh`, clean; markdownlint no-hardwrap on the changed Markdown, clean; yamllint, clean apart from one more line-length warning in `core-values.yml`, which already had four.
- `fleet-status-live`: a real run listed 52 personal repositories in 1m36s with no work repositories and no `?` cells; 7 showed a red `main`.
- `fix-ci-campaign-live`: campaign `fix-red-main` ran on this branch as code root. Etienne confirmed the red list, six plan workers ran, worker questions reached Etienne and his answers reached the workers, and a batch of four plans was accepted. The run found the `accept` bug below.
- `first-campaign-merge`: Etienne ticked keyboardio2mqtt PR #13 in the batch-merge question; it merged on head `a626d9903d96` (the ledger head) as merge commit `65b7e75`, with green CI on `main`. The coordinator's first try piped `ship` through `grep`, and the gate refused it.

## Review outcome

Twelve rounds by the Claude `reviewer` agent; no Codex round, as the plan records `Codex: no`. Rounds 1 to 11 raised findings, all closed as fixed; round 12 found nothing. Most findings were ways past the merge gate. After round 5 Etienne chose to replace its shell parser with one exact command form, because each parser fix opened a new leak.

## Departures from the plan

- The merge gate works on the raw command text with one exact form instead of parsing shell (Etienne, 2026-12-20, recorded in Decisions).
- Delivery follows the first ticked campaign merge instead of the end of the whole campaign (Etienne, 2026-12-20, recorded in Decisions).
- `campaign-ledger accept` ran `commit-plan` in `<worktree>/docs`; the live run found it, and a test-first fix landed during the run.
- `ship --no-merge` became a second exact form, because deliver workers need it on a campaign branch.
- The branch was rebased on `origin/main`, keeping both sides of the `GLOSSARY.md` and `PLAYBOOK.md` conflicts.

## Limitations

- The merge gate stops mistakes, not a hostile agent. Still open: indirection the command text does not show, split spellings, `gh pr merge` without a repository name in a clone off the campaign branch, `env -C` or `git -C` directory changes, and GraphQL merges.
- A code-root launch shows "Allow external CLAUDE.md file imports?" for every new folder. `hand-off-plan` once reported a waiting worker as failed, and the campaign coordinator answered the prompt in the worker tabs.
- A campaign holds one open offer, so a second batch waits for the first.
- Reference-plan mode has fixture proof only. The `/hooks` launch check was not confirmed.
- At delivery, one of six campaign repositories is merged: clocky, fizzy and happiness are delivering; rspec-testing-101 and sticker-app await acceptance.
- `test/rv_ci_fallback_test.rb` fails in a shell with a stale `FPATH`; this is unrelated to the branch.
