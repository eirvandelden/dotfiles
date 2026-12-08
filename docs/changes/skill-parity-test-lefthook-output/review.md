# Review: skill-parity-test-lefthook-output

The repository has no `REVIEW.md` or `REVIEW.local.md` at its root. This round runs the four passes of `agents/.agents/skills/new-repo-setup/references/REVIEW.md`: Bugs, Security, Compliance and Design.

## Round 1 — 2026-12-08T12:00Z — 088b4707

Scope: `git diff origin/main...HEAD` after `git fetch origin`. origin/main has no commit that this branch lacks. The working tree was clean before this report. The branch changes `test/skill_parity_hook_test.rb` and adds `plan.md`.

Checks: `bin/test test/skill_parity_hook_test.rb` with rv's Ruby 4.0.10 and local lefthook 2.2.4 ran 8 tests, and all 8 passed. The two `SkillParityHookTest` integration tests ran and did not skip. `rubocop -c rubocop/.rubocop.yml test/skill_parity_hook_test.rb` reports no offenses. The full `bin/test` ran 130 files, and 129 passed. `test/herdr_app_look_test.rb` fails in `test_the_cloned_tabs_mod_differs_from_sheet_tabs_only_in_the_hand_edits`, because it compares the repository mod with the installed `~/.config/herdr-app` mod on this machine. The branch does not touch herdr-app.

Regression first: the test file of `70c9c99c` (`Add failing fixture tests for lefthook 2.3 job rows`) against the old `JOB_RAN` fails the three 2.3 passed, bare and failed row tests. The 2.2 summary test and both skip tests pass. This matches step 2 of the plan's order of work.

Bugs: the 2.3 branch `[✓✗] +skill-parity(?= |$)` needs the passed or failed sign directly before the exact job name. A skipped row (`○`), a longer name such as `skill-parity-x` and the `✓ 1 passed · …` total line do not match. The 2.2 branch is unchanged. The captured output has no ANSI color codes: lefthook writes to a pipe, not a TTY, and the plan's 2.3 fixture comes from the failing CI assertion message. The UTF-8 regex adds no new encoding failure; the plan records the pre-existing C-locale risk.

Security: the change touches only a test constant and fixture tests. It runs no new command and reads no new input.

Compliance: the diff changes only the file that `## Files that change` names. Each acceptance criterion maps to a test. The two 2.3.2 CI criteria map to the two `SkillParityHookTest` integration tests. The 2.2.4 criterion maps to the same tests, which pass locally. The skip criterion maps to `test_a_lefthook_2_3_skipped_row_does_not_count` and `test_a_lefthook_2_2_skip_line_does_not_count`. All six unit tests that `## Proof` names exist in `SkillParityJobRanTest`. No existing test was skipped, deleted or weakened: `JOB_RAN` still requires the job name together with a sign or duration that only a job that ran prints. The CI proof on lefthook 2.3.2 is still open. `dotfiles-tests.yml` runs on `pull_request` and on pushes to `main` only, so the branch push starts no run. The draft pull request of `deliver` gives that evidence.

Design: `JOB_RAN` and its comment match the plan's `### Signatures`. The plan shows the comment on two lines, and the diff wraps it on three; the text is the same. The fixture tests live in a second class without the lefthook `setup` skip, as `## Design decisions` says. The change adds no public method. The added lines use no word that the glossary lists under `Avoid:`.

No findings. No finding is open.
