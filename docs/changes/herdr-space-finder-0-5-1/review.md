# Review: herdr-space-finder-0-5-1

## Round 1 — 2026-12-18T14:31Z — 1115de8f

No findings.

- Bugs: none. Upstream tag `0.5.1` exists (peeled `1d53091e`), `mods/space-finder` exists at that tag, and only `main.js` changes in it since `0.4.0`. `bin/test test/herdr_app_mods_install_test.rb`: 31 runs, 0 failures. Rubocop: no offenses.
- Security: none. The pin stays on a tag, not a moving branch.
- Compliance: "packages.conf pins the space finder at 0.5.1" → `test_packages_conf_lists_space_finder` (`test/herdr_app_mods_install_test.rb:115`). "The clone sits detached at 0.5.1 and the link points into it" → check, not a test: the live clone `describe --tags` prints `0.5.1`, `symbolic-ref -q HEAD` exits 1, and the `space-finder` link ends in `eirvandelden/herdr-space-finder/mods/space-finder`. The `herdr-app check` part of that criterion is for `delivery-evidence`. No test was weakened, skipped or deleted; lines 149 and 191 follow the pin through `pins_for(FINDER)`.
- Design: none. No public method, call chain or query changes; no glossary `Avoid:` word in the diff.
