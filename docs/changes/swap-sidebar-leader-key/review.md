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

## Round 3 — 2026-12-18T16:03:54Z — d1aa22b1

No `REVIEW.md` at the repository root: the reviewer's default passes apply. Suite: `bin/test` green on the branch (119 files, 0 failed). `keys.json` parses. Rubocop: no offenses on `test/herdr_app_keys_test.rb`. The untracked `herdr-app/.config/herdr-app/mods/` is not part of the change; leave it out of every commit.

`origin/main` moved since round 2. It now binds the herdr-app leader to F13, not `;` (216faa1f "Bind the herdr-app leader to F13", cc9c5a48, 9c5c0980 "Test that no binding keeps the old ; leader"). `git merge-tree origin/main HEAD` reports content conflicts in `keys.json` and `test/herdr_app_keys_test.rb`. On `origin/main` the sidebar toggle sits on `f13 shift-b`, and `f13 b` is unbound.

Bugs: see the first finding. Security: none, a key map change only.

Compliance (against the branch as it stands):

- "Pressing `;` then `b` collapses the sidebar, and a second press expands it." — `test_the_leader_map_binds_every_row`; live toggle stays a manual check after merge.
- "Pressing `;` then `shift-b` does nothing." — `test_the_freed_leader_keys_stay_unbound`.
- Both criteria name the `;` leader, which `origin/main` retired: see the second finding.

Design: no new public method, no call chain, no query. No glossary `Avoid:` word in the diff.

Findings:

- [ ] Important: The branch conflicts with `origin/main` in `keys.json` and `test/herdr_app_keys_test.rb`, and its `"; b"` binding is stale. `origin/main` moved the leader to F13, so the toggle there is `"f13 shift-b"`. A rebase that keeps `"; b"` fails `test_no_binding_in_any_section_starts_with_the_old_semicolon_leader` and leaves the sidebar on `f13 shift-b`. After the rebase, the binding is `"f13 b"`, the leader map row is `"f13 b" => "layout.toggle:sidebar"`, and the freed list holds `"f13 shift-b"`. — `herdr-app/.config/herdr-app/keys.json:114` → fixed (Move the herdr-app sidebar toggle to f13 b)
- [ ] Important: `plan.md` still names the retired `;` leader in Problem, Proposed outcome, In scope, Acceptance criteria, Design, Order of work and Proof. After the rebase no criterion can hold as written. Restate them for the F13 leader (`f13 b` toggles, `f13 shift-b` unbound) and record the rebase decision under Decisions. — `docs/changes/swap-sidebar-leader-key/plan.md:31` → fixed (docs: plan for swap-sidebar-leader-key)

## Round 4 — 2026-12-19T20:32:08Z — 944ff331

No `REVIEW.md` at the repository root: the reviewer's default passes apply. The branch sits on current `origin/main` (253f48b0), and `git merge-tree` reports no conflict. Suite: `bin/test` green (123 files, 0 failed). `keys.json` parses. Rubocop: no offenses on `test/herdr_app_keys_test.rb`. The untracked `herdr-app/.config/herdr-app/mods/` is not part of the change; leave it out of every commit. The local branch and `origin/swap-sidebar-leader-key` have diverged (9 and 7 commits) after the rebase, so a plain push is refused; the next push needs `--force-with-lease`.

Bugs: none. `f13 b` was unbound on `origin/main`, so the rename shadows nothing, and `test_no_key_is_both_a_binding_and_a_prefix` passes. `layout:right` binds neither chord. `cmd-b` stays on `layout.toggle:sidebar`. No other tracked file outside the change folder names `f13 shift-b`.

Security: none. A key map change only.

Compliance:

- "Pressing F13 then `b` collapses the sidebar, and a second press expands it." — `test_the_leader_map_binds_every_row` pins `f13 b` to `layout.toggle:sidebar`; the live toggle stays a manual check after merge (Order of work step 3).
- "Pressing F13 then `shift-b` does nothing." — `test_the_freed_leader_keys_stay_unbound`.
- Proof "JSON parses" — every test in the file parses `keys.json`. Proof "`f13 b` maps to `layout.toggle:sidebar` and `f13 shift-b` has no binding" — the two tests above. No test was weakened, skipped or deleted.
- Round 3 findings: both hold. The binding is `f13 b`, and `plan.md` names the F13 leader throughout, with the rebase recorded under Decisions.

Design: no new public method, no call chain, no query. No glossary `Avoid:` word in the diff.

Findings:

- [ ] Nit: Commit 83906f59 "Test that ; shift-b stays unbound in herdr-app" adds a freed list of `"; shift-b"` on a base whose leader is already F13, so at that commit the test passes trivially and guards nothing; cf0285c2 corrects it to `"f13 shift-b"`. The repository merges with merge commits only, so both commits land on `main` as they are. Fold cf0285c2 into 83906f59 as one commit, "Test that f13 shift-b stays unbound in herdr-app", before the `--force-with-lease` push the rebase needs anyway. — `test/herdr_app_keys_test.rb:267` → fixed (Test that f13 shift-b stays unbound in herdr-app)

## Round 5 — 2026-12-19T20:38:25Z — 2e0a4c76

No `REVIEW.md` at the repository root: the reviewer's default passes apply. The branch sits on current `origin/main`, and `origin/swap-sidebar-leader-key` matches HEAD. Suite: `bin/test` green (123 files, 0 failed). `keys.json` parses. Rubocop: no offenses on `test/herdr_app_keys_test.rb`. The untracked `herdr-app/.config/herdr-app/mods/` is not part of the change; leave it out of every commit.

Bugs: none. `f13 b` binds only `layout.toggle:sidebar`, and `cmd-b` keeps it too. No tracked file outside the change folder names `f13 shift-b` except the freed list.

Security: none. A key map change only.

Compliance:

- "Pressing F13 then `b` collapses the sidebar, and a second press expands it." — `test_the_leader_map_binds_every_row` pins `f13 b`; the live toggle stays a manual check after merge (Order of work step 3).
- "Pressing F13 then `shift-b` does nothing." — `test_the_freed_leader_keys_stay_unbound`.
- Round 4 nit holds: one commit, ac1124fa "Test that f13 shift-b stays unbound in herdr-app", adds the freed list on top of the rename, so it guards the key from the commit that adds it.

Design: no new public method, no call chain, no query. No glossary `Avoid:` word in the diff.

Findings: none.
