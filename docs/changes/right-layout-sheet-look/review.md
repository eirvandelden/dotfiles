# Review: right-layout-sheet-look

## Round 1 — 2026-12-07T16:08Z — 7aea095e

No `REVIEW.md` or `REVIEW.local.md` exists; the reviewer defaults applied (Bugs, Security, Compliance, Design).

Checks: `bin/test test/herdr_app_look_test.rb` (29 runs, 0 skips), `test/herdr_app_pane_right_test.rb` (3 runs) and `test/herdr_app_package_test.rb` (19 runs) are green. Full `bin/test`: 128 of 130 files green; `test/finish_retire_test.rb` and `test/worktree_sweep_test.rb` failed under the parallel run and pass alone. The branch touches neither file nor the code they test. RuboCop on the four changed test files and the no-hardwrap markdownlint on `GLOSSARY.md` and `plan.md` are clean.

Bugs: none found. `right.json` text-diffs against shipped `main.json` 0.1.19 only in the nine mirror edits. `pane-right` matches shipped `sheet-pane` in its fill and ink handling. No mod in `right.json` toggles the margin rows; only `sheet-tabs` and `sheet-side` do.

Security: none found.

Compliance: every acceptance criterion maps to the tests in `plan.md`'s Proof, and every named test exists. The replaced tests (`test_panes_are_cards_on_the_frame`, `test_the_work_body_holds_only_the_main_block`, the canvas theme check) are the replacements the plan names; nothing was skipped or weakened beyond them.

- [ ] Nit: the renamed test `test_the_cloned_tabs_mod_differs_from_tabs_only_in_the_hand_edits` has no `#: () -> void` signature, unlike every other test the diff adds — `test/herdr_app_look_test.rb:153` → fixed (Add the signature to the cloned tabs mod test)
- [ ] Nit: `test_the_cloned_tabs_mod_draws_no_line_under_the_bar` is not in `plan.md`'s `### Signatures` or Proof list; add it to the plan or fold its check into the clone test — `test/herdr_app_look_test.rb:166` → dismissed: the plan lists the tab-bar line removal as an agreed tabs-right hand edit; this extra unit test of that edit runs without herdr-app, and a test beyond the Proof list is allowed
- [ ] Nit: the mirror test compares two Ruby Hashes, which ignore key order, so the design decision "main's key order, so a text diff shows only the mirror edits" has no guard; a reordered `right.json` still passes — `test/herdr_app_look_test.rb:186` → fixed (Guard the shipped key order in the right layout; right.json's tabs node also had content before size, now in main's order)
- [ ] Nit: the second assertion of `test_every_option_patch_names_one_existing_node` repeats the first (`refute_nil` per id) and never checks the "one" in its name: a duplicate node id would pass, since `find_node` returns the first match — `test/herdr_app_look_test.rb:229` → fixed (Check that every right layout node id occurs once)
- [ ] Nit: the test name `test_the_root_paints_chrome_with_sheet_padding` puts "padding", a glossary `Avoid:` word for **Sheet margin**, next to "sheet"; the test checks `terminal_padding` — `test/herdr_app_look_test.rb:90` → fixed (Rename the root chrome test to avoid the padding word next to sheet)

One further nit is not listed (cap of five).

## Round 2 — 2026-12-08T09:42Z — bfe9a5ee

No `REVIEW.md` or `REVIEW.local.md` exists; the reviewer defaults applied (Bugs, Security, Compliance, Design).

Checks: full `bin/test` is green (130 files, 0 failed). `test/herdr_app_look_test.rb` (30 runs, 0 skips), `test/herdr_app_pane_right_test.rb` (3 runs) and `test/herdr_app_package_test.rb` (19 runs) are green, `herdr-app check` included. RuboCop on the four changed test files is clean.

Bugs: none found. The four round 1 fixes hold. `right.json` now keeps main's key order in the `tabs` node, and `test_the_layout_keeps_the_shipped_key_order` guards it everywhere outside the authored sidebar. The duplicate-id check counts every node id. `pane-right/main.js` differs from shipped `pane` only in the path rewrite and P1–P4.

Security: none found.

Compliance: the new key-order test and the stronger id test go beyond the Proof list without replacing any listed test. No test was skipped or weakened.

Design: none found.

No open findings.
