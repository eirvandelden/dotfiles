# Delivery: bump-herdr-space-finder-0-8-0

## Behaviour delivered

`packages.conf` pins the space-finder mod to `eirvandelden/herdr-space-finder@0.8.0` (was `@0.5.1`). `test_packages_conf_lists_space_finder` expects the new Pin. Install task 55 puts the clone exactly at tag `0.8.0`.

## Evidence

- Task 55 (`install/tasks/55_install_herdr_app_mods.sh`) exits 0; every `herdr-app check` passes; `git describe --tags --exact-match` on the clone prints `0.8.0`.

## Check results

- `test_packages_conf_lists_space_finder`: red before the Pin change, green after.
- Full suite: `bin/test -j 2`, 131 files, 0 failed.
- RuboCop on `test/herdr_app_mods_install_test.rb`: no offenses.

## Review outcome

Plan critique (fresh Claude): three findings, all fixed in the plan. Code review (Claude reviewer, round 1 at `83af6e55`): no findings. Codex did not run (`Codex: no`).

## Limitations

- The 0.6.0 opening filter and the 0.8.0 weak-match hiding stay unchecked until Etienne restarts herdr-app and presses `f13 space` with a blocked tab and with a done tab.
- Three local full-suite runs at the default job count failed on different timing tests under a load average of about 34 (`rv_ci_fallback_test.rb` from a stale zsh `FPATH`, `worktree_sweep_test.rb` hang timeouts, `finish_retire_test.rb`). Each file passes alone. The recorded run used `-j 2`.
