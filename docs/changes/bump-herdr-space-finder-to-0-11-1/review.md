# Review: Bump herdr-space-finder to 0.11.1

## Round 1 (2026-12-29, claude-opus-5-5)

Base: `origin/main` (fetched). Head: `f15b5abb`. Uncommitted changes: none. Criteria: no `REVIEW.md` or `REVIEW.local.md` exists at the repository root, so the passes use the playbook and `plan.md`.

### Checks run

- `git ls-remote --exit-code --tags https://github.com/eirvandelden/herdr-space-finder refs/tags/0.11.1` → exit 0 (`d9e2e6ea`).
- `gh api 'repos/eirvandelden/herdr-space-finder/contents/mods/space-finder/mod.json?ref=0.11.1'` → present. The only difference from 0.10.0 is `overlay.width` 640 → 800, as the 0.11.0 changelog says.
- Upstream changelog for 0.11.0 and 0.11.1: no Upgrading steps, no moved mod folder, no new setting.
- `grep 0.10.0 packages.conf test/herdr_app_mods_install_test.rb` → no match.
- `bin/test test/herdr_app_mods_install_test.rb` → 35 runs, 155 assertions, 0 failures, 0 errors, 0 skips.

### Bugs

None. The pin `space-finder=eirvandelden/herdr-space-finder@0.11.1:mods/space-finder` names a tag and a folder that exist upstream. herdr-space-finder appears only in `HERDR_APP_MODS`, so `herdr_app_pins_agree` still holds.

### Security

None. The entry stays pinned to an immutable `X.Y.Z` tag, not the bare major tag that upstream moves. The diff adds no secret, command or dependency.

### Compliance

None. The diff touches only the two lines that `plan.md` In scope names. The commit message matches the Order of work. The `FINDER_PIN` fixtures stay untouched, as Out of scope says.

### Design

None. A version string in one config entry; no structure changes.

### Findings

No open findings.
