# Plan: Bump herdr-space-finder to 0.5.1

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-18). Type: chore. Delivery: autonomous. Codex: no.

## Problem

The herdr-app space finder is pinned at `0.4.0`. It does not show the folders of the space-folders mod: no folder headers, no folder names in a search, no folder colors on spaces. Its tab rows show the tab's position (`1`, `2`) instead of the label the tab bar shows. Upstream tags `0.5.0` and `0.5.1` fix both, but this machine never installs them.

## Proposed outcome

The dotfiles install the space finder at `0.5.1`. After a herdr-app restart, the finder shows each group's trees under the space-folders mod's folder headers, a search such as `work` matches folder names, a space in a colored folder shows that color, and a tab row shows the tab bar label (for example `Claude Code`), which a search also matches.

## Affected users and systems

- Etienne, as the herdr-app user of the space finder.
- `packages.conf` (`HERDR_APP_MODS`) and the mod install task `install/tasks/55_install_herdr_app_mods.sh`.
- The clone at `~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder`, now detached at `0.4.0`.
- The space-folders mod (`jankeesvw/herdr-space-folders`, unpinned): `0.5.0` reads the folder data it writes to herdr-app shared state under the key `space-folders`. It is already installed by `packages.conf`; this change does not touch it.

## Constraints

- No new dependency, no stow run, no system tooling change.
- Permissions approved for the autonomous delivery: none needed (no gems, packages, system tools, migrations or deploy files).
- The pin format needs a tag: `<name>=<owner>/<repo>@<X.Y.Z>:<path>`. Tags `0.5.0` and `0.5.1` exist upstream as signed tags with GitHub Releases; `0.5.1` is the upstream `main` head.
- The mod path `mods/space-finder` stays the same. Between `0.4.0` and `0.5.1`, only `main.js` changes inside `mods/space-finder`; `mod.json` stays the same. Other upstream files (docs, tests, `package.json`, `LICENSE-SPACE-FOLDERS`) change outside the mod folder.
- `0.5.0` reads `shared("space-folders")` and falls back to no folders when that key is empty, so the finder still opens if the space-folders mod has not written data yet.

## In scope

- `packages.conf:151`: `space-finder=eirvandelden/herdr-space-finder@0.4.0:mods/space-finder` becomes `@0.5.1`.
- `test/herdr_app_mods_install_test.rb:115` (`test_packages_conf_lists_space_finder`): the expected entry becomes `@0.5.1`.

## Out of scope

- The tests at `test/herdr_app_mods_install_test.rb:149` and `:191`: they already read the real pin through `pins_for(FINDER).first` since the `0.4.0` bump, so they follow the new pin with no edit.
- The fixture tags (`0.1.0`, `0.2.0`) and `FINDER_PIN % "..."` in the other tests: they test the install mechanism against a fake bare repository, not the real pin.
- The other mod and layout pins (space-folders, golden-ratio, right-sidebar-layout). Pinning space-folders is a separate change.
- A herdr-app restart: Etienne restarts it from a plain terminal; agents never quit herdr-app.
- Any change to the space finder or space-folders repositories.
- `GLOSSARY.md`: see `## Design decisions`.

## Acceptance criteria

- `packages.conf` pins the space finder at `0.5.1`: the packages.conf test reads `space-finder=eirvandelden/herdr-space-finder@0.5.1:mods/space-finder`.
- Running the mod install task leaves the space finder clone detached at tag `0.5.1`, the `space-finder` link in `~/.config/herdr-app/mods` still points into that clone, and `herdr-app check` passes on that link.

## Decisions

- Bump the herdr-space-finder pin from `0.4.0` to `0.5.1` — `0.5.1` is the newest release, with signed tags and GitHub Releases for `0.5.0` and `0.5.1`.
- Do not stop at `0.5.0` — `0.5.1` fixes tab rows that showed the tab position instead of the tab bar label.
- Do not pin an untagged `main` commit — the pin format needs an `@X.Y.Z` tag.
- Type chore, delivered autonomously without Codex — Etienne's answer to the delivery question.
- Follow PR #332 (commit `9283d167`, "Bump herdr-space-finder to 0.4.0") as the model — same two files, same proof.
- No new permissions: no gems, packages, system tools, migrations or deploy files — none are needed for a pin bump.

## Open questions

None.

## Design

### Domain terms

No new terms. Uses the existing glossary term "Space finder" and the herdr-app mod pin format `<name>=<owner>/<repo>@<tag>:<path>`.

### Diagrams

Not affected: a version string changes; no objects or flows change.

### Signatures

Not affected: no Ruby or shell method changes.

Not checked: the dotfiles repository has no Steep setup.

### Complexity

Not affected: the install task fetches and checks out one tag, as today.

### Invariants

Not affected: the existing `herdr_app_pins_agree` check in the install task still applies; space-finder is the only entry for its repository.

