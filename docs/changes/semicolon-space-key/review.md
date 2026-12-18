# Review: semicolon-space-key

## Round 1 — 2026-12-18T13:54Z — 9a2aed76

- [ ] Important: On Linux (SteamOS), herdr-app loses every leader shortcut unless the Model 100 is plugged in. No other keyboard there sends F13, `keyboard-remap` is macOS-only, and the `; ` sequences are gone. Space finder, the Files split, lazygit, issues and the agent and worktree categories have no other binding there. `keys.json` must work on Linux (header of `test/herdr_app_keys_test.rb`), and the doc still calls `f13` + arrow "the fallback" on Linux. The plan does not name Linux in scope or out of scope. Decide: accept the loss and record it in the plan, or give Linux a reachable leader — `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md:47` → fixed (Map Caps Lock to F13 on SteamOS)
- [ ] Important: No test proves the `;` leader is gone, although the Proof maps "`; ;` gone" to `test/herdr_app_keys_test.rb`. `test_the_leader_map_binds_every_row` compares only `section("global").slice(*LEADER_MAP.keys)`, so a leftover `"; ;"` or `"; t"` in `keys.json` passes every test, and it would hijack a typed `;` in terminals again. Add a test that refuses any key that starts with `; ` in every section — `test/herdr_app_keys_test.rb:241` → fixed (Test that no binding keeps the old ; leader)
- [ ] Nit: `vim.g.maplocalleader` stays `" "`, so Space still starts `<localleader>` sequences, against the acceptance criterion "Space no longer starts a leader sequence". No plugin here maps `<localleader>` today, so nothing breaks yet. Set it to `;` too, or to LazyVim's default `\`, or record why Space stays — `neovim/.config/nvim/lua/config/options.lua:51` → fixed (Move neovim's local leader to ; and drop an unused require)
- [ ] Nit: `require_relative "isolated_git"` is unused: the test runs no git — `test/keyboard_remap_test.rb:6` → dismissed: every test file in test/ requires isolated_git (121 of 121), the repository convention that keeps temporary-repository tests away from the global git setup
- [ ] Nit: `keyboard-remap` is in the cross-platform `STOW` list, so a Linux install links a `hidutil` script and `~/Library/LaunchAgents` into a home that cannot use them. Harmless, but the comment says "macOS" while the list does not restrict it — `packages.conf:321` → fixed (Map Caps Lock to F13 on SteamOS)

Checks: `bin/test` on `keyboard_remap_test.rb`, `herdr_app_keys_test.rb` and `stow_package_roots_test.rb` green (17 runs, 0 failures). `shellcheck -x -S warning` clean. `plutil -lint` OK. `keys.json` parses. The step 18 grep shows only false positives. flash.nvim skips `;` because it is the leader (`plugins/char.lua:103`). Live: the built-in keyboard has the Caps Lock → F13 mapping, and the LaunchAgent is loaded (15 s interval, last exit 0); the Jomaa was not connected. Not run: RuboCop segfaults in Ruby 4.0.10 (`rubocop-ast` lexer) on any file, also untouched ones, so this is the environment, not the branch. markdownlint: no `node_modules` in this worktree.

## Round 2 — 2026-12-18T14:57Z — e30659ec

- [ ] Nit: The hwdb install cannot recover from a half-failed run. `sudo install` copies the file first; if `systemd-hwdb update` or `udevadm trigger` then fails, `set -e` stops the task. The next run finds an identical file, logs "already installed" and never rebuilds the database, so Caps Lock stays Caps Lock until someone runs `systemd-hwdb update` by hand. Run `systemd-hwdb update` and the trigger whenever `/etc/udev/hwdb.bin` is older than the installed file, or on every run (both are cheap) — `install/tasks/52_configure_keyboard_remap.sh:36` → fixed (Rebuild the hwdb on every SteamOS keyboard remap run)
- [ ] Nit: `test_without_kwriteconfig6_the_task_warns` removes only the stubs, so the task still finds any real `kreadconfig6`/`kwriteconfig6` on the inherited `PATH`. On a KDE host, such as SteamOS, the platform this change targets, the task then writes `kxkbrc` and the test fails (no `XF86Tools` warning, `kxkbrc` exists). With `XDG_CONFIG_HOME` set, the real `kwriteconfig6` writes outside the scratch `$HOME`. Give the task a `PATH` that holds only the stub directory and the tools it needs, so the test does not depend on the host — `test/keyboard_remap_linux_test.rb:82` → fixed (Isolate the keyboard remap tests from the host PATH)

