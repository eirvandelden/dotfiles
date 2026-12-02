# Review: space-finder-mod

## Round 1 — 2026-12-02T21:28Z — e8223c61

No `REVIEW.md` at the repository root; the default passes ran (Bugs, Security, Compliance, Design). `bin/test`: 129 files, 97 runs, 0 failures. Rubocop on both changed tests: no offenses. `keys.json` parses. `eirvandelden/herdr-space-finder` is public and its default branch holds `mods/space-finder/mod.json` (checked in a scratch clone).

Bugs: none found. Security: none found; the clone URL is a fixed github.com repository from `packages.conf`.

Compliance:

- The install task links the space finder and `herdr-app check` passes → `test/herdr_app_mods_install_test.rb` `test_the_task_clones_and_links_a_missing_mod` (both links, both check calls); the live install run is delivery evidence.
- `; space` opens the space finder, also in a terminal → `test_the_leader_map_binds_every_row`, `test_space_opens_the_space_finder_in_a_terminal`; the live press is a recorded limitation for Etienne after merge.
- `cmd-p` and `ctrl-shift-k` still open the picker → `test_the_cmd_defaults_stay`, `test_every_action_is_reachable_without_cmd`.
- Every test named in `## Proof` exists. No test was weakened, skipped or deleted; the stub-log assertion now checks two calls instead of one.
- The diff touches exactly the six files `## Files that change` names.

Design: no production code; the new test helpers are private. "picker" appears only for the shipped mod, as the glossary intends.

- [ ] Nit: no test ties a `mod.open:<name>` argument to a mod that exists. `known_string_action?` checks `<mod>.<command>` actions against shipped and stowed mods, but `mod.open:space-finder` passes on any name, and the leader map only pins the string. A rename of the `HERDR_APP_MODS` entry without `keys.json` stays green and silently breaks `; space`. A test that every `mod.open:` name is a shipped mod, a stowed mod or a `HERDR_APP_MODS` name closes it — `test/herdr_app_keys_test.rb:368` → fixed (Check that every mod.open binding names a known mod)

## Round 2 — 2026-12-02T21:45Z — 36099115

No `REVIEW.md` at the repository root; the default passes ran (Bugs, Security, Compliance, Design). `bin/test`: 129 files, 0 failed. `ruby test/herdr_app_keys_test.rb`: 11 runs, 0 failures. Rubocop on both changed tests: no offenses. No uncommitted changes besides this file.

Round 1's nit is fixed: `test_every_opened_mod_exists` (`test/herdr_app_keys_test.rb:279`) collects every `mod.open:<name>` string action and fails when a name is neither shipped, stowed nor a `HERDR_APP_MODS` name. A rename of the `space-finder` entry in `packages.conf` without `keys.json` now turns it red. Today's names (`picker`, `agents-done`, `agents-blocked`, `space-finder`) all resolve.

Bugs: none found. The hash-form actions in `keys.json` (`pane.split`, `tab.new`) carry no `mod.open`, so the `grep(String)` filter misses nothing today.

Security: none found. `installed_mods` sources the tracked `packages.conf` with a fixed bash command, as `bash_array` in the mods install test already does.

Compliance: the new test sits in a file `## Files that change` already names; the plan's acceptance criteria and Proof mapping from round 1 still hold. No test was weakened, skipped or deleted.

Design: `installed_mods` is private, documented and has an inline RBS signature. It repeats the bash-sourcing idea of `bash_array` in a second test file; two small helpers in two test classes do not earn a shared module.

No open findings.
