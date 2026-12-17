# Delivery account: herdr-space-finder-0-4-0

Plan: `docs/changes/herdr-space-finder-0-4-0/plan.md` (accepted 2026-12-17, autonomous, Codex: no). Coordinator: herdr-app terminal t25z.

## Behaviour delivered

- `packages.conf` pins the herdr-app space finder at `0.4.0` (was `0.2.0`). The mod install task checks the clone out detached at that tag; the mod path `mods/space-finder` and the link are unchanged.
- After a herdr-app restart the finder shows search matches outside the filter below an `in other filters: N` divider (0.3.0), finds a tab by terminal id such as `t117` or `vps/t5`, and lists terminal ids on tab rows (0.4.0).

## Evidence

- Tests: full suite through `bin/test`, 119 files, 0 failed (`full-suite`).
- Lint: rubocop on the touched test file, clean (`rubocop`).
- Install task run (`install-task`): `./install/tasks/55_install_herdr_app_mods.sh` left `~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder` detached at `0.4.0`, `~/.config/herdr-app/mods/space-finder` points into it, and `herdr-app check` passed on the space-finder link.

## Review outcome

One round by the Claude `reviewer` agent: no findings. No Codex round, as the plan records `Codex: no`.

## Departures from the plan

- Two assertions in `test/herdr_app_mods_install_test.rb` (lines 149 and 191) compared the fixture clone with a literal `0.2.0`. The fixture tags every real pin on its main head, so they broke with the bump; they now assert `pins_for(FINDER).first`. The fixture tags and `FINDER_PIN` stay unchanged, as the plan's decision says. `plan.md` records the change.
- Commit signing failed during implement because the 1Password agent was locked; Etienne unlocked it and the coordinator committed the staged change.

## Limitations

- herdr-app was not restarted, so the new finder behaviour in the live app was not exercised. Etienne restarts herdr-app from a plain terminal to load it.
- The install task ran from the worktree, so the shared clone already sits at `0.4.0`. If the PR closes, rerun the task from the main checkout to roll back to `0.2.0`.
