# Review: landscape uses the space-folders layout

## Round 1 — 2027-01-02T10:44Z — 8d031aac

Checks: full suite `env -u FPATH bin/test` green (131 files, 0 failed); rubocop on the 3 touched tests clean; `shellcheck -x -S warning` on `install/utils.sh` and task 55 clean; no-hardwrap markdownlint on the touched markdown clean.

Compliance: fresh install → `test_a_fresh_install_links_the_portrait_and_landscape_layouts`; old link re-pointed → `test_a_layout_entry_with_a_file_repoints_an_old_link`; missing file → `test_a_layout_entry_with_a_missing_file_fails`; empty or slashed file → `test_a_layout_entry_with_a_bad_file_fails`; landscape keys → `test_landscape_steps_spaces_in_folder_order_and_switches_to_portrait`; pin check on `:<file>` → `test_a_pinned_layout_entry_with_a_file_clashes_with_an_unpinned_mod` and `test_an_unpinned_layout_entry_with_a_file_agrees_with_an_unpinned_mod`; sandbox switch → manual check, no test expected. Every Proof test exists. The changed count expectations (portrait mods once, space-folders twice) follow the plan's Critique and do not weaken a test. No Important finding.

- [ ] Nit: The new usage comment line is 163 characters, over the ~120 limit, and leaves "The" dangling before the next line; rewrap it into two comment lines — `install/utils.sh:818` → fixed (docs(install): rewrap the install_herdr_app_layouts usage comment)
- [ ] Nit: Sandbox step 1 reads "`mods/` from the portrait repository, its `mods/space-folders`", so "its" points at the portrait repository; `mods/space-folders` comes from `jankeesvw/herdr-space-folders` — `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-look.md:29` → fixed (docs(herdr-app): name where each sandbox file comes from)

## Round 2 — 2027-01-02T10:49Z — c05333f1

Checks: `env -u FPATH bin/test` on the three touched test files green (41 runs, 0 failures); `shellcheck -x -S warning` on `install/utils.sh` and task 55 clean; rubocop on the 3 touched tests clean. Since round 1 only comments and markdown changed (the usage-comment rewrap and sandbox step 1), so round 1's full-suite run still covers the code.

Bugs: `install_herdr_app_layouts` splits `:<file>` before `@X.Y.Z`, so `<name>=<owner>/<repo>@X.Y.Z:<file>` yields the right tag and file; an empty, slashed or colon-holding file dies with the format message; the link check runs before the clone sync; `herdr_app_pins_agree` already cut at the first `:`, so a `:<file>` layout entry reads as its repository. The real clone of `jankeesvw/herdr-space-folders` holds only `layouts/main-folders.json` and `mods/space-folders`, and its `keys.json` names the same `space-folders.next`/`prev` commands.

Security: `<file>` cannot hold `/`, so the link cannot leave the clone's `layouts/` folder. No secrets, no new input paths.

Compliance: every acceptance criterion has its Proof test (as in round 1); the settings block equals the `main` block; the round-1 nits are fixed in the two doc commits. Design: no Ruby method added; no glossary `Avoid:` word in new text (the `snapshot`, `upstream_work` and "seeds" hits are unchanged context).

Nothing found.
