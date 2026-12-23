# Plan: Bump herdr-space-finder to 0.10.0

Author: Claude. Status: accepted (2026-12-23). Type: chore. Delivery: autonomous. Codex: no

## Problem

The space finder in herdr-app runs the mod at 0.5.1. The Pin in `packages.conf` keeps the clone on that tag, so the finder misses the 0.6.0–0.10.0 behaviour: it opens on the all filter when a tab is done, a search shows scattered weak matches, and its errors and warnings go nowhere Etienne can read them.

## Proposed outcome

This change delivers one thing: the install task puts the space finder clone on tag 0.10.0. The new behaviour comes from upstream and shows only after Etienne restarts herdr-app: after that restart, the finder opens on the blocked filter when a tab is blocked, else on the done filter when a tab is done, else on all. A search hides a tab with no terminal id match whose fuzzy score is under half the best fuzzy score. The finder writes its errors and warnings to `~/.config/herdr-app/space-finder.log`, the last 200 lines.

## Affected users and systems

Etienne, on every machine that runs install task 55 (macOS and SteamOS). The clone at `~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder` and its link in the herdr-app home. The new `~/.config/herdr-app/space-finder.log`: `~/.config/herdr-app` is a real directory with per-file stow links (`keys.json`, `settings.json`), so the log lands outside this repository; the global `*.log` ignore would cover it there too.

## Constraints

- One repository has one Pin across `HERDR_APP_MODS` and `HERDR_APP_LAYOUTS`; herdr-space-finder appears only in `HERDR_APP_MODS`.
- A changed mod loads only after a herdr-app restart from a plain terminal.
- Approved permissions: none needed. No gems, packages, system tools, migrations or deploy files.

## In scope

- `packages.conf`: the space-finder Pin from `@0.8.0` to `@0.10.0` on this branch (`@0.5.1` to `@0.10.0` against main).
- `test/herdr_app_mods_install_test.rb`: the `test_packages_conf_lists_space_finder` assertion from `@0.8.0` to `@0.10.0`.

## Out of scope

- The other Pins (golden-ratio 0.1.0, right-sidebar-layout 0.1.0) and the unpinned space-folders entry.
- The `keys.json` binding `f13 space` and the GLOSSARY entry for the space finder; neither names a version.
- Any change in the herdr-space-finder repository itself.
- A `.gitignore` entry for `space-finder.log`: the log is written outside this repository.
- Renaming the branch or slug `bump-herdr-space-finder-0-8-0`: open PR #345 is tied to it.
- Restarting herdr-app; Etienne does that after the merge.

## Acceptance criteria

- `packages.conf` lists `space-finder=eirvandelden/herdr-space-finder@0.10.0:mods/space-finder`.
- Running install task 55 exits 0 and leaves the space finder clone detached exactly at tag 0.10.0.

## Decisions

- Autonomous delivery without Codex — Etienne chose it for a one-line pin bump.
- Update to 0.10.0 instead of 0.8.0, on the same PR #345 — Etienne asked for it after 0.10.0 was released while the PR was open.
- Let CI cover the full suite; when local load makes it flake, record the local full suite with `bin/test -j 2` — Etienne chose it after three load-related failures.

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
- Stay at 0.8.0, or bump to 0.9.0 only: rejected; Etienne asked for 0.10.0, the latest release. 0.9.0 changes the upstream release tooling and adds a moving major tag `0` (see Risks).
- No architect agents ran: a pin bump has no object design to compare.

## Design decisions

None beyond the alternatives above.

## Integration points

- `install/tasks/55_install_herdr_app_mods.sh` reads `packages.conf` and checks out the tag.
- GitHub tag `0.10.0` on `eirvandelden/herdr-space-finder` (exists, released 2026-12-21).

## Files that change

- `test/herdr_app_mods_install_test.rb` — `test_packages_conf_lists_space_finder` expects `@0.10.0`.
- `packages.conf` — space-finder Pin `@0.8.0` → `@0.10.0` on this branch (`@0.5.1` → `@0.10.0` against main).

## Order of work

The branch already holds the 0.8.0 commits ("Test the space finder pin at 0.8.0", "Bump herdr-space-finder to 0.8.0"). Add two commits on top:

