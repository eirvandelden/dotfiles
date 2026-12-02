# Delivery account: herdr-app-file-viewer

## Behaviour delivered

- `; f` in herdr-app splits a pane to the right running `yazi-column`: yazi at the focused pane's folder, showing only the folder list (ratio `[0, 1, 0]`), built per run from the shared yazi config.
- `; shift-f` opens plain yazi, with parent, current and preview columns, in a new tab named Files.
- New stow package `yazi` (`~/.config/yazi/yazi.toml`, `~/.local/bin/yazi-column`): hidden files shown, preview lines wrapped, Enter on `*.md` opens `glow -p -w 0` full pane, other text opens `$EDITOR`.
- glow headings render without `#` prefixes: the h1 to h6 prefixes in `glow/Library/Preferences/glow/solunized.json` are empty, so markdown reads as the old herdr file viewer showed it.
- The `right` layout has no Files/Changes panel column, and the `tabs-right` mod has no Files/Changes buttons and no per-space panel memory.
- `packages.conf` installs yazi (`BREW`) and stows the package (`STOW`); `agents.md` lists it; four glossary terms added (Files split, Files tab, Shared yazi config, Column config).

## Evidence

- Full suite: `bin/test`, 128 files, 0 failed, at `5bf2950e` (recorded as `full-suite` and `bin/test`).
- Lint: rubocop, shellcheck and the no-hardwrap markdownlint clean on every touched file, at `5bf2950e`.
- Live checks in throwaway hc terminals, at `953f5e8c` (the yazi files are unchanged since): one column in `yazi-column` with dot entries listed and the temp config holding `ratio = [0, 1, 0]`; Enter on markdown opens glow full screen and `q` returns; Enter on `packages.conf` opens `$EDITOR`; `q` exits with code 0 and removes the temp config; plain yazi shows three columns and wraps a 432-character line in the preview.
- glow with the branch's style renders `plan.md` headings with no leading `#`.

## Review

- Plan critique (Codex): five findings, four fixed, one dismissed with Etienne's report that quitting lazygit closes its `; g` pane.
- Round 1 (Claude reviewer): six findings. Fixed: evidence paths recorded as separate paths and the suite rerun; a stale "Files and Changes panels" sentence in the plan skill; the `[mgr]` header match with trailing space or a comment. Dismissed: the two herdr-app live checks (Etienne moved them to after merge); the "unused" `isolated_git` require, which `test_every_test_file_requires_the_helper` enforces.
- Round 2: no findings.

## Limitations

- The herdr-app side was not exercised live: `; f` opening at the focused pane's worktree, `q` closing that pane, the `; shift-f` tab, and the tab bar without buttons. Etienne checks them after merge, once he runs `stow -t "$HOME" yazi` and restows `herdr-app` from the main checkout.
- glow caps its width at about 120 columns, so a wider pane keeps a right margin.

## Follow-ups

- Blank the glow heading prefixes upstream in solunized before its next sync, or the generated style brings `#` back.
- The agreed "panel restore lag" follow-up is likely moot for `tabs-right`, which no longer restores panels.
