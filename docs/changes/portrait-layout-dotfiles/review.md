# Review: portrait-layout-dotfiles

## Round 1 — 2026-12-20T19:38Z — cfc83b8a (claude)

No `REVIEW.md` or `REVIEW.local.md` in the repository: the default Bugs, Security, Compliance and Design passes ran.

Checks: `bin/test` 131 files, 1 failed: `test/rv_ci_fallback_test.rb` (3 failures). The cause is the `add-zsh-hook: function definition file not found` stderr from the reviewer pane's stale `FPATH`, not the branch: `env -u FPATH bin/test test/rv_ci_fallback_test.rb` is green (14 runs, 0 failures). `rubocop` on the 7 touched Ruby files: no offenses. `shellcheck -S warning` on the 3 scripts: clean (one info-level SC2086 at `hand-off-plan.sh:396` is on main already). `markdownlint` no-hardwrap on the touched Markdown: clean. `keys.json` and `settings.json` parse.

Bugs: none found. `Panes#direction` runs only on the two split paths (`open_beside`, `open_in`), once per open, before `split_first` loops over anchors. `change_space` never reaches a split, so its behaviour is unchanged. A failing `herdr-app status` still refuses through the focus check, as the plan states.

Security: none found. No new input reaches a shell; the new layout entry is unpinned, as the plan accepts until a release tag exists.

Compliance (acceptance criterion → proving test):

- Fresh install links the portrait layout → `test/herdr_app_mods_install_test.rb` `test_a_fresh_install_links_the_portrait_layout`, plus the three extra `herdr-app check` calls in `test_the_task_clones_and_links_a_missing_mod`.
- `; f`, `; g`, `; i` down in portrait, right in `right` → `test/herdr_app_keys_test.rb` `test_portrait_layout_splits_the_follow_keys_down` (`layout:right` overrides none of the three keys, so `right` uses the global right splits). The live key check is for the delivery evidence.
- Review terminal under the last stage terminal in portrait → `test/herdr_app_panes_test.rb` `test_open_in_portrait_opens_a_row_stage_down_beside_its_last_pane`.
- `open-pr-dash` down in portrait → `test/herdr_app_panes_test.rb` `test_open_in_portrait_opens_an_unlisted_pane_down`.
- Plan hand-off and `worktree-pane open` in portrait → `test/herdr_app_panes_test.rb` `test_open_in_portrait_opens_a_new_row_and_a_worktree_terminal_down` (with `refuse_space_new`).
- `right` or `main` keeps today's directions → `test/herdr_app_panes_test.rb` `test_open_in_another_layout_keeps_a_column_pane_right` plus the existing direction assertions.
- No layout named → today's direction → `test/herdr_app_window_test.rb` `test_layout_is_nil_when_status_names_none` plus the existing panes tests.

Every test that `## Proof` names exists, the CLI test `test_open_in_the_portrait_layout_splits_down` and the query-count test `test_open_a_column_pane_asks_the_layout_once` included. No test was weakened, skipped or deleted: `known_string_action?` now accepts installed mods, but only because the guards now also read `layout:right` (its `space-folders.*` keys), which they skipped before.

Design: `Window#layout` is signed in `### Signatures` and has an inline `#:` signature; `DOWNWARD_LAYOUTS` and `Panes#direction` match the design. No Law of Demeter chain, no query in a loop, no glossary `Avoid:` word in the added lines.

- [x] Nit: The rewrapped doc comment on `Panes#open` is now 147 characters, past the playbook's ~120 limit; rewrap it to the width of its neighbours — `herdr-app/.local/share/herdr-app-pane/panes.rb:308` → fixed in 7ad8cb69
- [x] Nit: The rewrapped header comment is now 146 characters while every other line of the file stays under 120; rewrap it — `herdr-app/.config/herdr-app/scripts/open-pr-dash.sh:5` → fixed in 7ad8cb69
- [x] Nit: `known_string_action?` calls `installed_mods`, which sources `packages.conf` in a fresh bash, once per string action that names a mod; now that the guard also reads `layout:*` sections it runs for each of them. Read the list once (memoize it) — `test/herdr_app_keys_test.rb:436` → fixed in 7ad8cb69

## Round 2 — 2026-12-20T19:50Z — 7ad8cb69 (claude)

No `REVIEW.md` or `REVIEW.local.md` in the repository: the default Bugs, Security, Compliance and Design passes ran, on the full branch diff and on 7ad8cb69 in detail.

Checks: `env -u FPATH bin/test` 131 files, 0 failed. `rubocop` on the 7 touched Ruby files: no offenses. `shellcheck -S warning` on the 3 scripts: clean. `keys.json` and `settings.json` parse. markdownlint did not run: the worktree has no `node_modules`, and `npx --no-install` refuses to fetch it. The Markdown files are unchanged since round 1, where it was clean.

Round 1 nits: all three hold. The `Panes#open` doc comment and the `open-pr-dash.sh` header now stay within 120 columns, with the same text. `installed_mods` memoizes `read_installed_mods` on the test instance; Minitest makes one instance per test, so the comment "once per test" is true.

Bugs: none found. Security: none found. Compliance: every acceptance criterion still maps to the tests that round 1 lists; 7ad8cb69 changes no test assertion. Design: no change since round 1; `read_installed_mods` has an inline `#:` signature.

No open findings.