1. Change the assertion in `test_packages_conf_lists_space_finder` to `@0.10.0`. Run `bin/test test/herdr_app_mods_install_test.rb`; watch that one test fail. Commit ("Test the space finder pin at 0.10.0").
2. Change the Pin in `packages.conf` to `@0.10.0`. Run the same test file; it passes. Commit ("Bump herdr-space-finder to 0.10.0").
3. Run `bin/test` and the lefthook linters. Strip the stale `FPATH` (`env -u FPATH`); at a load average above about 30 use `bin/test -j 2` and name it in `--limits`.
4. Run `install/tasks/55_install_herdr_app_mods.sh` from the worktree; it exits 0 (a failed `herdr-app check` calls `die`). Check `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder tag --points-at HEAD` lists `0.10.0` (`grep -qx 0.10.0`); `describe --exact-match` can print the moving tag `0` on the same commit. Record both with `delivery-evidence`.
5. The PR body lists under Limitations that the filter and search behaviour stays unchecked until Etienne restarts herdr-app and presses `f13 space` with a blocked tab and with a done tab, then checks that `~/.config/herdr-app/space-finder.log` is absent or holds no error.
6. Run `review` on the new head; the only round covers the 0.8.0 head, and the pre-push check refuses a push while it is older than the last code commit.
7. Rewrite `deliver.md` for 0.10.0, with the 0.8.0 evidence replaced. Run `deliver`: it edits the PR #345 body. Set the PR title to "Bump herdr-space-finder to 0.10.0" with `gh pr edit 345 --title`, because `deliver` edits only the body. Then `ship --no-merge`.

## Risks

- Running task 55 from the worktree moves the local clone to 0.10.0 before the merge. That is the intended end state; going back is setting `@0.5.1` and running the task again.
- Task 55 runs every entry, not only the space finder: it fast-forwards the unpinned `space-folders` clone and runs `herdr-app check` on every link. A new upstream commit there reaches the live setup before the merge. A failure on another mod is a separate problem: record it and do not count it against this Pin.
- Upstream 0.9.0 added a moving tag `0`. `herdr_app_mod_pin` (`install/utils.sh`) runs `git fetch --quiet --tags origin` without `--force`, so a later Pin bump, after upstream moved `0`, gets a rejected tag update and task 55 dies under `set -e`. This bump fetches `0` for the first time, so it does not fail now. The fix (`--force` on that fetch, with a test) is a separate branch, proposed to Etienne, not part of this change.
- If 0.10.0 breaks the finder, the restart shows it; the fix is an older Pin, not a change here.

## Proof

- `packages.conf` lists the 0.10.0 Pin → `test/herdr_app_mods_install_test.rb` `test_packages_conf_lists_space_finder`
- Task 55 exits 0 and the clone sits exactly at 0.10.0 → check: `install/tasks/55_install_herdr_app_mods.sh` (exit 0), then `git -C ~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder tag --points-at HEAD | grep -qx 0.10.0`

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

### Round 2 (Claude, claude -p --model opus)

- Step 4's `describe --tags --exact-match` can print the moving tag `0`, which sits on the same commit as `0.10.0` → fixed (step 4, the criterion check and the Proof line use `tag --points-at HEAD | grep -qx 0.10.0`)
- 0.9.0 is not tooling-only here: its moving tag `0` makes a later Pin bump fail, because `herdr_app_mod_pin` fetches tags without `--force` → fixed (Risks names it; the fix goes to a separate branch proposed to Etienne; the Alternatives line is corrected)
- The Order of work stops before the push and leaves the PR title, body, `deliver.md` and review on 0.8.0 → fixed (steps 6 and 7 add the review, the `deliver.md` rewrite, `deliver`, the title edit and `ship --no-merge`)
- In scope and Files that change name `@0.5.1` as the baseline, but the branch holds `@0.8.0` → fixed (both name `@0.8.0` to `@0.10.0` on the branch, `@0.5.1` against main)
- The log check assumes `space-finder.log` exists; upstream writes it only on an error or a warning → fixed (step 5 says absent or holds no error)
