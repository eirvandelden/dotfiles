# Review: right-layout-trim

## Round 1 — 2026-12-08T12:21Z — bde2c1cc

Passes: Bugs, Security, Compliance, Design (no `REVIEW.md` in the repository: defaults). `bin/test test/herdr_app_look_test.rb` (30 runs) and `test/herdr_app_package_test.rb` (19 runs) green, no skips; rubocop clean on both test files. The clone differs from the shipped `sheet-tabs` 0.1.20 `main.js` only in the hand edits the plan lists.

Compliance:

- Active tab filled with the sheet color, with foot corners → `test_the_cloned_tabs_mod_draws_connected_tabs`.
- No `status` node; work column order → `test_the_work_column_order`.
- Sidebar holds only the two lists → `test_the_sidebar_holds_only_the_lists`.
- Window buttons and new-tab button still show → live check: no recorded evidence on the branch.
- `herdr-app check` accepts the clone → `test_herdr_app_accepts_the_cloned_tabs_mod` (ran, not skipped).
- Invariant → `test_the_cloned_tabs_mod_differs_from_sheet_tabs_only_in_the_hand_edits`.
- No existing test was weakened, skipped or deleted: the padding and bar-line tests fold into `test_the_cloned_tabs_mod_draws_connected_tabs`.

Findings:

- [x] Important: `foot-left.svg` and `foot-right.svg` are new files, but `~/.config/herdr-app/mods/tabs-right/` holds per-file stow links (no folder link). After the merge the two svgs stay unlinked, so the active tab draws without its foot corners and acceptance criterion 1 fails live. The plan says "no stow run" and names no restow step, and the live check cannot have shown the feet from this worktree. Name a `stow -R -t "$HOME" herdr-app` step (from the main checkout, after the merge) in the delivery, then record the live check — `herdr-app/.config/herdr-app/mods/tabs-right/main.js:106` → dismissed: the lefthook post-pull hook runs stow on main, so the new svgs link after the merge
- [x] Nit: `TABS_EDITS` applies each edit with `String#sub`, which does nothing when a pattern no longer matches. A changed shipped `sheet-tabs` then fails only as one large string inequality, where the old test named the drifted line ("the shipped tabs mod changed its padding: re-clone it"). Assert that each pattern matches the shipped source before the reduce — `test/herdr_app_look_test.rb:23` → fixed (Assert every sheet-tabs edit still matches and drop no-op test lines)
- [x] Nit: `with_the_work_extras` rejects a `status` child that the shipped `main` layout does not have (its work column is `tabs work-body work-bottom`), and merges a tabs size of 46 that the shipped layout already has. Both lines are no-ops; `%w[golden-ratio].map` is a one-item list — `test/herdr_app_look_test.rb:380` → fixed (Assert every sheet-tabs edit still matches and drop no-op test lines)

## Round 2 — 2026-12-08T16:05Z — 5ad35d9c

Passes: Bugs, Security, Compliance, Design (no `REVIEW.md` in the repository: defaults). Scope: the fix commit 5ad35d9c on top of round 1. `bin/test test/herdr_app_look_test.rb` (30 runs, 253 assertions) and `test/herdr_app_package_test.rb` (19 runs) green, no skips; rubocop clean on both test files. Full `bin/test`: 130 files, 129 green; `test/delivery_preflight_test.rb` failed once under the parallel load and passed twice alone (36 runs, 0 failures). The branch does not touch it.

Round 1 fixes verified:

- `cloned_main` now asserts each `TABS_EDITS` pattern matches the shipped `sheet-tabs` source before it substitutes, with a message that names the pattern. Minitest's `assert_match` escapes the two String patterns, so they match literally.
- `with_the_work_extras` no longer rejects a `status` child or merges a tabs size: the shipped `main.json` work column is `tabs work-body work-bottom` and its tabs size is already `{"px" => 46}`. The equality test still passes, so both lines were no-ops.

Compliance: unchanged from round 1. The live check of the window buttons and new-tab button has no recorded evidence on the branch; step-by-step delivery leaves it to Etienne.

Findings:

None.
