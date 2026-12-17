# Plan: Bump herdr-space-finder to 0.4.0

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-17). Type: chore. Delivery: autonomous. Codex: no.

## Problem

The herdr-app space finder is pinned at `0.2.0`. It cannot show search matches outside the active filter, and it cannot find a tab by terminal id (`t117`, `vps/t5`). Upstream tags `0.3.0` and `0.4.0` add both, but this machine never installs them.

## Proposed outcome

The dotfiles install the space finder at `0.4.0`. After a herdr-app restart, the finder shows matches outside the filter below an `in other filters: N` divider, finds a tab by terminal id, and lists terminal ids on tab rows.

## Affected users and systems

- Etienne, as the herdr-app user of the space finder.
- `packages.conf` (`HERDR_APP_MODS`) and the mod install task `install/tasks/55_install_herdr_app_mods.sh`.
- The clone at `~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder`, now detached at `0.2.0`.

## Constraints

- No new dependency, no stow run, no system tooling change.
- Permissions approved for the autonomous delivery: none needed (no gems, packages, system tools, migrations or deploy files).
- The mod path `mods/space-finder` stays the same. Between `0.2.0` and `0.4.0`, only `main.js` changes inside `mods/space-finder`; `mod.json` stays the same. Other upstream files (docs, tests, `package.json`) change outside the mod folder.

## In scope

- `packages.conf:151`: `space-finder=eirvandelden/herdr-space-finder@0.2.0:mods/space-finder` becomes `@0.4.0`.
- `test/herdr_app_mods_install_test.rb:115` (`test_packages_conf_lists_space_finder`): the expected entry becomes `@0.4.0`.
- Lines 149 and 191 of the same file: two tests that read the real pin through the fixture assert `pins_for(FINDER).first` instead of a literal `0.2.0` (departure found while implementing: the fixture tags the real pin on the main head).

## Out of scope

- The fixture tags (`%w[0.1.0 0.2.0]`) and `FINDER_PIN % "0.2.0"` in the other tests: they test the install mechanism against a fake bare repository, not the real pin.
- The other mod and layout pins (golden-ratio, right-sidebar-layout).
- A herdr-app restart: Etienne restarts it from a plain terminal; agents never quit herdr-app.
- Any change to the space finder repository itself.

## Acceptance criteria

- `packages.conf` pins the space finder at `0.4.0`: the packages.conf test reads `space-finder=eirvandelden/herdr-space-finder@0.4.0:mods/space-finder`.
- Running the mod install task leaves the space finder clone detached at tag `0.4.0`, and the `space-finder` link in `~/.config/herdr-app/mods` still points into that clone.

## Decisions

- Bump herdr-space-finder from `0.2.0` to `0.4.0`, the latest upstream tag — picks up the other-filters divider (0.3.0) and terminal-id search (0.4.0).
- Update only the real-pin assertion at `test/herdr_app_mods_install_test.rb:115`, not the fixture tags — the other tests exercise the install mechanism against a fake repository.
- Deliver autonomously without Codex — hands-off to a verified PR at Claude-only token cost.

## Open questions

None.

## Design

### Domain terms

No new terms. Uses the existing herdr-app mod pin format `<name>=<owner>/<repo>@<tag>:<path>`.

### Diagrams

Not affected: a version string changes; no objects or flows change.

### Signatures

Not affected: no Ruby or shell method changes.

Not checked: the dotfiles repository has no Steep setup.

### Complexity

Not affected: the install task clones or checks out one tag, as today.

### Invariants

Not affected: the existing `herdr_app_pins_agree` check in the install task still applies.

### Alternatives

Not affected: a pin bump has one sensible shape. Bumping to `0.3.0` only would skip the terminal-id search Etienne wants.

## Design decisions

- No architect agents ran: the change has no object design to compare.
- `GLOSSARY.md` "Space finder" stays unchanged: it names the mod and its fuzzy search, and terminal-id search is part of that search.

## Integration points

- `install/tasks/55_install_herdr_app_mods.sh` reads `HERDR_APP_MODS` and checks out the pinned tag.
- herdr-app loads the mod from `~/.config/herdr-app/mods/space-finder` on restart.

## Files that change

- `packages.conf` — the space finder pin moves from `0.2.0` to `0.4.0`.
- `test/herdr_app_mods_install_test.rb` — the real-pin assertion expects `0.4.0`.

## Order of work

1. Change the assertion at `test/herdr_app_mods_install_test.rb:115` to `@0.4.0`. Run `bin/test test/herdr_app_mods_install_test.rb`; watch `test_packages_conf_lists_space_finder` fail.
2. Change the pin in `packages.conf:151` to `@0.4.0`. Run the same file; watch it pass.
3. Run `bin/test` (full suite) and the lefthook linters on the touched files.
4. Run `./install/tasks/55_install_herdr_app_mods.sh` from the worktree. Confirm `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder describe --tags` prints `0.4.0` and `git ... status` reports a detached HEAD. Confirm `readlink ~/.config/herdr-app/mods/space-finder` points into that clone, and that the task log shows `herdr-app check` passing on the space-finder link.
5. Record that check with the `delivery-evidence` script.

## Risks

- The install task syncs every entry, not only the space finder: it fast-forwards the unpinned space-folders clone, re-checks the golden-ratio and right-sidebar-layout pins, and runs `herdr-app check` on every link. A failure in an unrelated mod stops the task before the evidence step; report it, do not work around it.
- Running the install task from the worktree moves the shared clone to `0.4.0` before the merge. If the PR is closed, run the task again from the main checkout to roll the clone back to `0.2.0`.
- herdr-app keeps the old mod loaded until a restart; the new finder behaviour shows only after Etienne restarts it.
- An upstream regression in `0.3.0` or `0.4.0` would show only in the live app; rollback is the same one-line pin change.

## Proof

- `packages.conf` pins the space finder at `0.4.0` → `test/herdr_app_mods_install_test.rb` `test_packages_conf_lists_space_finder`
- The clone sits detached at `0.4.0`, the link points into it, and herdr-app accepts the mod → check: `./install/tasks/55_install_herdr_app_mods.sh` logs the space-finder sync at `0.4.0` and `herdr-app check` passes on the space-finder link; then `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder describe --tags` prints `0.4.0`, and `readlink ~/.config/herdr-app/mods/space-finder` ends in `eirvandelden/herdr-space-finder/mods/space-finder`.

Per changed file, the unit tests expected:
- `packages.conf`: configuration, no test of its own beyond the existing packages.conf assertion.
- `test/herdr_app_mods_install_test.rb`: `test_packages_conf_lists_space_finder` expects `@0.4.0`.

Test setup: none new; the test reads the real `packages.conf` through `bash_array`.

---
Domain skills applied: dotfiles-maintenance, glossary.

## Critique

### Round 1 (Claude, claude -p --model opus)

- Constraints claim "upstream changes only main.js" is wrong: 16 files change between the tags, only main.js inside the mod folder → fixed (Constraints now says only `main.js` changes inside `mods/space-finder`, `mod.json` unchanged, other upstream files change outside it)
- Order of work step 4 runs the whole install task; Risks omit its effect on other mods, and Proof does not use `herdr-app check` → fixed (Risks line on syncing every entry; Proof and step 4 now require the space-finder sync log at 0.4.0 and a passing `herdr-app check`)
- Plan does not say whether the GLOSSARY "Space finder" entry changes → fixed (Design decisions: the entry stays unchanged, because terminal-id search is part of its fuzzy search)
