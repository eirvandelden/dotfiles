# Review: space-per-change-with-folders

## Round 1 — 2026-12-01T18:22Z — cd97d77f

No REVIEW.md or REVIEW.local.md: the reviewer's default passes ran (Bugs, Security, Compliance, Design). Suite: `bin/test` green except `test/worktree_sweep_test.rb` under heavy load (`Process.kill` EPERM, a lock-wait timeout); that file passes alone (24 runs, 0 failures). rubocop, shellcheck (`-x -S warning`) green.

Compliance: every acceptance criterion has a test in the diff; every `## Proof` test exists except one name (Nit below). Removed tests were renamed or replaced for the changed behaviour; none was skipped or weakened. The real-app checks in `## Proof` are delivery evidence, not tests, and are not in this diff.

- [x] Nit: The sweep now keeps a worktree on any `worktree-pane close` failure, but the warning always blames the change space. With no change space, a refused coordinator lookup or an unreachable herdr-app also keeps the worktree, and the line says "its herdr-app space did not close". Say "pane close failed" or pass on the reason only — `git/.config/git/worktree-tools/lib/sweep.rb:93` → fixed (e9a86fa5: generic 'pane close failed' warning)
- [x] Nit: A failed `herdr-app check` dies after `git pull` updated the clone in place, so the link already points at the version that failed. The next herdr-app restart loads it. The message does not say so; name the rollback (`git -C <clone> reset --hard ORIG_HEAD`) or `ctrl-shift-l` in it — `install/utils.sh:721` → fixed (f7d82b5d, 7e7d4af3: message names the stale link, ORIG_HEAD rollback after a pull, ctrl-shift-l)
- [x] Nit: Proof names `test_worktree_create_opens_a_change_space_with_a_shell`; the test is `test_worktree_create_opens_a_change_space_with_a_shell_in_the_new_worktree`. Align the plan's Proof line or the test name — `test/worktree_pane_herdr_app_test.rb:51` → fixed (9d3771e8: Proof line uses the real test name)
- [x] Nit: The glossary lists "seed" under Avoid (for Original). The test names the upstream working copy `seed`; call it `upstream_work` or similar — `test/herdr_app_mods_install_test.rb:130` → fixed (7e7d4af3: renamed to upstream_work)
- [x] Nit: `space_anchors` repeats the row-end lookup of `anchors`, and `open_beside`, `open_in` and `open_made` repeat the same settle, focus and answer tail. One helper for each keeps the three open paths from drifting — `herdr-app/.local/share/herdr-app-pane/panes.rb:355` → fixed (980488a1: row_end and finish_open helpers)

## Round 2 — 2026-12-01T20:05Z — 9d3771e8

No REVIEW.md or REVIEW.local.md: the default passes ran (Bugs, Security, Compliance, Design). Suite: `bin/test` green (140 files, 0 failed). rubocop (15 files), shellcheck (`-x -S warning`) and the no-hardwrap markdownlint green; no YAML changed.

Round 1's five nits are fixed and hold: the sweep warning names a generic pane close failure; the failed-check message names the stale link, the `ORIG_HEAD` rollback after a pull (new test `test_a_failed_check_after_a_pull_names_the_rollback`) and `ctrl-shift-l`; the Proof line matches the test name; the test copy is `upstream_work`; `row_end` and `finish_open` serve every open path with unchanged behaviour.

Bugs: re-read `Panes#open`, `#close_at`, `#close_idle` and the new Window methods. A gone terminal answers not live (`Window#terminal` rescues Refusal), so a closed space does not read as a failed close. `worktree-pane`'s herdr and Rex backends exit 0 on close, so the sweep's new exit-status check keeps worktrees only on a herdr-app refusal. Security: the install task reads entries only from `packages.conf` and never replaces a foreign path at the link. Compliance and Design: no change since round 1.

No findings.
