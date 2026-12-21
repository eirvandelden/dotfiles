# Delivery account: installer-tag-fetch-overwrites-moved-tags

## Behaviour delivered

- Moving a pin to a new release now succeeds when upstream moved a tag the clone already holds, such as the bare major tag `0`. The one tag fetch in `herdr_app_mod_pin` (`install/utils.sh`) now overwrites moved local tags with upstream's.
- `herdr_app_mod_was` describes a detached HEAD with `--match '*.*'`, so it names only a release tag `X.Y.Z`. After a failed `herdr-app check`, the rollback advice names the release the clone left, never a major tag. A pin bump past a moved major tag reports the clone as moved, not "did not move".
- `GLOSSARY.md` has the agreed **Major tag** entry.

Commits: `4e968bb6` (three regression tests and the helpers `tag_major` and `release_and_move_major`), `8fda79ef` (the tag fetch), `4daf3368` (the `describe` match and its usage comment), `2dfe4b9f` (glossary).

## Evidence

- The three regression tests failed first for the reasons the plan names: the pin bump exited 1 with empty stderr, the advice said "did not move", and the advice said "Set the pin back to 0".
- Hand check in a scratch repository: a clone detached at `0.1.0` with major tag `0`; upstream released `0.99.0` and moved `0` to it. `herdr_app_mod_was` printed `0.1.0` before the bump, `herdr_app_mod_pin` to `0.99.0` returned 0, and HEAD, `0.99.0` and the local `0` all point at the new commit. The old fetch without the force flag exits 1 on the same setup.

## Check results

- `env -u FPATH bin/test`: 131 files, 0 failed. `test/herdr_app_mods_install_test.rb`: 34 runs, 0 failures.
- `rubocop test/herdr_app_mods_install_test.rb`: no offenses.
- `shellcheck -x -S warning install/utils.sh`: clean.
- No Brakeman or Bundler Audit: the repository has no Rails app.

## Review outcome

- Round 1 (Claude reviewer): no Important finding; two nits. Commit `835ef8ca` held two logical changes, and the new usage comment was 154 characters. Both were fixed: the commit is split in two, and the comment is now two lines under 120 characters.
- Round 2 (Claude reviewer): no open finding.
- Codex review: not enabled (plan records `Codex: no`).

## Limitations

- The tag fetch now also follows a release tag that upstream re-points, without a warning. This happens only on the fetch path, when a pin names a tag the clone lacks. The plan's Risks accept it.
- `bin/test` runs with `env -u FPATH`. The herdr-app core exports a stale zsh `FPATH`, which makes `test/rv_ci_fallback_test.rb` fail on `add-zsh-hook` stderr here. The cause is the environment, not this change. One recorded run failed under heavy parallel load, and three later runs passed.
- The hand check ran the two functions in a scratch repository, not `install.sh` task 55 against a real mod. No upstream publishes a major tag yet.
