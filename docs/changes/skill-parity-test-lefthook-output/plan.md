# Plan: skill-parity hook test reads both lefthook summary formats

Author: Claude. Status: accepted (2026-12-08). Type: bugfix. Delivery: autonomous. Codex review: no.

## Problem

The `test` CI job is red on main since #318 (failing run: https://github.com/eirvandelden/dotfiles/actions/runs/48032290860/job/147360100982). CI installs the latest lefthook release, now 2.3.2. Lefthook 2.3 prints a job that ran as `✓ skill-parity         · 204ms` (a failed one as `✗ skill-parity · <duration> · <text>`). `test/skill_parity_hook_test.rb` only recognises the lefthook 2.2 line `skill-parity (N seconds)` through `JOB_RAN` (line 13). Both of its tests fail in CI. Local lefthook 2.2.4 still prints the old line, so `bin/test` passes locally and hides the failure. PR #319 waits on a green main.

## Proposed outcome

The `test` CI job is green with the latest lefthook. The two skill-parity hook tests still prove that the skill-parity job ran, not only that lefthook exited. Local runs on lefthook 2.2.4 stay green.

## Affected users and systems

- `test/skill_parity_hook_test.rb` and the `test` job of `.github/workflows/dotfiles-tests.yml`.
- PR #319 (right-layout-sheet-look), which is rebased on main once this fix merges.

## Constraints

- Playbook rule 25: fix red CI on its own branch before #319 merges.
- Bug fix: the regression test comes first and fails before the fix. The integration tests are never weakened or skipped.
- Rule 13: the workflow file stays untouched (the fix lives in the test).
- Rule 11: no dependency changes.
- Lefthook 2.3 output, read from its source (`internal/command/run.go`, `internal/logger/logger.go`): a job row is `<sign> <name padded> · <duration>[ · <text>]`, with `✓` for passed, `✗` for failed and `○` for skipped. Duration is `<1ms`, `Nms` or `N.NNs`. Skipped rows show a reason, for example `○ yamllint · by passed job`.
- Approved permissions: none needed. No gems, system tools, migrations or deploy files.

## In scope

- Widen `JOB_RAN` so it matches the lefthook 2.2 summary line and the lefthook 2.3 passed or failed job row.
- Unit tests that feed captured output lines of both formats to `JOB_RAN`.

## Out of scope

- Pinning lefthook in `.github/workflows/dotfiles-tests.yml`.
- Upgrading local lefthook from 2.2.4.
- Other lefthook-driven tests (`lefthook_no_fixme_test.rb`, `lefthook_branch_files_test.rb`); they pass in CI today.
- Rebasing #319 (the coordinator does that after this merges).

## Acceptance criteria

- With lefthook 2.3.2 in CI, a push that touches only `claude/.claude/skills/sync` is reported as having run the skill-parity job.
- With lefthook 2.3.2 in CI, a push that touches only `agents/.agents/skills/sync/SKILL.md` is reported as having run the skill-parity job.
- With lefthook 2.2.4 locally, both pushes above are still reported as having run the job.
- A skipped skill-parity job is never reported as run: `○ skill-parity · no files for inspection` (2.3) and `│  skill-parity (skip) no files for inspection` (2.2) do not match.

## Decisions

- Fix the red `test` CI job on its own branch, before PR #319 merges; #319 is then rebased on main — Etienne chose it on 2026-12-08 (playbook rule 25).
- Fix the failing test, not the CI workflow ("just fix the failing test") — keeps CI on the latest lefthook and needs no rule 13 approval.
- Deliver autonomously, without Codex — Etienne picked it; the plan critique runs with a fresh Claude (`claude -p --model opus --permission-mode plan`), and review is Claude only.
- A skill-parity job that ran and failed still counts as a run — Etienne chose it; same meaning as the 2.2 matcher, and the parity test itself guards parity.

## Open questions

None.

## Design

### Domain terms

Native lefthook (glossary): the Go executable the test runs. No new terms.

### Diagrams

Not affected: one constant in one test file changes.

### Signatures

`SkillParityHookTest::JOB_RAN` stays a public `Regexp` constant:

```ruby
# Lefthook prints one of these only for a job that ran, never for a skipped or missing one:
# 2.2 summary "skill-parity (0.05 seconds)"; 2.3 job row "✓ skill-parity · 204ms", "✗ skill-parity · 1.20s" or "✓ skill-parity".
JOB_RAN = /skill-parity \(\d+(\.\d+)? seconds\)|[✓✗] +skill-parity(?= |$)/
```

Not checked: test files carry no RBS signatures.

### Complexity

Not affected: one regex match per test.

### Invariants

- `JOB_RAN` never matches a skipped or missing job, in either lefthook format. Enforced by the regex shape (the 2.3 branch requires the `✓` or `✗` sign before the exact job name; the 2.2 branch requires a duration in parentheses). Proven by the skip fixture tests.

### Alternatives