### Alternatives

Not affected: a pin bump has one sensible shape. `0.5.0` and an untagged `main` commit are rejected under `## Decisions`.

## Design decisions

- No architect agents ran: the change has no object design to compare, the same call as the accepted `0.4.0` plan.
- `GLOSSARY.md` "Space finder" stays unchanged: it names the popup of the mod and its grouping, filters and fuzzy search; folder headers, folder search and tab bar labels are details of that same popup, not a new concept.

## Integration points

- `install/tasks/55_install_herdr_app_mods.sh` reads `HERDR_APP_MODS`, fetches the clone and checks out the pinned tag, then runs `herdr-app check` on each link.
- herdr-app loads the mod from `~/.config/herdr-app/mods/space-finder` on restart.
- At runtime the finder reads herdr-app shared state `space-folders`, which the space-folders mod writes.

## Files that change

- `packages.conf` — the space finder pin moves from `0.4.0` to `0.5.1`.
- `test/herdr_app_mods_install_test.rb` — the real-pin assertion at line 115 expects `@0.5.1`.

## Order of work

1. Change the assertion at `test/herdr_app_mods_install_test.rb:115` to `@0.5.1`. Run `bin/test test/herdr_app_mods_install_test.rb`; watch `test_packages_conf_lists_space_finder` fail. Commit it alone, as `3330ceca` did for `0.4.0`.
2. Change the pin in `packages.conf:151` to `@0.5.1`. Run the same file; watch it pass. The tests at lines 149 and 191 also run against the fixture's new `0.5.1` tag and must pass.
3. Run `bin/test` (full suite) and the lefthook linters on the touched files.
4. Run `./install/tasks/55_install_herdr_app_mods.sh` from the worktree. Confirm the task log shows the space-finder sync at `0.5.1` and `herdr-app check` passing on the space-finder link. Confirm `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder describe --tags` prints `0.5.1` and `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder symbolic-ref -q HEAD` exits non-zero (a detached HEAD). Confirm `readlink ~/.config/herdr-app/mods/space-finder` ends in `eirvandelden/herdr-space-finder/mods/space-finder`.
5. Record that check with the `delivery-evidence` script.

## Risks

- The install task syncs every entry, not only the space finder: it fast-forwards the unpinned space-folders clone, re-checks the golden-ratio and right-sidebar-layout pins, and runs `herdr-app check` on every link. A failure in an unrelated mod stops the task before the evidence step; report it, do not work around it.
- Running the install task from the worktree moves the shared clone to `0.5.1` before the merge. If the PR is closed, run the task again from the main checkout to roll the clone back to `0.4.0`.
- herdr-app keeps the old mod loaded until a restart; the new finder behaviour shows only after Etienne restarts it.
- The folder view depends on the space-folders mod writing `space-folders` shared state in the format `0.5.0` copied from it. space-folders is unpinned, so an upstream change to that format could empty or break the folder view later; the finder itself still opens. Rollback is the one-line pin change.
- An upstream regression in `0.5.0` or `0.5.1` would show only in the live app; rollback is the same one-line pin change.

## Proof

- `packages.conf` pins the space finder at `0.5.1` → `test/herdr_app_mods_install_test.rb` `test_packages_conf_lists_space_finder`
- The clone sits detached at `0.5.1`, the link points into it, and herdr-app accepts the mod → check: `./install/tasks/55_install_herdr_app_mods.sh` logs the space-finder sync at `0.5.1` and `herdr-app check` passes on the space-finder link; then `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder describe --tags` prints `0.5.1`, `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder symbolic-ref -q HEAD` exits non-zero (detached HEAD; upstream `main` is the same commit as `0.5.1`, so `describe` alone cannot tell them apart), and `readlink ~/.config/herdr-app/mods/space-finder` ends in `eirvandelden/herdr-space-finder/mods/space-finder`.

Per changed file, the unit tests expected:
- `packages.conf`: configuration, no test of its own beyond the existing packages.conf assertion.
- `test/herdr_app_mods_install_test.rb`: `test_packages_conf_lists_space_finder` expects `@0.5.1`; `test_a_pinned_mod_checks_out_its_tag_detached` (line 149) and `test_an_entry_that_loses_its_pin_returns_to_the_default_branch` (line 191) follow the pin through `pins_for(FINDER)` unchanged.

Test setup: none new; the test reads the real `packages.conf` through `bash_array`, and the fixture tags the real pin on its fake repository.

---
Domain skills applied: dotfiles-maintenance, glossary.

## Critique

### Round 1 (Claude, claude -p --model opus)

- The Proof check runs only `git describe --tags`, which cannot tell a detached clone from one on `main`, because upstream `main` and `0.5.1` are the same commit → fixed (Proof and Order of work step 4 now also require `git ... symbolic-ref -q HEAD` to exit non-zero, as the test helper `attached?` does)
