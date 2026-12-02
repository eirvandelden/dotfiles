# Review: no-pane-change-space

## Round 1 — 2026-12-02T10:16Z — b74320c5

Checks: `bin/test` ran 126 files, and all passed. rubocop with `rubocop/.rubocop.yml` reports no offense on the 25 changed Ruby files. yamllint on `github/.config/gh-dash/config.yml` passes. shellcheck reports SC2086 on `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh:244` and SC2034 on the arrays of `packages.conf`; neither line is changed by this branch. The Rex grep checks from the plan (`git grep` over contents, `git ls-files` over names, outside `docs/changes`) print nothing. origin/main has no commit that this branch lacks.

Bugs: `--no-pane` maps to `worktree-pane space`, which in herdr-app runs `herdr-app-pane open <path> --change-space`; `Panes#open` answers nil when the space exists and never calls `open_beside` for `:change_space`. `--no-space` wins and spawns nothing. `worktree-create` discards the child's stdout, so it prints only the path. `worktree-pane` now checks its arguments before the backend test, so outside any backend `close` from the sweep runs `realpath` and `git rev-parse` on a worktree that the sweep found with `Dir.glob`; that path exists, so the sweep keeps working. `deliver` falls back to `Panes` when neither herdr nor herdr-app is set, as before.

Security: no new external input. `worktree-pane` passes the real path as one `exec` argument, and `hand-off-plan.sh` quotes `$slug`.

Compliance: every acceptance criterion maps to a test in the diff. `--no-pane` makes the space with a login shell, no focus, path only on stdout: `test_worktree_create_with_no_pane_makes_the_change_space_with_a_shell`. Existing space: `test_worktree_create_with_no_pane_makes_nothing_when_the_change_space_exists`. Refusal and late space: `test_worktree_create_with_no_pane_warns_and_opens_nothing_when_herdr_app_makes_no_space` and `..._when_the_space_comes_too_late`. Hand-off: `test_plan_hand_off_opens_a_change_space_and_shows_it`. `--no-space`: `test_worktree_create_with_no_space_makes_no_change_space`. herdr TUI: `test_no_pane_flag_skips_opening_a_pane`, `test_inside_herdr_it_opens_a_pane_rooted_in_the_new_worktree`, `test_space_does_nothing_inside_herdr`. Rex and suite: the grep checks and `bin/test`. `install.sh`: `test_every_task_install_sh_runs_exists_and_is_executable`. Hooks: `test_claude_hooks_run_no_play_tone_script`. All 23 tests named in `## Proof` exist. The deleted tests cover only Rex code, Rex records or the removed `play-tone.sh` hooks; no herdr or herdr-app assertion was weakened. The live check (`delivery-evidence record --kind check --name no-pane-change-space`) is for the coordinator; `deliver --check` reports its state.

Design: `Panes::SHELL_SPACES`, `PLACEMENTS`, `--change-space` and `worktree-pane space` match `### Signatures`. The public `run!` methods keep their RBS signatures. No Law of Demeter chain, no query loop, and no glossary `Avoid:` word in the added lines.

- [ ] Nit: `Create#opening` still removes the flags from `argv` with `argv.delete`, and its comment says "Removes the flags". The plan's `### Signatures` says `opening(argv)` answers the mode "without mutating `argv`", and its Design decisions give that as the reason to replace `argv.delete` (playbook §2: never mutate a method's parameters). `run!` then relies on the mutation for `argv.shift` — `git/.config/git/worktree-tools/worktree-create:114` → fixed (Read worktree-create flags without mutating argv)
- [ ] Nit: For a `:change_space` refusal the warning still ends "A space that shows up late holds a duplicate: close it by hand." With `--change-space` nothing opens beside the caller, so a late space is the only one, not a duplicate; the plan's Risks say the sweep's `close-at` removes it later. The sentence fits only the placements that fall back to `open_beside` — `herdr-app/.local/share/herdr-app-pane/panes.rb:324` → fixed (Say a late change space holds a login shell, not a duplicate)
- [ ] Nit: `direction` lists `change_space`, but no path reaches it with that placement: `open_in` returns first for `SHELL_SPACES`, and `open_new_space` never calls `open_beside` for `:change_space`. The added symbol suggests a split direction that never applies — `herdr-app/.local/share/herdr-app-pane/panes.rb:429` → fixed (Drop change_space from the direction placements)

## Round 2 — 2026-12-02T11:05Z — eabff940

Policy: the repository root holds no `REVIEW.md` or `REVIEW.local.md`; this round runs the four passes and the Important/Nit rules of `agents/.agents/skills/new-repo-setup/references/REVIEW.md`, as round 1 did.

Checks: `bin/test` ran 126 files, and all passed. rubocop with `rubocop/.rubocop.yml` reports no offense on the three files changed since round 1. The Rex grep checks from the plan print nothing. origin/main (`7879dd46`) is an ancestor of HEAD, and `origin/no-pane-change-space` is at HEAD. No uncommitted change besides this file.

Round 1 fixes: `Create#opening` and the new `Create#branch_name` read `argv` with `include?` and `Array#-`; neither mutates it, and `--no-space` still wins. The name is still the first non-flag argument, so `worktree-create foo --no-space` from the hand-off keeps working. `Panes#no_space_warning` gives `:change_space` its own sentence (login shell, closed by the sweep), and `test_change_space_open_warns_and_opens_nothing_when_no_space_can_be_made` now asserts it and refutes "duplicate". `direction` no longer lists `change_space`. All three round 1 findings hold.

Bugs: `--no-pane` → `worktree-pane space` → `herdr-app-pane open <path> --change-space` → `Panes#open`, which answers nil for an existing space, makes the space through `open_new_space`, and never reaches `open_beside` for `:change_space`. `open_made` settles only `STAGES`, so the login-shell space is not recorded as a stage pane. `worktree-pane` outside a backend still validates the arguments, then exits 0. `deliver` picks `Panes` unless `HC_TERMINAL_ID` is set, as before for a non-Rex environment.

Security: no new external input; the path reaches `exec` as one argument.

Compliance: unchanged since round 1 — every acceptance criterion and every test in `## Proof` maps to a test in the diff; no herdr or herdr-app assertion was weakened. The live `delivery-evidence` check stays with the coordinator.

Design: `PLACEMENTS`, `SHELL_SPACES`, `--change-space` and `worktree-pane space` match `### Signatures`; `opening(argv)` now meets "without mutating `argv`". The public methods keep their RBS signatures. No Law of Demeter chain, no query loop, no glossary `Avoid:` word.

No findings.
