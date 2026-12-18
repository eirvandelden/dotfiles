# Delivery account: herdr-space-finder-0-5-1

## Behaviour delivered

The dotfiles pin the herdr-app space finder at `0.5.1` instead of `0.4.0`. After a herdr-app restart the finder shows the space-folders mod's folder headers, matches folder names in a search, colors spaces by folder, and shows the tab bar label on tab rows. Upstream signed tags `0.5.0` and `0.5.1` and their GitHub Releases were created on 2026-12-18 before this change.

## Evidence

- `install/tasks/55_install_herdr_app_mods.sh` from the worktree synced space-finder at `0.5.1`, and `herdr-app check` passed on every link.
- The clone at `~/.local/share/herdr-app-mods/eirvandelden/herdr-space-finder`: `git describe --tags` prints `0.5.1`; `git symbolic-ref -q HEAD` exits 1 (detached).
- `readlink ~/.config/herdr-app/mods/space-finder` ends in `eirvandelden/herdr-space-finder/mods/space-finder`.

## Check results

- `test_packages_conf_lists_space_finder` failed at `b1d17c3d` before the pin moved, then passed at `1115de8f`.
- `bin/test`: 0 failures at `1115de8f`.
- `rubocop` on `test/herdr_app_mods_install_test.rb`: no offenses.

## Review outcome

- Plan critique, round 1 (fresh Claude): one finding, fixed (the check also requires a detached HEAD).
- Code review, round 1 (Claude reviewer): no findings.

## Limitations

- The new finder loads only after Etienne restarts herdr-app from a plain terminal.
- The shared clone on this machine is already at `0.5.1`. If the PR closes, run the install task from main to return to `0.4.0`.
- The space-folders mod stays unpinned. An upstream change to its shared state could empty the folder view.
