# Review: bump-herdr-space-finder-0-8-0

## Round 1 — 2026-12-21 — 83af6e55

Base: origin/main. No `REVIEW.md` or `REVIEW.local.md` at the repository root; the passes follow `agents/.agents/skills/new-repo-setup/references/REVIEW.md`.

- Bugs: none. The Pin `@0.8.0` matches the tag `0.8.0` on `eirvandelden/herdr-space-finder` (`git ls-remote` shows it). The local clone sits exactly at `0.8.0` (`describe --tags --exact-match`).
- Security: none. One version string changes; no secrets, no new input.
- Compliance: none. The diff changes exactly the two files `plan.md` names, in the planned order (test commit first, then the Pin). `test_packages_conf_lists_space_finder` passes (1 run, 2 assertions, 0 failures). No test is weakened, skipped or deleted. No other tracked file names the old `0.5.1` Pin.
- Design: none. No Ruby methods or objects change.

No findings.

## Round 2 — 2026-12-23 — d9c54304

Base: origin/main. No `REVIEW.md` or `REVIEW.local.md` at the repository root; the passes follow `agents/.agents/skills/new-repo-setup/references/REVIEW.md`. The round covers the 0.10.0 commits on top of the 0.8.0 round.

- Bugs: none. The Pin `@0.10.0` matches the lightweight tag `0.10.0` on `eirvandelden/herdr-space-finder` (`git ls-remote`, commit `0fb14e95`). The moving tag `0` sits on the same commit; the plan's Risks already names the unforced tag fetch as a separate branch. The local clone is detached at `0fb14e95`, and `tag --points-at HEAD` lists `0.10.0`.
- Security: none. One version string changes; no secrets, no new input.
- Compliance: none. The diff against main changes exactly the two files `plan.md` names. The test commit `91288938` asserts `@0.10.0` while `packages.conf` still holds `@0.8.0`, so it is red before the Pin commit `d9c54304`. `bin/test test/herdr_app_mods_install_test.rb`: 35 runs, 153 assertions, 0 failures. No test is weakened, skipped or deleted. No tracked file outside `docs/changes` names `@0.5.1` or `@0.8.0`. `deliver.md` still describes 0.8.0; plan step 7 rewrites it after this review, so it is not a finding.
- Design: none. No Ruby methods or objects change.

No findings.
