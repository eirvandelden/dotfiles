# Delivery account: herdr-right-sidebar-layout

Plan: `docs/changes/herdr-right-sidebar-layout/plan.md` (accepted 2026-12-11, autonomous, Codex: no). Coordinator: herdr-app terminal t1vq.

## Behaviour delivered

- `install.sh` installs Etienne's herdr repositories at the version `packages.conf` pins: `space-finder@0.2.0`, `golden-ratio@0.1.0` and the right layout `@0.1.0`. `space-folders` stays unpinned. Editing a pin updates or rolls back a clone.
- A new `HERDR_APP_LAYOUTS` array installs a layout and its mod folders from a repository. The right layout comes from `eirvandelden/herdr-right-sidebar-layout` and golden-ratio from `eirvandelden/herdr-golden-ratio`, both released as `0.1.0` (signed tags and GitHub Releases).
- The dotfiles repository no longer holds `layouts/right.json`, `tabs-right`, `pane-right`, `golden-ratio`, `agents-done`, `agents-blocked`, or `; d` and `; b`.
- `settings.json` sets the Personal theme pair as its global `theme`, because the layout release names no root theme. It also colours the `main` layout.

## Evidence

- Lint: rubocop on the touched test files and shellcheck on `install/utils.sh` and task 55, green (`lint`).
- Tests: every `test/herdr_app_*_test.rb` file and `test/isolated_git_test.rb`, 0 failures (`installer-and-herdr-app`).
- Scratch install run against the real GitHub repositories, twice (`install-task-scratch-run`): the layout and mod links resolve into the clones, `herdr-app check` passes on `tabs-right`, `pane-right` and `golden-ratio`, the clones sit at `0.1.0`, `0.1.0` and `0.2.0`, and the second run changes nothing.

## Review outcome

Five rounds by the Claude `reviewer` agent, none with an Important finding after round 1.

- Round 1: one Important (the rollback advice named a commit a pin cannot take) and four nits, all fixed.
- Round 2: one nit about the advice for an unpinned and a pinned entry, fixed.
- Round 3: clean.
- Round 4: three nits after the theme change, fixed.
- Round 5: clean.

## Departures from the plan

- The layout release has no root theme, so the Personal pair moved to `settings.json`. Etienne chose that over a right-only setting; `plan.md` records it.

## Limitations

- The right layout was not selected in a running herdr-app window; Etienne checks it after the install.
- `test/mobile_tooling_test.rb` fails on `origin/main` too, because its `codex_block` stops before the `[mcp_servers.MobileBuildMCP.env]` subtable. It needs its own branch (rule 25).
- The layout repository's `CHANGELOG.md` dates `0.1.0` 2026-12-15, the merge was 2026-12-16.
- One-time command before the first install: `trash ~/.config/herdr-app/mods/{tabs-right,pane-right,golden-ratio,agents-done,agents-blocked} ~/.config/herdr-app/layouts/right.json`.
