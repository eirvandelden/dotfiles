# Review: swap-sidebar-leader-key

## Round 1 — 2026-12-18T14:08:30Z — 36ea5e84

No `REVIEW.md` at the repository root: the reviewer's default passes apply. Suite: `bin/test` green (119 files, 0 failed). `keys.json` parses. Rubocop: no offenses on `test/herdr_app_keys_test.rb`.

Compliance:

- "Pressing `;` then `b` collapses the sidebar, and a second press expands it." — `test_the_leader_map_binds_every_row` pins `; b` to `layout.toggle:sidebar`; the live toggle is a manual check after merge (Order of work step 3).
- "Pressing `;` then `shift-b` does nothing." — missing.

Findings:

- [ ] Important: No test proves the acceptance criterion "`; shift-b` does nothing" or the Proof line "`; shift-b` has no binding". `test_the_retired_leader_keys_stay_unbound` lists `; a`, `; shift-a` and `; w`, but not `; shift-b`, so a binding that comes back on `; shift-b` passes the suite. — `test/herdr_app_keys_test.rb:255` → fixed (Test that ; shift-b stays unbound in herdr-app)
- [ ] Nit: The plan contradicts itself: Constraints says "Configuration only, so no tests", but Files that change lists `test/herdr_app_keys_test.rb`, and the branch edits it. — `docs/changes/swap-sidebar-leader-key/plan.md:19` → fixed (docs: plan for swap-sidebar-leader-key)

## Round 2 — 2026-12-18T14:32:15Z — 31599ee7

No `REVIEW.md` at the repository root: the reviewer's default passes apply. The branch sits on current `origin/main` (2633cf2e). Suite: `bin/test` green (119 files, 0 failed). `keys.json` parses. Rubocop: no offenses on `test/herdr_app_keys_test.rb`. No other file in the repository names `; shift-b`. The untracked `herdr-app/.config/herdr-app/mods/` (editor stubs `jsconfig.json` and `gpui-kit.d.ts`) is not part of the change; leave it out of every commit.

Bugs: none. `; b` was unbound on `origin/main`, so the rename shadows nothing, and `test_no_key_is_both_a_binding_and_a_prefix` passes. `cmd-b` stays on `layout.toggle:sidebar`.

Security: none. A key map change only.

Compliance:

- "Pressing `;` then `b` collapses the sidebar, and a second press expands it." — `test_the_leader_map_binds_every_row` pins `; b` to `layout.toggle:sidebar`; the live toggle stays a manual check after merge (Order of work step 3).
- "Pressing `;` then `shift-b` does nothing." — `test_the_freed_leader_keys_stay_unbound`.
- Proof "JSON parses" — every test in `test/herdr_app_keys_test.rb` parses the file. Proof "`; b` maps to `layout.toggle:sidebar` and `; shift-b` has no binding" — the two tests above. No existing test was weakened, skipped or deleted: the leader map row changed its key only.

Design: no new public method, no call chain, no query. No glossary `Avoid:` word in the diff.

Findings: none.
