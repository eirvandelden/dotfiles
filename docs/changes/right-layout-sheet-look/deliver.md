# Delivery account: right-layout-sheet-look

## Behaviour delivered

- The `right` layout of herdr-app shows the active tab as one rounded sheet on `chrome`, as the shipped `main` layout 0.1.19 does: 1px dividers between panes, a 1px accent focus line, a 0.15 veil on unselected panes, no accent line on a lone pane, and terminal padding [6, 18].
- `right.json` mirrors `main.json` 0.1.19 in node ids, option shapes and key order, with nine listed mirror edits; `cloned_from` records main 0.1.19.
- New mod `pane-right` (clone of shipped `pane`): 32px headers that take a full-screen program's background with contrasting program ink, and no line under the header.
- Settings > Look gains Sheet margin (0/4/8/12, default 8; 0 hides the margins) and Pane gaps (off/4/8/12, default off, main's option without its panel entries).
- The line under the `tabs-right` tab bar and the root divider are gone, so tab bar, margins and sidebar read as one chrome surface.
- Left out by decision: the Files/Changes panel, `space_marks`, `sheet-side` and `sheet-pane`.

## Evidence

- `bin/test` over every test file but `test/finish_retire_test.rb`: 129 files, 0 failed (on `bfe9a5ee`).
- `test/finish_retire_test.rb` alone: 27 runs, 0 failures. It fails only under the full parallel load; this change does not touch it.
- Affected files (`herdr_app_look`, `herdr_app_pane_right`, `herdr_app_package`, `herdr_app_golden_ratio`): 4 files, 0 failed.
- RuboCop on the four changed test files: no offenses.
- `herdr-app check` (0.1.20) on `mods/pane-right` and `mods/tabs-right`: both passed.

## Review outcome

- Round 1 (Claude reviewer): no bugs; five nits. Four fixed (test signature, key-order guard, unique node ids, test rename), one dismissed (an extra tabs-line unit test beyond the Proof list).
- Round 2 (Claude reviewer): no open findings. Codex review was not enabled.

## Limitations

- The live window check is open: after merge, Etienne runs `stow -t "$HOME" herdr-app` from the main checkout, switches to `right`, confirms no `layout.error`, opens nvim in a split pane, and tries Sheet margin 0 and 12 and Pane gaps 8 in Settings > Look.
- The mirror, key-order and clone tests read shipped files under `~/.config/herdr-app` and skip on a machine without herdr-app.
