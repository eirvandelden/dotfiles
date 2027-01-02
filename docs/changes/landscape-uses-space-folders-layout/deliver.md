# Delivery account: landscape-uses-space-folders-layout

## Behaviour delivered

- The `landscape` layout now comes from jankeesvw/herdr-space-folders' `layouts/main-folders.json`, under the same name: `packages.conf` has `landscape=jankeesvw/herdr-space-folders:main-folders`.
- `install_herdr_app_layouts` accepts `<name>=<owner>/<repo>[@X.Y.Z][:<file>]` and links `layouts/<name>.json` to the clone's `layouts/<file>.json`; an empty or slashed file fails with the format message, a missing file names `layouts/<file>.json`.
- In landscape, `alt-up/down`, `ctrl-shift-pageup/pagedown`, `f13 ]/[`, `cmd-alt-]/[` and `ctrl-alt-cmd-]/[` step spaces in the drawn folder order (`space-folders.next/prev`); `f13 l` switches to portrait. Upstream's `ctrl-space` pair is left out (the `f13` leader replaces it).
- The landscape settings block copies the `main` block's values; `sheet_margin` is gone.
- Portrait, its repository and its mods are unchanged.

## Evidence

- Sandbox check: `herdr-app do layout.switch --name landscape` returned ok; `herdr-app status` showed `"layout": "landscape"` and `"errors": []`; the shot showed the space-folders sidebar (Spaces folders, Agents list), the tab strip and 4 px gaps.
- Live install: the worktree's task 55 exited 0; `~/.config/herdr-app/layouts/landscape.json` links to `main-folders.json`, `portrait.json` unchanged.

## Check results

- Tests: `env -u FPATH bin/test -j 2`, 131 files, 0 failed.
- Lint: `lefthook run pre-commit --all-files` (rubocop, shellcheck, yamllint, no-hardwrap) green.

## Review outcome

- Round 1 (Claude reviewer): no Important finding, two Nits (a 163-character comment line; an ambiguous "its" in sandbox step 1), both fixed.
- Round 2 (Claude reviewer): nothing found.

## Limitations

- The live window shows the new landscape only after Etienne restarts herdr-app; `keys.json` and `settings.json` take effect after merge, because they are stowed from the main checkout.
- The SteamOS Herdr version was not checked; main-folders needs Herdr 0.1.20 or later.
- Merging conflicts with the uncommitted herdr-app `settings.json` edit in the main checkout; this branch touches only the landscape block.
- No key presses were sent in the sandbox.
