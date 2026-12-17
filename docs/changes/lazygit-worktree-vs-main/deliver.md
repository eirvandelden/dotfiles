# Delivery account: lazygit-worktree-vs-main

Delivery: autonomous, Codex: yes. Coordinator: herdr-app terminal t23g.

## Behaviour delivered

- `; g` (lazygit) and `; f` (yazi-column) run through the new `herdr-app-follow`. It starts the tool in the worktree of the newest fresh worktree record among the agent terminals (Claude or Codex) of its own tab. With no such record, it starts the tool in the pane's folder, as before.
- `worktree-create` writes a worktree record, `<git-common-dir>/herdr-app/worktree-<core>.<terminal>`, for the calling terminal in every mode. A write error only warns.
- Retirement and the sweep forget the records of a removed worktree. A record that cannot be deleted only warns, and the removal goes on.
- A record counts only when its terminal's start time is known and the record is not older than the terminal, so a reused terminal address never inherits an old worktree.
- `; shift-g` and `; shift-f` are unchanged.

## Change against the accepted plan

- The focus hop of design A was dropped on 2026-12-17. Two live probes showed that `herdr-app do pane.go` answers ok but never moves focus. Etienne chose the tab rule: with two agents in one tab, the newest worktree wins. `plan.md` records the decision and the amendment.

## Evidence

- Tests: `bin/test`, 121 files, 0 failed, three full runs on the delivered head.
- Lint: rubocop on the 14 changed Ruby files, no offences; lefthook pre-push hooks pass; the diff holds no shell script.
- Live checks, in a throwaway change space of the running default core, records written by the branch's `worktree-create`: a lone agent, the middle of three panes, a stacked column, a shell source, an agent without a record and a zoomed agent all opened the expected folder. The launcher moved no focus, and no pane resized beyond the split.
- A Codex shell sees `HC_TERMINAL_ID`, so a Codex agent's `worktree-create` keys its record by its own terminal.

## Review outcome

- Eleven rounds: Codex rounds 1, 3, 4, 6, 8 and 10; Claude rounds 2, 5, 7, 9 and 11.
- Thirteen findings: twelve fixed, one dismissed by design (records are per repository; outside git the launcher opens the pane's folder).
- Codex round 10 and Claude round 11 had no findings.

## Limitations

- Nobody pressed `; g` or `; f` live, lazygit and yazi did not run in the checks, and flicker was not judged by a human.
- A split beside a shell in another repository, or outside git, opens the pane's folder.
- `test/finish_retire_test.rb` failed once under parallel load in an early run and passed in every later run; not investigated.
- After merge, Etienne runs `stow -t "$HOME" herdr-app` and reloads the herdr-app config.
