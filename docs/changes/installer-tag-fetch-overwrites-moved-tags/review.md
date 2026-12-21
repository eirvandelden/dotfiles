# Review: installer-tag-fetch-overwrites-moved-tags

## Round 1 — 2026-12-21T11:37:52Z — 91f09eec

The repository has no `REVIEW.md` or `REVIEW.local.md`, so this round uses the reviewer's default passes: Bugs, Security, Compliance and Design.

Checks run: `ruby -Itest test/herdr_app_mods_install_test.rb` gives 34 runs, 0 failures. `rubocop` on the test file gives no offenses. `shellcheck -x -S warning install/utils.sh` is clean. The three new tests fail on the tree at `4e968bb6` (tests without the fix) for the reasons the plan names: exit 1 on the pin bump, empty stderr, and "Set the pin back to 0".

Compliance: every acceptance criterion has a test. Pin bump past a moved `0` → `test_a_pin_bump_overwrites_a_moved_major_tag`. Failed check after that bump → `test_a_failed_check_after_a_pin_bump_past_a_moved_major_tag_names_the_previous_release`. Failed check after leaving the release that shares `0` → `test_a_failed_check_after_leaving_the_major_tags_release_names_the_release`. No fetch at the pinned tag → `test_a_pinned_mod_at_its_tag_does_not_fetch` (unchanged). Existing failed-check reports → the six `test_a_failed_check_*` tests (unchanged). No existing test line was removed or weakened.

Bugs, Security and Design: no Important finding. The diff matches the plan's Design: one `--force` on the fetch, one quoted `--match '*.*'` on the `describe`, the usage comment, two private helpers and the glossary entry. No word from the glossary's `Avoid:` lists appears in the diff.

- [ ] Nit: Commit `835ef8ca` holds two logical changes, the forced tag fetch in `herdr_app_mod_pin` and the `--match '*.*'` on the `describe` in `herdr_app_mod_was`, but its subject names only the fetch, so the `describe` change is hard to find in the history (playbook rule 18) — `install/utils.sh:697` → fixed (Name only release tags in the rollback advice of a pinned mod)
- [ ] Nit: The new usage comment of `herdr_app_mod_was` is 154 characters, over the playbook's ~120 character line target; the old one was under it — `install/utils.sh:692` → fixed (Name only release tags in the rollback advice of a pinned mod)

## Round 2 — 2026-12-21T13:24:02Z — 2dfe4b9f

The repository has no `REVIEW.md` or `REVIEW.local.md`, so this round uses the default passes: Bugs, Security, Compliance and Design. The branch is current with `origin/main` (`15a6d8aa`), and the working tree holds only this report.

Checks run: `ruby -Itest test/herdr_app_mods_install_test.rb` gives 34 runs, 147 assertions, 0 failures. `rubocop -c rubocop/.rubocop.yml` on the test file gives no offenses. `shellcheck -x -S warning install/utils.sh` is clean. Every added line in `install/utils.sh` is under 120 characters.

Round 1 nits: both hold. Commit `835ef8ca` is now two commits, `8fda79ef` (the forced tag fetch) and `4daf3368` (`--match '*.*'` on the `describe`). The usage comment of `herdr_app_mod_was` is split over two lines of 110 and 71 characters.

Compliance: every acceptance criterion has its Proof test, and the diff touches only the files the plan names. Bugs, Security and Design: no finding. The default fetch refspec already forces branch refs, so `--force` changes only tag updates, as the Risks section accepts. The quoted `'*.*'` never expands, and a commit with only a major tag falls back to the short commit.

No open finding.
