# Delivery account: portrait-layout-dotfiles

## Behaviour delivered

- `packages.conf` installs the `portrait` layout from `eirvandelden/herdr-portrait-layout`, unpinned: task 55 links `layouts/portrait.json` and the mods `folder-bar`, `pane-header` and `tabs-bottom` next to the `right` layout.
- In `portrait`, `herdr-app-pane` opens every split down: the stage row, the review terminal, `open-pr-dash`, and the no-space fallback of a new row or a worktree terminal. Other layouts, and a status answer that names no layout, keep today's directions. A failing `herdr-app status` still refuses an open, as before.
- `keys.json` has a `layout:portrait` section that splits `f13 f`, `f13 g` and `f13 i` down; `settings.json` has `layouts.portrait` with `window_strip: off`.
- `test/herdr_app_keys_test.rb` guards now read `layout:*` sections; comments and printed text in `panes.rb`, `hand-off-plan.sh`, `start-review.sh` and `open-pr-dash.sh` name no direction; `herdr-app-cores.md` names the portrait layout; `GLOSSARY.md` adds **Shown layout** and rewords **Row**.

## Evidence

- `task55-temp-home`: task 55 in an empty temporary HOME, cloning from GitHub, exited 0 and linked the portrait layout and its three mods into `~/.local/share/herdr-app-mods/eirvandelden/herdr-portrait-layout`; `herdr-app check` passed on each.
- `follow-keys-per-layout`: `f13 f`, `f13 g`, `f13 i` are `down` in `layout:portrait` and `right` in `global`.
- `portrait-status-layout`: `herdr-app status` in the running window answers `layout=portrait`, the key `Window#layout` reads.

## Check results (on 7ad8cb69)

- Tests: `env -u FPATH bin/test` — 131 files, 0 failed. One earlier run failed with no captured output; two reruns passed.
- Lint: `lefthook run pre-commit --all-files`, CI's rubocop, shellcheck, yamllint and no-hardwrap commands over the whole tree, and rubocop plus JSON parse on the changed files — all pass.
- The whole-tree lint passes because PR #341 (`whole-tree-lint-fixes`, merged as 15a6d8aa) first fixed SC2337 in the vendored rails-upgrade script and removed the stale `vscode/` folder; this branch was rebased on it, resolving one conflict in `hand-off-plan.sh`.

## Review outcome

- Plan critique (fresh Claude): 11 findings, 10 fixed, 1 dismissed.
- Code review round 1 (Claude, cfc83b8a): no bugs, 3 nits (two over-long comments, a repeated `packages.conf` read in the keys test), all fixed in 7ad8cb69.
- Code review round 2 (Claude, 7ad8cb69): no findings.

## Limitations

- The follow keys were not pressed live in herdr-app, by Etienne's choice; the keys test proves the section, which loads after the switch-over.
- Etienne's switch-over is manual, in this order: `herdr-app do layout.switch --name right`; `trash ~/.config/herdr-app/layouts/portrait.json ~/.config/herdr-app/mods/{folder-bar,pane-header,tabs-bottom}`; `./install/tasks/55_install_herdr_app_mods.sh` from the main checkout on main; restart herdr-app from a plain terminal; `herdr-app do layout.switch --name portrait`.
- `herdr-portrait-layout` stays unpinned until its first release tag; every install run pulls its main.
- `bin/test` needs `env -u FPATH` in a shell with a stale zsh `FPATH`.
- Deferred to later plans: retiring `right`, `herdr-right-sidebar-layout`, the `layout:right` keys and the agents list (after plan 3, `landscape`); pinning herdr-portrait-layout.
