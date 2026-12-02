# Plan: Install the space finder mod and bind it to `; space`

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-02). Type: chore. Delivery: autonomous. Codex review: no.

## Problem

`; space` opens the shipped `picker` mod. The picker has no modal state filters, no fuzzy search and does not nest change spaces under their checkout's space, so Etienne cannot find a blocked or done tab the way the old herdr TUI finder let him. The space finder that does this is a separate mod in its own repository, `eirvandelden/herdr-space-finder`, planned there as change `space-finder`. This machine does not install it yet, and no key opens it.

## Proposed outcome

`install.sh` installs the space finder from `eirvandelden/herdr-space-finder` like `space-folders`, and `; space` opens it. `cmd-p` and `ctrl-shift-k` still open the shipped picker.

## Affected users and systems

- Etienne, in every herdr-app window on every machine that runs `install.sh`.
- `packages.conf` (`HERDR_APP_MODS`), `install/tasks/55_install_herdr_app_mods.sh` (unchanged, reads the list).
- `herdr-app/.config/herdr-app/keys.json`, stowed into `~/.config/herdr-app/keys.json`.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md`, which documents `; space`.

## Constraints

- The mod repository must be public on GitHub, and its default branch must hold `mods/space-finder/mod.json`, before this change is verified or merged. A missing folder makes `install_herdr_app_mods` die with "has no folder", which fails `install.sh`. A folder without a loadable mod passes that check; only `herdr-app check` catches it, and the task skips that check when herdr-app is not installed. The delivery checks the repository first (`git ls-remote https://github.com/eirvandelden/herdr-space-finder` and the folder in a scratch clone); when it fails, the coordinator stops, reports and waits for Etienne. Delivery verification needs herdr-app installed, so `herdr-app check` runs.
- There is no pin. A fresh clone checks out the mod's default branch; an existing clone runs `git pull --ff-only` on the branch it has checked out.
- Approved permissions: adding the `space-finder` entry to `HERDR_APP_MODS` (Etienne asked for it). No gems, packages, system tools, migrations or deploy files.
- Never run stow (rule 12). The keys change reaches `~/.config/herdr-app/keys.json` only through the stowed main checkout after merge.
- One bad binding in `keys.json` drops every binding in the window.

## In scope

- `packages.conf`: add `space-finder=eirvandelden/herdr-space-finder:mods/space-finder` to `HERDR_APP_MODS`.
- `keys.json`: `; space` becomes `mod.open:space-finder`.
- `test/herdr_app_keys_test.rb`: the leader map and the terminal test name the space finder.
- `test/herdr_app_mods_install_test.rb`: a test that `packages.conf` lists the space finder entry, and a second upstream fixture, because the tests run the real task over every `packages.conf` entry.
- `herdr-app-cores.md`: `; space` opens the space finder; `cmd-p` and `ctrl-shift-k` open the picker.
- `GLOSSARY.md`: the term **Space finder**.

## Out of scope

- The mod itself: its code, tests, repository setup and release live in `eirvandelden/herdr-space-finder`.
- `cmd-p` and `ctrl-shift-k`: they stay on the shipped picker.
- The `layout:right` section and `space-folders`.
- Pinning the mod to a tag.

## Acceptance criteria

- On a machine that runs the mod install task, `~/.config/herdr-app/mods/space-finder` links into `~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder/mods/space-finder`, and `herdr-app check` passes on it.
- Pressing `; space` in a herdr-app window, also inside a terminal, opens the space finder.
- Pressing `cmd-p`, or `ctrl-shift-k` on Linux, still opens the shipped picker.

## Decisions

- Build the space finder as its own repository, `eirvandelden/herdr-space-finder`, and release it as a separate mod; this change only installs and binds it — so it can be released as a separate mod.
- Plan the mod repository first, the dotfiles side after — the dotfiles change cannot work before the mod exists.
- The entry links `mods/space-finder` — the same layout as herdr-space-folders, which the install task and its prior art already expect.
- `; space` opens the space finder; the shipped picker keeps `cmd-p` and `ctrl-shift-k` — shipped mods are overwritten on update (from the brainstorm).
- Deliver autonomously — a small config change; Etienne only needs to see the PR.
- No Codex review — a two-line config change gains little from a second reviewer.

## Open questions

None.

## Design

### Domain terms

- **Space finder** (new) — the herdr-app popup of the `space-finder` mod from `eirvandelden/herdr-space-finder`, which `; space` opens: tabs grouped under their spaces, change spaces nested under their checkout's space, filtered by status keys and fuzzy search. Avoid: picker, which names the shipped mod.
- **Leader**, **Space**, **Change space**, **App space** — as in `GLOSSARY.md`.

### Diagrams

Not affected: two config lines; no objects change.

### Signatures

Not affected: no Ruby or JavaScript code changes; only tests change.

Not checked: no new signatures.

### Complexity

Not affected: one more clone and link at install time.

### Invariants

- Every `HERDR_APP_MODS` entry names a folder that exists in its clone, enforced by `install_herdr_app_mods` (it dies otherwise); that the folder holds a loadable mod is enforced by `herdr-app check`, when herdr-app is installed.
- `; space` has no `terminal` override, so it works inside terminals, enforced by the keys test.

### Alternatives

