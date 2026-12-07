# Plan: Terminal text renders like Terminal.app

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-07). Type: chore. Delivery: autonomous. Codex review: no.

## Problem

MonoLisa text in herdr-app terminals looks worse than the same font in Terminal.app. Herdr-app draws it lighter (Light 300 instead of Regular 400), smaller (14 instead of 15), with different row and column spacing, and less sharp.

## Proposed outcome

Terminal text in herdr-app has Terminal.app's weight, size, row spacing and column spacing. Sharpness, which no herdr-app setting reaches, is recorded as a known gap.

## Affected users and systems

- Etienne, in every herdr-app terminal pane. Layouts inherit settings per key: `main` and `right` take every new key; `terminals` keeps its own `font_size: 15` but takes the weight and spacing keys; Herdr's shipped `win98` keeps its own font and size but takes the weight and spacing keys.
- The Files preview and the Changes diff, which use the terminal `font_size` by herdr-app design: they follow to 15.
- `herdr-app/.config/herdr-app/settings.json`, the stow source of `~/.config/herdr-app/settings.json`.

## Constraints

- MonoLisa stays the terminal font.
- Only terminal text rendering changes: no UI font, layout or theme change.
- Edit the stow source in the worktree only. Never edit the link under `~/.config` or the main checkout's copy. Never run `stow`.
- Configuration has no tests. Proof lines name a check.
- Approved permissions: none needed. No gems, packages, system tools, migrations or deploy files. A macOS Screen Recording prompt for the Terminal.app capture is not pre-approved: it becomes a `Decision needed:` line.
- herdr-app sandbox rules: short `HERDR_APP_HOME` under `/private/tmp/claude-502/<short>`; start the window under `env -i HOME USER LANG SHELL PATH HERDR_APP_HOME`; close it by its pid, never `app.quit` (that closes Etienne's main window too).

## Current state

- Terminal.app profile "Selenized Light": `MonoLisa-Regular` (400), 15 pt, antialias on, default character and line spacing, bold through the font's Bold face.
- herdr-app `settings.json`: `font: MonoLisa`, `font_size: 14`, `font_weight: 300`, `font_ligatures: true`, `minimum_contrast: 1`, `zoom: 1`; `terminal_line_height` and `terminal_cell_width` unset (both 1). Active layout `right` sets no font keys.
- herdr-app documents `font_weight` (100..900, nearest face), `font_weight_bold` (default 700), `terminal_line_height` and `terminal_cell_width` (0.8..2). It has no setting for antialiasing or font smoothing.
- `test/herdr_app_package_test.rb` asserts `font` stays `MonoLisa`.

## In scope

- Set `font_weight` to 400 and `font_size` to 15 in `settings.json`.
- Measure row pitch and column pitch in both apps from screenshots, at the new weight and size, and set `terminal_line_height` and `terminal_cell_width` from the ratios. A ratio that rounds to 1.00 leaves its key unset.
- Update the outdated memory note `herdr-app-font-has-no-weight-setting` (it says no weight setting exists) and record the sharpness gap there.

## Out of scope

- Sharpness: antialiasing, font smoothing and `minimum_contrast`. No upstream issue is drafted.
- Theme and colours (Terminal.app's Selenized Light vs herdr-app's solunized themes).
- `font_ligatures` (stays `true`), `font_weight_bold` (stays default 700), the UI font, zoom, layouts, Ghostty, Zed and every other app.
- Layout files: no layout gets keys of its own, including `terminals` and Herdr's shipped `win98`, which inherit the weight and spacing keys.

## Acceptance criteria

- A new herdr-app terminal shows MonoLisa Regular at 15, not Light at 14: `settings.json` holds `font_weight: 400` and `font_size: 15`, and the sandbox window loads it without a `settings.error`.
- Ten lines of the sample text fill the same height in herdr-app as in Terminal.app, within 1 physical pixel per row.
- An 80-character line of the sample text is as wide in herdr-app as in Terminal.app, within 2 physical pixels.
- `font` stays `MonoLisa`; theme, ligatures and bold weight are unchanged.
- Etienne compares both screenshots by eye before he approves the merge.

## Flagged concerns

- Autonomous stage panes never wait for Etienne, but the eye check is his. Side chosen: the eye check happens before merge, as part of Etienne's `/finish` approval; the delivery leaves both screenshots for it.
- The live app reads the main checkout's `settings.json` through the stow link, so the worktree's values do not show in Etienne's window before merge. Side chosen: measure in a sandbox herdr-app window whose `HERDR_APP_HOME` holds a copy of the worktree's whole `herdr-app/.config/herdr-app/` package.
- `font_size` also sizes the Files preview and the Changes diff, beyond terminal text. Side chosen: they follow to 15 (Decision below).

## Decisions

- Make the terminal text look more like Terminal.app renders it — it looks nicer there.
- MonoLisa stays the terminal font — not negotiable.
- Only terminal text rendering changes — Etienne limited it to rendering.
- All four differences matter: weight, size, spacing and sharpness — Etienne picked each; a size change counts as rendering.
- Spacing values come from measurement: screenshot both apps, compute row and column pitch ratios, then one check by eye — measured values match exactly; guessing takes rounds.
- Sharpness: note it only, no upstream request — not worth an upstream issue now.
- Deliver autonomously — Etienne's choice.
- Review with Claude only, no Codex round — the diff is a few lines of JSON.
- The eye check happens before merge, at `/finish` — keeps the delivery autonomous and the judgement with Etienne.
- The values live in `settings.json`, not on a layout — design agreed; one file, no layout change.
- The listed risks are accepted — Etienne named no other.
- Let the Files preview and the Changes diff follow `font_size` to 15 — herdr-app ties them to the terminal size on purpose (release note #648).

## Open questions

None.

## Design

### Domain terms

- **Row pitch** — the vertical distance between the baselines of two consecutive terminal rows, in physical pixels.
- **Column pitch** — the horizontal distance between two consecutive terminal cells, in physical pixels.
- **Sample text** — ten lines of `0123456789` repeated to 80 columns, printed with `printf` in both apps.

No glossary terms change; these terms stay in this plan.

### Diagrams

Not affected: one JSON file changes; no objects.

### Signatures

Not affected: no Ruby code changes.

### Complexity

Not affected: settings values only; no new code path.

### Invariants

- `settings.json` stays valid JSON that herdr-app loads: checked by the absent `settings.error` in the sandbox home.
- `font` stays `MonoLisa`: enforced by `test/herdr_app_package_test.rb` `test_settings_keep_monolisa`.
- `terminal_line_height` and `terminal_cell_width` stay inside herdr-app's clamp, 0.8..2.

### Alternatives

1. Global keys in `settings.json` (chosen): every layout without its own font keys follows; one file.
2. Keys on the `right` layout's root node: rejected — a layout change, and other layouts would differ.
3. Tune spacing by eye in steps: rejected by Decision — measurement is exact.

## Design decisions

- Measure at weight 400 and size 15, because row and column pitch depend on both.
- Keep each ratio to three decimals: two decimals can drift by more than 2 physical pixels over an 80-column line.
- Measure, set, re-measure; adjust once more from the second measurement if a criterion still fails. A third failure is a `Decision needed:` line.
- Leave a key unset only when the default (1) already meets its criterion, so the file holds only real overrides.
- Measure both apps on the same display, at the same backing scale (check `NSScreen backingScaleFactor` or the PNG size against the window size) and at herdr-app `zoom: 1`. Measure from repeated glyph origins and baselines across all ten rows and 80 columns, not from one cell.

## Integration points

- herdr-app reads `settings.json` live; `herdr-app shot` captures a window as PNG at physical pixel size; `HERDR_APP_HOME` selects the window.
- Terminal.app capture: `screencapture -o -l <window id>` of a Terminal.app window in the "Selenized Light" profile. Its window id comes from AppleScript (`tell application "Terminal" to id of window 1`).

## Files that change

- `herdr-app/.config/herdr-app/settings.json` — `font_size` 14 → 15, `font_weight` 300 → 400, and `terminal_line_height` / `terminal_cell_width` when measured ratios differ from 1.00.
- Memory note `~/.claude/projects/-Users-etienne-vandelden-Developer-dotfiles/memory/herdr-app-font-has-no-weight-setting.md` (outside the repository) — the weight setting exists; sharpness has no setting.

## Order of work

1. Set `font_weight: 400` and `font_size: 15` in the worktree's `settings.json`.
2. Start a sandbox herdr-app window: `HERDR_APP_HOME=/private/tmp/claude-502/tfr`, holding a copy of the worktree's whole `herdr-app/.config/herdr-app/` package (settings, keys, `right` layout, its mods and themes), under `env -i`. Pass `HERDR_APP_HOME` on every sandbox `herdr-app` command, `shot` included, so no command targets Etienne's main window. Run `layout.switch {"name": "right"}` there. Confirm `herdr-app status` answers and no `*.error` file (`settings.error`, `layout.error`, `keys.error`) appears.
3. Print the sample text in a sandbox terminal; capture it with `herdr-app shot`.
4. Open a Terminal.app window in the "Selenized Light" profile on the same display, print the same sample text, capture it with `screencapture -o -l <id>`. A Screen Recording refusal is a `Decision needed:` line.
5. Measure row pitch and column pitch in both PNGs; compute the ratios Terminal.app / herdr-app to three decimals.
6. Set `terminal_line_height` and `terminal_cell_width` from the ratios (unset only where the default meets the criterion); copy the file to the sandbox again, capture again, and confirm the criteria; adjust once more if needed.
7. Close the sandbox window by its pid and the Terminal.app sample window. Keep the final screenshots in `<git-common-dir>/herdr-app/terminal-font-rendering/` and name them in the delivery account.
8. Update the memory note.
9. Run `bin/test` and the lefthook linters; record the evidence.

## Risks

- Terminal.app's smoother glyphs may still look heavier at 400; sharpness stays a known gap, by Decision.
- A larger size shows fewer rows and columns per pane, and larger Files and Changes text.
- `win98` and `terminals` inherit the weight and spacing keys; `win98`'s pixel font may look looser if a multiplier differs much from 1.
- macOS may refuse the Terminal.app capture without Screen Recording permission; the delivery then stops with a `Decision needed:` line.
- The sandbox window shares the default core; closing it with `app.quit` would close Etienne's main window. Close by pid only.

## Proof

- Regular at 15, loaded without error → check: `jq '.font_weight, .font_size' herdr-app/.config/herdr-app/settings.json` prints `400` and `15`; no `*.error` file in the sandbox `HERDR_APP_HOME` after `layout.switch` to `right`.
- Ten rows match in height → check: row pitch measured in the final `herdr-app shot` and Terminal.app PNGs, differing by at most 1 physical pixel per row; recorded with `delivery-evidence record --kind check`.
- 80 columns match in width → check: 80-column width measured in the same PNGs, differing by at most 2 physical pixels; recorded with `delivery-evidence record --kind check`.
- MonoLisa, theme, ligatures and bold unchanged → `test/herdr_app_package_test.rb` `test_settings_keep_monolisa`, plus `git diff main -- herdr-app/` showing only the font size, weight and spacing keys.
- Etienne's eye check → check: Etienne compares the two final screenshots before `/finish`.

Per changed file, the unit tests expected:
- `herdr-app/.config/herdr-app/settings.json`: none; configuration has no tests.

Test setup: none.

---
Domain skills applied: dotfiles-maintenance (stow rules), glossary (no new terms).

## Critique

### Round 1 (codex gpt-6.1-sol)

- Two-decimal rounding can break the 80-column width criterion, and dropping a key at 1.00 has the same risk → fixed (ratios keep three decimals; a key stays unset only when the default meets its criterion; one more adjust round, then escalate)
- The sandbox cannot reproduce the right layout from settings and layout alone, and sandbox commands may hit the main window → fixed (the sandbox copies the whole package, runs layout.switch to right, checks status and every error file, and passes HERDR_APP_HOME on every command)
- Physical-pixel ratios need matching display scales → fixed (both windows on one display, backing scale and zoom confirmed, pitch measured across all rows and columns)
- Inheritance is per key, and font_size also sizes the Files preview and the Changes diff, which conflicts with the terminal-only Decision → fixed (Affected and Out of scope state per-key inheritance; Etienne decided the previews follow to 15; a Risk names win98 and terminals)
