# Review: herdr-issues-mod

## Round 1 — 2026-12-02T10:35:02Z — 9a79e9e6

Passes: Bugs, Security, Compliance, Design (repository has no `REVIEW.md`; reviewer defaults). Tests: `bin/test` on the four herdr-app test files, 30 runs green, 0 skips (the pin test ran against the shipped tabs mod). Rubocop clean on the three touched test files; lefthook pre-commit clean on the changed files.

Compliance:

- Task 55 links the issues mod and `herdr-app check` accepts it → `test_packages_conf_lists_issues`, plus the installer success test (a link and a `check` call per mod); the live run is a Proof check, not a test.
- Files, Changes and Issues buttons; Issues opens and closes the panel → `test_the_cloned_tabs_mod_offers_the_issues_panel_button` (static); the click stays a recorded limitation.
- A stored `issues` panel choice is accepted by the restore → covered by the `enabled` hand edit in `test_the_cloned_tabs_mod_differs_from_tabs_only_in_the_hand_edits`; behaviour is a sandbox check.
- `; i` selects the Issues view → `test_the_leader_map_binds_every_row` with `"; i"` in `LEADER_MAP`.
- Without an `issues` block only Files and Changes show → the `find(root, "issues")` gate in the pinned hand edit; behaviour is a sandbox check.
- Every test named in `## Proof` exists. No test was weakened, skipped or deleted: the pin test was renamed and now checks every anchor instead of one.
- Upstream icon `issue` exists in `jankeesvw/herdr-issues` `mods/issues/icons.js`, so `data/issues/icons/issue.svg` resolves after the mod's first run.

Security: the new third-party mod auto-updates by fast-forward on each task 55 run and runs `gh` with Etienne's token. This is the accepted `space-folders` pattern and a recorded risk in `plan.md`; no finding.

Design: no new public Ruby method needs a signature; no Law of Demeter chain, no query loop, no glossary `Avoid:` word in the diff.

- [ ] Nit: `make_upstream_for` names the space-folders work directory `upstream_work` through a `mod == "space-folders"` special case only because `push_upstream` hardcodes that path; the coupling is hidden. Name each work directory `upstream_work_<mod>` and let `push_upstream` take the mod, or comment the special case — `test/herdr_app_mods_install_test.rb:154` → fixed (Name each mod's upstream work folder after the mod in the installer test)

## Round 2 — 2026-12-02T10:42:33Z — 5d485347

Passes: Bugs, Security, Compliance, Design (repository has no `REVIEW.md`; reviewer defaults). Branch contains current `origin/main` (`7879dd46`). Tests: full `bin/test`, 140 files, 97 runs, 0 failures, 0 skips. Rubocop clean on the three touched test files. `lefthook run pre-commit` on the branch's files is clean; `--all-files` fails only on stylelint, because `npx` cannot fetch `stylelint` in this worktree without `node_modules`; the branch touches no CSS.

Compliance: unchanged since round 1; every `## Proof` test exists and passes.

Bugs: the round 1 fix holds. `push_upstream` takes the mod from `mods/<mod>/` in its path; both callers pass `mods/space-folders/...`, which resolves to `upstream_work_space-folders`, the folder `make_upstream_for` creates. The fetch and fast-forward tests pass.

Security: no change since round 1; no finding.

Design: no finding. `UPSTREAMS` repeats the `HERDR_APP_MODS` repositories, but a new entry in `packages.conf` fails the success test loudly, so the duplicate cannot drift silently.

No open findings.
