# Plan: Bump herdr-space-finder to 0.8.0

Author: Claude. Status: accepted (2026-12-21). Type: chore. Delivery: autonomous. Codex: no

## Problem

The space finder in herdr-app runs the mod at 0.5.1. The Pin in `packages.conf` keeps the clone on that tag, so the finder misses the 0.6.0–0.8.0 behaviour: it opens on the all filter when a tab is done, and a search shows scattered weak matches.

## Proposed outcome

This change delivers one thing: the install task puts the space finder clone on tag 0.8.0. The new behaviour comes from upstream and shows only after Etienne restarts herdr-app: after that restart, the finder opens on the blocked filter when a tab is blocked, else on the done filter when a tab is done, else on all. A search hides a tab with no terminal id match whose fuzzy score is under half the best fuzzy score.

## Affected users and systems

Etienne, on every machine that runs install task 55 (macOS and SteamOS). The clone at `~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder` and its link in the herdr-app home.

## Constraints

- One repository has one Pin across `HERDR_APP_MODS` and `HERDR_APP_LAYOUTS`; herdr-space-finder appears only in `HERDR_APP_MODS`.
- A changed mod loads only after a herdr-app restart from a plain terminal.
- Approved permissions: none needed. No gems, packages, system tools, migrations or deploy files.

## In scope

- `packages.conf`: the space-finder Pin from `@0.5.1` to `@0.8.0`.
- `test/herdr_app_mods_install_test.rb`: the `test_packages_conf_lists_space_finder` assertion to `@0.8.0`.

## Out of scope

- The other Pins (golden-ratio 0.1.0, right-sidebar-layout 0.1.0) and the unpinned space-folders entry.
- The `keys.json` binding `f13 space` and the GLOSSARY entry for the space finder; neither names a version.
- Any change in the herdr-space-finder repository itself.
- Restarting herdr-app; Etienne does that after the merge.

## Acceptance criteria

- `packages.conf` lists `space-finder=eirvandelden/herdr-space-finder@0.8.0:mods/space-finder`.
- Running install task 55 exits 0 and leaves the space finder clone detached exactly at tag 0.8.0.

## Decisions

- Autonomous delivery without Codex — Etienne chose it for a one-line pin bump.

## Open questions

None.

## Design

### Domain terms

Pin and Space finder, both in `GLOSSARY.md`. No new terms.

### Diagrams

Not affected: no object changes, only a config value.

### Signatures

Not affected: no Ruby methods change.

### Complexity

Not affected: the task clones or checks out one tag, as before.

### Invariants

Not affected: the install task already keeps a pinned clone detached at its tag (`test_*` pin tests in `test/herdr_app_mods_install_test.rb`).

### Alternatives

- Drop the Pin and track `main`: rejected; `herdr-app-cores.md` says Etienne's herdr repositories stay pinned.
- Bump to 0.6.0 or 0.7.0 only: rejected; Etienne asked for the latest, and 0.8.0 is the latest release.
- No architect agents ran: a pin bump has no object design to compare.

## Design decisions

None beyond the alternatives above.

## Integration points

- `install/tasks/55_install_herdr_app_mods.sh` reads `packages.conf` and checks out the tag.
- GitHub tag `0.8.0` on `eirvandelden/herdr-space-finder` (exists, released 2026-12-20).

## Files that change

- `test/herdr_app_mods_install_test.rb` — `test_packages_conf_lists_space_finder` expects `@0.8.0`.
- `packages.conf` — space-finder Pin `@0.5.1` → `@0.8.0`.

## Order of work

1. Change the assertion in `test_packages_conf_lists_space_finder` to `@0.8.0`. Run `bin/test test/herdr_app_mods_install_test.rb`; watch that one test fail. Commit ("Test the space finder pin at 0.8.0"), as the 0.5.1 bump did in `b1d17c3d`.
2. Change the Pin in `packages.conf`. Run the same test file; it passes. Commit ("Bump herdr-space-finder to 0.8.0"), as `1115de8f` did.
3. Run `bin/test` and the lefthook linters.
4. Run `install/tasks/55_install_herdr_app_mods.sh` from the worktree; it exits 0 (a failed `herdr-app check` calls `die`). Check `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder describe --tags --exact-match` prints `0.8.0`. Record both with `delivery-evidence`.
5. The PR body lists under Limitations that the filter and search behaviour stays unchecked until Etienne restarts herdr-app and presses `f13 space` with a blocked tab and with a done tab.

## Risks

- Running task 55 from the worktree moves the local clone to 0.8.0 before the merge. That is the intended end state; going back is setting `@0.5.1` and running the task again.
- Task 55 runs every entry, not only the space finder: it fast-forwards the unpinned `space-folders` clone and runs `herdr-app check` on every link. A new upstream commit there reaches the live setup before the merge. A failure on another mod is a separate problem: record it and do not count it against this Pin.
- If 0.8.0 breaks the finder, the restart shows it; the fix is an older Pin, not a change here.

## Proof

- `packages.conf` lists the 0.8.0 Pin → `test/herdr_app_mods_install_test.rb` `test_packages_conf_lists_space_finder`
- Task 55 exits 0 and the clone sits exactly at 0.8.0 → check: `install/tasks/55_install_herdr_app_mods.sh` (exit 0), then `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder describe --tags --exact-match`

Per changed file, the unit tests expected, named as behaviour:
- `packages.conf`: configuration, no tests of its own; covered by the assertion above.
- `test/herdr_app_mods_install_test.rb`: only the existing `test_packages_conf_lists_space_finder` changes.

Test setup: none new; the test reads `packages.conf` through `bash_array`.

---
Domain skills applied: dotfiles-maintenance, glossary.

## Critique

### Round 1 (Claude, claude -p --model opus)

- The Proposed outcome promises filter and search behaviour that no Proof covers; the check needs a restart, which is out of scope → fixed (outcome now says the change delivers the clone at 0.8.0 only; step 5 puts the unchecked behaviour under Limitations in the PR body)
- Step 4 reads task output instead of the exit code, and `describe --tags` can print a near miss → fixed (step 4, the criterion and the Proof line require exit 0 and `describe --tags --exact-match`)
- Risks omit that task 55 runs every entry, so another mod can change or fail the check → fixed (Risks line added; a failure on another mod is recorded as a separate problem)
