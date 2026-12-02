# Delivery account: herdr-issues-mod

## Behaviour delivered

- herdr-app gets an Issues panel beside Files and Changes, from the third-party `issues` mod (jankeesvw/herdr-issues, MIT). It shows the GitHub issues of the focused terminal's repository.
- `packages.conf` lists the mod in `HERDR_APP_MODS`, so install task 55 clones it, links `mods/issues` into `~/.config/herdr-app/mods/` and runs `herdr-app check` on it. Nothing from upstream is vendored.
- `layouts/right.json` holds an `issues` block in the `panel-body` stack, after `changes`.
- The cloned tabs mod (`mods/tabs-right`) shows an Issues panel button after Changes, only when the layout holds an `issues` block. The per-space panel restore accepts `issues` as a stored choice.
- `; i` selects the Issues view in the side panel. With the panel hidden, `; f` shows it.
- `herdr-app-look.md` and the look test name the three hand edits of the cloned tabs mod. `GLOSSARY.md` gains Cloned tabs mod, Panel button and Third-party mod.

## Evidence

- `task-55-real-remote`: task 55 ran against GitHub with a scratch `HOME` and `HERDR_APP_MODS_DIR`. `herdr-app check` accepted the linked issues mod.
- `sandbox-panel-buttons`: in a herdr-app 0.1.18 sandbox with the right layout, the tab bar shows Files, Changes and Issues. The Issues icon is blank until the issues mod first runs, then it shows.
- `sandbox-issues-toggle`: the button's own layout commands open the Issues view with the button selected, and close the panel.
- `sandbox-no-issues-block`: a copy of `right.json` without the `issues` block shows only Files and Changes. This holds also with `workspace.panels` set to include `issues`.
- `sandbox-space-restore`: after a restart the space comes back with the Issues panel open.

## Check results

- `full-suite` (`bin/test`): 140 files, 0 failed.
- `herdr-app-tests`: 36 runs, 0 failures, 0 skips.
- `rubocop`: no offences on the touched test files.
- `lefthook` pre-commit on the changed files: all pass.

## Review outcome

- Round 1 (Claude reviewer): one nit, a hidden fixture coupling in the installer test. It is fixed by "Name each mod's upstream work folder after the mod in the installer test".
- Round 2: no findings. Codex review was not enabled.

## Limitations

- The per-space panel restore lags one space switch for every panel, Files and Changes included. The shipped tabs mod shows the same bug. It is pre-existing and goes to a separate branch.
- A mouse click on the Issues button is not scriptable. The checks ran the button's own layout commands.
- On a fresh machine, the `issues` block is in the layout before task 55 links the mod.

## Follow-ups

- A separate branch fixes the per-space restore lag in `syncPanel`.
- A separate branch fixes stylelint, which fails over all files on `vscode/styles.css` (no configuration).
- After merge, Etienne runs task 55 and `stow -t "$HOME" herdr-app` from main, then restarts herdr-app from a plain terminal. `gh` must be logged in.
