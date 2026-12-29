# Plan: Bump herdr-space-finder to 0.11.1

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-29). Type: chore. Delivery: autonomous. Codex: no.

## Problem

The dotfiles install the herdr-space-finder mod pinned at tag 0.10.0. Tags 0.11.0 and 0.11.1 exist on `eirvandelden/herdr-space-finder` (0.11.1 released 2026-12-29). A machine that runs the install gets the old mod.

## Proposed outcome

The install task checks out herdr-space-finder at tag 0.11.1. The test that guards the `packages.conf` entry expects 0.11.1.

## Affected users and systems

- Etienne's machines (macOS and SteamOS) that run `install/tasks/55_install_herdr_app_mods.sh`.
- `packages.conf` (`HERDR_APP_MODS`) and `test/herdr_app_mods_install_test.rb`.

## Constraints

- The repository stays pinned to a tag; it is not unpinned.
- Prose in `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` names no version. Leave it.
- No stow run. No new dependency. No permissions under playbook rules 8, 9, 11, 12 or 13 are needed.

## In scope

- `packages.conf` line 151: `@0.10.0` → `@0.11.1`.
- `test/herdr_app_mods_install_test.rb` line 116: the expected entry `@0.10.0` → `@0.11.1`.

## Out of scope

- The `FINDER_PIN % "<version>"` fixtures in the same test file (0.1.0, 0.2.0, 0.99.0, 9.9.9). They run against a local bare repository and do not track the real pin.
- Other mods and layouts (space-folders, golden-ratio, portrait/landscape).
- Running the install task or stow on any machine, and restarting herdr-app.
- The herdr-app-cores reference prose.

## Acceptance criteria

- After the change, `HERDR_APP_MODS` in `packages.conf` lists `space-finder=eirvandelden/herdr-space-finder@0.11.1:mods/space-finder`, and no entry names 0.10.0.
- `test_packages_conf_lists_space_finder` passes against that entry.

## Decisions

- Bump the pin from 0.10.0 to 0.11.1, the latest tag — agreed with the coordinator in the brainstorm.
- Edit `packages.conf` line 151 and the assertion on test line 116 — these are the only two places that name the real pin.
- Do not unpin the repository — the herdr-app-cores reference says Etienne's herdr repositories stay pinned.
- Deliver autonomously without Codex — no reason given; a fresh Claude critiques the plan and Claude alone reviews the code.
- Proof stops at the test and the tag and folder checks; no install run in a temp HOME — "just upgrade so i can use the new version".

## Open questions

None.

## Design

### Domain terms

Pin: the `@X.Y.Z` tag on a `HERDR_APP_MODS` entry. The install clone stays detached at that tag.

### Diagrams

Not affected: a version string in one config entry.

### Signatures

Not affected: no Ruby or shell code changes. Not checked: the dotfiles repository has no Steepfile.

### Complexity

Not affected.

### Invariants

One repository has one pin across `HERDR_APP_MODS` and `HERDR_APP_LAYOUTS`. herdr-space-finder appears only in `HERDR_APP_MODS`, so the bump keeps this. Enforced by `herdr_app_pins_agree` (`install/utils.sh:722`), called from the install task.

### Alternatives

Not affected: the brainstorm rejected unpinning; no other design applies.

## Design decisions

None.

## Integration points

`install/tasks/55_install_herdr_app_mods.sh` reads `HERDR_APP_MODS` and checks out the tag on its next run.

## Files that change

- `packages.conf` — the space-finder pin moves to 0.11.1.
- `test/herdr_app_mods_install_test.rb` — the packages.conf assertion expects 0.11.1.

## Order of work

1. Precondition: run `git ls-remote --exit-code --tags https://github.com/eirvandelden/herdr-space-finder refs/tags/0.11.1` and `gh api 'repos/eirvandelden/herdr-space-finder/contents/mods/space-finder/mod.json?ref=0.11.1'`; both exit 0.
2. Change the assertion on test line 116 to 0.11.1. Run `bin/test test/herdr_app_mods_install_test.rb`; watch `test_packages_conf_lists_space_finder` fail.
3. Change `packages.conf` line 151 to 0.11.1. Run the same file; watch it pass.
4. Run `bin/test` (full suite; under high load `env -u FPATH bin/test -j 2`) and the lefthook linters on the touched files.
5. Commit as `Bump herdr-space-finder to 0.11.1`.

## Risks

- 0.11.0 changes the finder layout (collapsed one-tab rows, breadcrumbs, 800px window); 0.11.1 fixes an "interrupted" error with many spaces and folder rules. Neither release notes a moved mod folder or a new setting, so `mods/space-finder` stays valid; step 1 checks the folder at the tag. The new behaviour takes effect only after the next install run and a herdr-app restart, which stay manual and out of scope.
- A tag that does not exist would make the install fail; step 1 rules it out (0.11.1 and its mods/space-finder/mod.json confirmed on 2026-12-29).

## Proof

- packages.conf lists space-finder at 0.11.1 → `test/herdr_app_mods_install_test.rb` `test_packages_conf_lists_space_finder`
- Tag 0.11.1 exists upstream → check: `git ls-remote --exit-code --tags https://github.com/eirvandelden/herdr-space-finder refs/tags/0.11.1`
- The mod folder exists at that tag → check: `gh api 'repos/eirvandelden/herdr-space-finder/contents/mods/space-finder/mod.json?ref=0.11.1'`

Per changed file, the unit tests expected:
- `packages.conf`: configuration; covered by `test_packages_conf_lists_space_finder`.
- `test/herdr_app_mods_install_test.rb`: the assertion itself.

Test setup: none new; the test reads `packages.conf` through the existing `bash_array` helper.

---
Domain skills applied: dotfiles-maintenance.

## Critique

### Round 1 (claude -p --model opus)

- The `mods/space-finder` folder check rests on release notes only; the test fixture cannot catch a moved folder → fixed (step 1 and a Proof line check `mods/space-finder/mod.json` at tag 0.11.1 with `gh api`)
- The `grep refs/tags/0.11.1` match is unanchored and also matches `0.11.10` or `0.11.1-rc` → fixed (step 1 and the Proof line use `git ls-remote --exit-code --tags <url> refs/tags/0.11.1`)
