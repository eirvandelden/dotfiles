# Review: statusline-review-state

## Round 1 — 2026-12-09T08:33:34Z — 6056ac24

- [ ] Nit: The fallback label `"👀 pending review"` repeats the `"pending"` value of `REVIEW_LABELS`. A later edit to one of the two copies leaves the unknown-state and missing-state label different from the pending label, and no test catches it, because each test pins its own literal. Take the default from the table (`REVIEW_LABELS.fetch(review_state, REVIEW_LABELS["pending"])`) or from one named constant. — `claude/.claude/statusline-command.rb:86` → fixed (Take the fallback review label from the pending entry)

Passes: Bugs: nothing found. A non-string or unknown `review_state` falls back to `👀 pending review`; checked by piping sample input for each state, an unknown state and an array. Security: nothing found. Compliance: every acceptance criterion has its test, every `## Proof` test exists, the `shipped`/`🎉` grep prints nothing, and no test was weakened, skipped or deleted (the three `shipped` tests were renamed with new expectations as the plan says). The regression tests landed in a commit before the fix. Design: matches `### Signatures`; `review_label`, `stage_label` and `delivered?` carry inline RBS signatures; no Law of Demeter chain; no glossary `Avoid:` word. Checks: `ruby claude/.claude/test/statusline_command_test.rb` 52 runs, 0 failures; `rubocop` on both files: no offenses. `bin/test`: 130 files, 1 failed — `test/herdr_app_look_test.rb`, the known local failure on main, unrelated to this diff.

## Round 2 — 2026-12-09T08:39:38Z — e81fea8b

No findings. The round 1 nit is fixed: `review_label` takes its default from `REVIEW_LABELS["pending"]` (e81fea8b).

Passes: REVIEW.md and REVIEW.local.md are absent at the repository root, so the four passes ran from plan.md. Bugs: nothing found. Piped sample input for `draft`, `pending`, `approved`, `changes_requested`, an unknown string, `null`, an array and an object; each prints its label or the `👀 pending review` fallback. Security: nothing found; the change reads one JSON field and does a hash lookup. Compliance: every acceptance criterion and every `## Proof` test exists; the `shipped`/`🎉` grep prints nothing; no test was weakened, skipped or deleted. Design: matches `### Signatures`; inline RBS signatures present; no Law of Demeter chain. Checks: `ruby claude/.claude/test/statusline_command_test.rb` 52 runs, 0 failures; `rubocop` on both files: no offenses. `bin/test`: 130 files, 1 failed — `test/herdr_app_look_test.rb`, the known local failure on main, unrelated to this diff.