Bugs: nothing beyond the nits. The round 1 fixes hold: Caps Lock → F13 on SteamOS (hwdb, `fkeys:basic_13-24`, `run_task` line), the test that refuses any `; ` binding in every section, `maplocalleader` set to `;`, and the `STOW` comment for `keyboard-remap`.

Security: nothing found. The task writes to `/etc/udev/hwdb.d/` only through `sudo install -m 644` of a tracked file; `kxkbrc` keeps the options that were there.

Compliance: each Phase 3 and Linux Proof line has its test — `test/herdr_app_keys_test.rb` (F13 map, `test_no_binding_in_any_section_starts_with_the_old_semicolon_leader`), `test/keyboard_remap_test.rb` (Mac keyboards, no global mapping, LaunchAgent), and all eight named tests in `test/keyboard_remap_linux_test.rb`. Removed `test_semicolon_twice_types_one_semicolon` and the `; enter` assertion follow the plan (`; ;` goes); `test_the_leader_has_no_enter_binding` keeps the `enter` guard. No test was weakened or skipped. Manual checks (herdr-app F13 then `t`, `; t` in a terminal, neovim `; b d`, the Jomaa and the built-in keyboard) are for `delivery-evidence`; SteamOS checks are listed as not run before the PR, as planned.

Design: no new public Ruby method outside tests; no Law of Demeter or N+1 issue (no database); no glossary `Avoid:` word in the diff. The step 18 grep shows only false positives.

Checks: the five related test files green (`keyboard_remap_linux_test.rb`, `keyboard_remap_test.rb`, `herdr_app_keys_test.rb`, `stow_package_roots_test.rb`, `install_tasks_test.rb`). Full `bin/test`: 121 files, 1 failed (`finish_retire_test.rb`), which passes alone and touches nothing on this branch: a flaky test under parallel load. `shellcheck -x -S warning` clean, RuboCop clean on the changed Ruby files, yamllint clean, no-hardwrap markdownlint clean, `keys.json` parses.

## Round 3 — 2026-12-18T15:40Z — 6ad48677

Nothing found.

Bugs: the round 2 fixes hold. `install_hwdb` copies the file only when it differs and calls `rebuild_hwdb` on every SteamOS run, so a rebuild that failed after the copy is retried; `test_with_the_hwdb_file_already_installed_the_task_still_rebuilds_the_database` proves it (no `sudo install`, both rebuild calls). `run_task` now gives the task a `PATH` of only the stubs plus linked `bash`, `basename`, `cmp`, `dirname`, `install`, `mkdir` and `ruby`, so a real `kreadconfig6`/`kwriteconfig6` on a KDE host is never found. `00_common.sh` needs no other external tool: the suite passes with that `PATH`.

Security: nothing found. The rebuild runs only the two fixed `sudo` commands; no new input reaches them.

Compliance: the removed `refute_match(/hwdb update|trigger/, …)` in the "already" test follows the round 2 fix and is replaced by the new rebuild test, so no coverage was lost. `plan.md` step 282 reads "copies … only when it differs, then runs `systemd-hwdb update`"; the code now rebuilds on every run, as round 2 asked. The earlier acceptance-criteria mapping from round 2 still holds. No test was skipped or weakened.

Design: no new public Ruby method outside tests; no Law of Demeter or N+1 issue; no glossary `Avoid:` word in the new lines.

Checks: `keyboard_remap_linux_test.rb` (11 runs), `keyboard_remap_test.rb`, `herdr_app_keys_test.rb`, `stow_package_roots_test.rb` and `install_tasks_test.rb` green. Full `bin/test`: 121 files, 0 failed. `shellcheck -x -S warning` clean on the task and `keyboard-remap`. RuboCop clean on the three changed test files.
