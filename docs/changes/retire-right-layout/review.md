# Review: retire-right-layout

## Round 1 — 2026-12-23T13:54Z — 724471e3

Checks run: `env -u FPATH bin/test -j 4` (131 files, 0 failed); `lefthook run pre-commit --all-files` (rubocop, shellcheck, shellcheck-zsh, yamllint, no-hardwrap and the rest: all passed). No `REVIEW.md` in the repository: default passes.

Bugs: none. `landscape.json` at herdr-portrait-layout bfe8ba7 declares `pane_gaps` (choice `4`), `sheet_margin` (choice `0`), the `sidebar` node and `traffic_lights`, so `settings.json` and the look-check steps name real options. `install_herdr_app_layouts` handles two entries from one repository as the plan says. Security: none; no secret, no work reference. Design: no production code changed; new test helpers carry inline RBS; no glossary `Avoid:` word.

Compliance:

- Fresh install links `portrait.json`, `landscape.json` and the three portrait mods, no right links → `test_the_task_clones_and_links_a_missing_mod`, `test_a_fresh_install_links_the_portrait_and_landscape_layouts`
- `packages.conf` lists exactly portrait and landscape → `test_packages_conf_defines_herdr_app_layouts`
- `f13 l` toggles → `test_f13_l_switches_portrait_to_landscape`, `test_f13_l_switches_landscape_to_portrait`
- No `layout:right`; space keys global stock → `test_every_layout_section_names_an_installed_layout` plus the whole-section asserts and the global-section tests
- `landscape` carries the right look → `settings.json` diff (configuration, no test needed)
- No dotfiles file names the retired layout → `rg --hidden` check: only the trash line in `herdr-app-cores.md`, the unrelated Stimulus key list and the two negative assertions in the install test
- Old links gone on this Mac → steps 9–10, after delivery; not in this diff
- Proof unit tests: `test_a_pinned_layout_checks_out_its_tag_detached`, `test_a_second_layout_run_changes_nothing`, `test_a_layout_runs_the_check_on_each_mod_link`, both refusal tests and `SHIPPED_LAYOUTS` all exist. No test weakened: the dropped `describe(LAYOUT)` assertion moved into the pinned-layout test; the two removed layout tests folded into the new fresh-install test, `golden-ratio` readlink kept.

- [ ] Nit: The step 5 `rg` check in the plan (and Proof's "No dotfiles file names the retired layout") skips hidden folders, so it never reads `agents/.agents/...`, where all three changed docs live; the check passes vacuously for the docs. Run it with `--hidden --glob '!.git/**'`. The docs are clean under that run, so the evidence holds; only the recorded command is wrong — `docs/changes/retire-right-layout/plan.md:147` → fixed (docs: search hidden folders in the retired-name check)
- [ ] Nit: `test_every_layout_section_names_an_installed_layout` only reads the string form `layout.switch:<name>`. The object form `{"command": "layout.switch", "args": {"name": ...}}`, which the plan's Risks name as the fallback, escapes the invariant — `test/herdr_app_keys_test.rb:296` → fixed (Check the object form of layout.switch targets too)

## Round 2 — 2026-12-23T14:18Z — e475d6d9

Checks run: `env -u FPATH bin/test -j 4` (131 files, 0 failed); `lefthook run pre-commit --all-files` (11 passed, 5 skipped with no matching files); the plan's step 5 `rg --hidden` check (only the trash line in `herdr-app-cores.md`, the unrelated Stimulus key list and the two negative assertions in the install test); `git diff origin/main...HEAD | grep -iE 'nedap|caren'` (no match). The branch sits on the current `origin/main` (a20571f5). No `REVIEW.md` in the repository: default passes.

Both round 1 nits hold. `layout_switch_target` reads the string form and the object form `{"command": "layout.switch", "args": {"name": ...}}`; `Hash#dig` returns nil for a missing `args`, so `filter_map` drops it and the test cannot raise. Its inline RBS is `(untyped) -> String?`. The step 5 command in `plan.md` now carries `--hidden --glob '!.git/**'`, and that run passes.

Bugs: none. Security: none. Compliance: unchanged from round 1; every Proof item still maps to an existing test or check, and steps 9–10 stay after delivery. Design: no production code changed; the new helper is one guard and one expression.

No findings.