- Bind the finder to `cmd-p` as well: rejected, the picker keeps `cmd-p` and `ctrl-shift-k` (Decisions).
- Track the mod as a stowed folder in this repository: rejected, it would not be releasable as a separate mod (Decisions).

No architect agents ran: the change is two config lines with no object design.

## Design decisions

None beyond `## Decisions`.

## Integration points

- `install_herdr_app_mods` in `install/utils.sh`, which clones `https://github.com/eirvandelden/herdr-space-finder` into `~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder` and links the folder.
- herdr-app's `mod.open` command and its loader (`herdr-app check`).

## Files that change

- `packages.conf` — the new `HERDR_APP_MODS` entry.
- `herdr-app/.config/herdr-app/keys.json` — `; space` binding.
- `test/herdr_app_keys_test.rb` — `LEADER_MAP["; space"]`, and `test_space_opens_the_picker_in_a_terminal` becomes `test_space_opens_the_space_finder_in_a_terminal`.
- `test/herdr_app_mods_install_test.rb` — `test_packages_conf_lists_space_finder`; `make_upstream` also builds a bare `eirvandelden/herdr-space-finder` with `mods/space-finder/mod.json`; `test_the_task_clones_and_links_a_missing_mod` asserts both links and both `herdr-app check` calls in the stub log.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` — the `; space` sentences.
- `GLOSSARY.md` — **Space finder**.

## Order of work

1. Check that the mod repository is public and its default branch holds `mods/space-finder/mod.json`; stop and report when it does not.
2. Change the keys test and the mods install test (new test, second fixture, both links and checks); run them and watch them fail on the old config.
3. Change `keys.json` and `packages.conf`; run both tests green.
4. Update `herdr-app-cores.md` and `GLOSSARY.md`.
5. Run `bin/test` and the lefthook linters.
6. Run the install task against scratch folders, with `HERDR_APP_MODS_GIT_BASE` unset, and record the link and the `herdr-app check` result as evidence. Record as a limitation that the live `; space` press is checked by Etienne after merge, because `keys.json` reaches the window only through the stowed main checkout.

## Risks

- The mod is not released when this merges: `install.sh` fails on every machine. The constraint and step 1 guard it.
- A breaking change on the mod's default branch reaches every machine at the next install, because there is no pin.
- A typo in `keys.json` drops every binding; the keys test and `herdr-app status` catch it.

## Proof

- The install task links the space finder and `herdr-app check` passes → check: `env -u HERDR_APP_MODS_GIT_BASE HERDR_APP_MODS_DIR=<scratch>/mods HERDR_APP_HOME=<scratch>/home install/tasks/55_install_herdr_app_mods.sh` (the task itself runs `herdr-app check` on each link), then `readlink <scratch>/home/mods/space-finder` and `herdr-app check <scratch>/home/mods/space-finder`, both with explicit scratch paths.
- `packages.conf` lists the entry → `test/herdr_app_mods_install_test.rb` `test_packages_conf_lists_space_finder`.
- `; space` opens the space finder, also in a terminal → `test/herdr_app_keys_test.rb` `test_the_leader_map_binds_every_row`, `test_space_opens_the_space_finder_in_a_terminal` (the binding), plus check: after merge, Etienne presses `; space` in a window and in a terminal; `$HERDR_APP_HOME/keys.error` does not exist and `herdr-app status` names no keys error.
- `cmd-p` and `ctrl-shift-k` still open the picker → `test/herdr_app_keys_test.rb` `test_the_cmd_defaults_stay` (`cmd-p`), `test_every_action_is_reachable_without_cmd` (`ctrl-shift-k`).
- Invariant: `; space` has no terminal override, enforced by `keys.json` → `test/herdr_app_keys_test.rb` `test_space_opens_the_space_finder_in_a_terminal`.

Per changed file, the unit tests expected:

- `test/herdr_app_keys_test.rb`: `test_space_opens_the_space_finder_in_a_terminal`.
- `test/herdr_app_mods_install_test.rb`: `test_packages_conf_lists_space_finder`; `test_the_task_clones_and_links_a_missing_mod` covers both mods.

Test setup: a second bare upstream fixture in `herdr_app_mods_install_test.rb`; the install check uses scratch folders.

---
Domain skills applied: glossary, dotfiles-maintenance.

## Critique

### Round 1 (codex gpt-6.1-sol)

- The installer tests run every `packages.conf` entry but build only the `space-folders` fixture, and pin the stub log to one check → fixed (a second bare fixture, both links and both checks asserted, named in Files that change and Proof)
- The key tests check JSON only and do not prove the popup opens; an isolated herdr-app check was proposed → fixed (the live press is a check Etienne runs after merge, recorded as a limitation, because keys reach the window only through the stowed main checkout; a sandbox window is not worth it for one binding)
- The scratch verification inherits `HERDR_APP_MODS_GIT_BASE`, and its environment does not reach the later `herdr-app check` → fixed (`env -u HERDR_APP_MODS_GIT_BASE` and explicit scratch paths on every command)
- The installer only checks that the folder exists, not `mod.json`, and skips the loader check without herdr-app → fixed (constraint and invariant describe both cases; delivery verification needs herdr-app)
- Updates follow the checked-out branch through `git pull --ff-only`, not always the default branch → fixed (constraint states fresh clone versus existing clone)
