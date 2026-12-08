# Delivery account: skill-parity-test-lefthook-output

## Behaviour delivered

The skill-parity hook test recognises a job that ran in both lefthook output formats: the 2.2 summary line `skill-parity (N seconds)` and the 2.3 job row `✓ skill-parity · 204ms`, `✗ skill-parity · 1.20s` or a bare `✓ skill-parity`. Skipped rows in either format never count as a run. The `test` CI job, which installs the latest lefthook (2.3.2), can pass again.

## Evidence

- Regression first: the fixture tests of `70c9c99c` failed on the old `JOB_RAN` (the 2.3 passed, bare and failed rows); the 2.2 summary and both skip tests passed.
- Local hook run: lefthook 2.2.4 `pre-push --file claude/.claude/skills/sync --command skill-parity` printed `✔️ skill-parity (0.43 seconds)`, which `JOB_RAN` matches.
- Lefthook 2.3.2 output is proven only by the CI `test` job on the pull request.

## Check results

- `ruby test/skill_parity_hook_test.rb`: 8 runs, 0 failures.
- `rubocop -c rubocop/.rubocop.yml test/skill_parity_hook_test.rb`: no offenses.
- `bin/test` on 129 of 130 test files: 0 failed. `test/herdr_app_look_test.rb` was left out by Etienne's decision (below).

## Review outcome

One Claude review round (Codex review: no), no findings. Report: `review.md` at `73834bf0`.

## Limitations

- `test/herdr_app_look_test.rb` fails on this machine: its `tabs-right` clone no longer matches the installed `~/.config/herdr-app/mods/sheet-tabs` (which now imports `PathBuilder` and `Background` and has `init()`). It is unrelated to this change, arrived with #322, and skips in CI. Etienne chose to deliver with it noted and fix it later.
- `test/finish_retire_test.rb` failed once under parallel load in the implement stage; it passed alone and in later full runs.
