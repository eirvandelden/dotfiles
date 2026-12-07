# Delivery account: terminal-font-rendering

## Behaviour delivered

herdr-app terminals render MonoLisa Regular (400) at 15, like Terminal.app's "Selenized Light" profile, instead of Light (300) at 14. `herdr-app/.config/herdr-app/settings.json` changes `font_size` 14 → 15 and `font_weight` 300 → 400. No other key changes.

Row pitch and column pitch already match Terminal.app at the new weight and size, so `terminal_line_height` and `terminal_cell_width` stay unset.

## Evidence

- Measured in a sandbox herdr-app window (`HERDR_APP_HOME=/private/tmp/claude-502/tfr`, layout `right`) against Terminal.app, same 1x display, ten rows of 80-digit sample text.
- Row pitch: 21.0 px in both apps (check `row-pitch`, pass).
- 80-column width: 797 px in both apps (check `column-width`, pass).
- Screenshots for the eye check: `.git/herdr-app/terminal-font-rendering/herdr-app.png` and `.git/herdr-app/terminal-font-rendering/terminal-app.png` in the main checkout's git directory.

## Check results

- `bin/test`: pass (97 runs, 0 failures).
- `lefthook run pre-commit` on the touched files: pass.
- `jq empty` on `settings.json`: pass.
- `lefthook run pre-commit --all-files` fails locally on files this branch does not touch: SC2337 from a newer local shellcheck, and stylelint has no config for `vscode/styles.css`. CI lint on `main` is green. Not addressed here.

## Review outcome

One Claude round (Codex review: no). One Nit: the welcome dialog covered the herdr-app screenshot. Fixed by retaking it with the welcome marked seen in the sandbox. No open findings.

## Limitations

- Sharpness (antialiasing, font smoothing) has no herdr-app setting and still differs from Terminal.app, by decision.
- `font_size` 15 also enlarges the Files preview and the Changes diff, by herdr-app design and by decision.
- The `terminals` and `win98` layouts inherit the weight setting.
- Etienne compares the two screenshots by eye before `/finish`.