- Match both summary formats (chosen): CI keeps the latest lefthook; the test keeps its "job ran" meaning.
- Match the job's own Minitest output (`N runs, N assertions`): rejected, it ties the test to the job's command being a Minitest file.
- Pin lefthook in the CI workflow: rejected by Etienne; needs rule 13 approval and drifts behind lefthook.

## Design decisions

- The 2.3 branch anchors on the `✓`/`✗` sign and ends on the job name, not on `·` or a duration. Reason: lefthook's `AddResult` (`internal/logger/execution_logger.go`) prints ` · <duration>` only when the duration is above zero, so a passed row can be a bare `✓ skill-parity`; skipped rows carry no duration either, so the sign is what tells them apart. The `(?= |$)` lookahead also refuses a longer name such as `skill-parity-x` and the `✓ 1 passed · …` total line.
- The fixture tests live in a second class in `test/skill_parity_hook_test.rb` with no lefthook `setup` skip, so they run on every machine. Reason: the regression must fail locally, where lefthook 2.2.4 never prints the new format.
- No architect agents ran: the change is one constant, and the three alternatives above came from the interview.

## Integration points

- `bin/test` runs the file locally and in CI.
- Lefthook output format (2.2.4 locally, latest in CI).

## Files that change

- `test/skill_parity_hook_test.rb` — widen `JOB_RAN` and its comment; add the fixture test class.

## Order of work

1. Add the fixture test class with the lefthook 2.3 passed-row test. Run `bin/test test/skill_parity_hook_test.rb`. Watch it fail on the current `JOB_RAN`.
2. Add the remaining fixture tests (2.3 failed row, 2.3 bare passed row, 2.2 summary line, both skip lines). Confirm that only the 2.3 passed-row, bare-row and failed-row tests fail; the 2.2 summary test and both skip tests pass.
3. Widen `JOB_RAN` and its comment. Run the file; all green.
4. Run `rubocop -c rubocop/.rubocop.yml test/skill_parity_hook_test.rb` and the full `bin/test`.
5. Push; confirm the `test` CI job is green on lefthook 2.3.2.

## Risks

- Encoding (pre-existing, not added by this change): under a C locale, `Open3.capture3` returns US-ASCII strings, and matching lefthook's non-ASCII output raises `ArgumentError: invalid byte sequence in US-ASCII` with the old ASCII-only regex too. GitHub's Ubuntu runners and the local shell use UTF-8 locales. Not fixed here.
- A later lefthook release may change the row format again. The fixture tests then name the format that broke.

## Proof

- Lefthook 2.3.2 reports the pushed Claude skill link as running the job → check: the `test` job of `Dotfiles tests` on this branch's PR is green (`gh pr checks`), which runs `SkillParityHookTest#test_a_pushed_claude_skill_link_runs_the_parity_job` on lefthook 2.3.2.
- Lefthook 2.3.2 reports the pushed agents skill file as running the job → check: same CI run, `SkillParityHookTest#test_a_pushed_agents_skill_file_runs_the_parity_job`.
- Lefthook 2.2.4 still reports both as running the job → `test/skill_parity_hook_test.rb` `SkillParityHookTest` (both tests, locally via `bin/test`).
- Regression: a lefthook 2.3 passed row counts as a run → `test/skill_parity_hook_test.rb` `SkillParityJobRanTest#test_a_lefthook_2_3_passed_row_counts_as_a_run` (fails before the fix).
- Invariant: a skipped job never counts as a run, enforced by `JOB_RAN`'s sign or duration anchor → `test/skill_parity_hook_test.rb` `SkillParityJobRanTest#test_a_lefthook_2_3_skipped_row_does_not_count`, `#test_a_lefthook_2_2_skip_line_does_not_count`.

Per changed file, the unit tests expected:

- `test/skill_parity_hook_test.rb`: `JOB_RAN matches a lefthook 2.3 passed row`, `matches a lefthook 2.3 passed row without a duration`, `matches a lefthook 2.3 failed row`, `matches a lefthook 2.2 summary line`, `refuses a lefthook 2.3 skipped row`, `refuses a lefthook 2.2 skip line`.

Test setup: fixture strings copied from the failing CI log (`✓ skill-parity         · 204ms        `) and from local lefthook 2.2.4 output (`✔️ skill-parity (4.51 seconds)`, `│  skill-parity (skip) no files for inspection`); the 2.3 skipped and failed rows follow lefthook's source format.

---
Domain skills applied: ruby-style, rails-testing (Minitest conventions), glossary.


## Critique

### Round 1 (Claude, fresh session)

- The sign-anchor rationale is wrong: lefthook prints ` · <duration>` only when the duration is above zero, so `[✓✗] +skill-parity +·` misses a bare `✓ skill-parity` row → fixed (the 2.3 branch now ends on the job name with a lookahead; rationale corrected; bare-row fixture test added)
- Order of work step 2 expects the 2.3 skipped-row test to fail, but it passes before the fix → fixed (step 2 names the passed, bare and failed 2.3 tests as the failing ones)
- The encoding risk names the wrong error and is pre-existing, not added by the non-ASCII regex → fixed (risk reworded as pre-existing `ArgumentError`, left out of scope)

Reproduction: committed
