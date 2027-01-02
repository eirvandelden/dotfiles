# Delivery account: bump-herdr-space-finder-to-0-11-1

## Behaviour delivered

The install task pins herdr-space-finder at tag 0.11.1 instead of 0.10.0. `packages.conf` line 151 and the guard assertion in `test/herdr_app_mods_install_test.rb` line 116 both name 0.11.1. No other entry changed.

## Evidence

- `git ls-remote --exit-code --tags https://github.com/eirvandelden/herdr-space-finder refs/tags/0.11.1` exits 0.
- `gh api 'repos/eirvandelden/herdr-space-finder/contents/mods/space-finder/mod.json?ref=0.11.1'` finds the mod folder at the tag.
- Red then green: `test_packages_conf_lists_space_finder` failed with the assertion at 0.11.1 and the pin at 0.10.0, then passed after the pin moved.

## Check results

- tests/targeted: `bin/test test/herdr_app_mods_install_test.rb`: 35 runs, 0 failures (on `f15b5abb`).
- tests/full-suite: `env -u FPATH bin/test -j 2`: 131 files, 0 failed (on `0a3aa9bf`).
- lint/lefthook: `lefthook run pre-commit --all-files`: passed (on `f15b5abb`).
- No Brakeman or Bundler Audit: the repository has no Rails app.

## Review outcome

- Plan critique, round 1 (fresh Claude Opus): 2 findings, both fixed (an exact tag check and a mod folder check).
- Code review, round 1 (reviewer agent, Opus): no findings.

## Limitations

- No install run or herdr-app restart was done. The 0.11.1 mod loads after both, on each machine.
