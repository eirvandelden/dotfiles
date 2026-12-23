# Delivery: bump-herdr-space-finder-0-8-0

## Behaviour delivered

`packages.conf` pins the space-finder mod to `eirvandelden/herdr-space-finder@0.10.0` (was `@0.5.1` on main). `test_packages_conf_lists_space_finder` expects the new Pin. Install task 55 puts the clone on tag `0.10.0`. The branch first moved to 0.8.0; Etienne asked for 0.10.0 after it was released while PR #345 was open.

## Evidence

- Task 55 (`install/tasks/55_install_herdr_app_mods.sh`) exits 0; every `herdr-app check` passes.
- The clone is detached at `0fb14e95`; `git tag --points-at HEAD` lists `0.10.0` (and the moving tag `0` on the same commit).

## Check results

- `test_packages_conf_lists_space_finder`: red before the Pin change, green after.
- Full suite: `bin/test`, 131 files, 0 failed, at `d9c54304`.
- RuboCop on `test/herdr_app_mods_install_test.rb`: no offenses.

## Review outcome

Plan critique (fresh Claude): round 1, three findings; round 2 (0.10.0), five findings; all fixed in the plan. Code review (Claude reviewer): round 1 at the 0.8.0 head and round 2 at `d9c54304`, no findings. Codex did not run (`Codex: no`).

## Limitations

- The 0.6.0 opening filter, the 0.8.0 weak-match hiding and the 0.10.0 log stay unchecked until Etienne restarts herdr-app, presses `f13 space` with a blocked tab and with a done tab, and finds `~/.config/herdr-app/space-finder.log` absent or free of errors.
- Upstream 0.9.0 added a moving tag `0`. `herdr_app_mod_pin` fetches tags without `--force`, so a later Pin bump can fail once upstream moves `0`. The fix belongs on a separate branch.
