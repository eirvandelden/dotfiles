# Delivery account: herdr-app-agent-shortcuts

## Behaviour delivered

- The herdr-app `;` leader has Neovim-style categories: leader, category letter, command letter.
- `; a c` opens a new tab that runs a Claude chat. `; a o` opens a new tab that runs a Codex chat.
- `; a n` and `; a p` go to the next and previous agent. `ctrl-alt-cmd-a` and `ctrl-alt-cmd-shift-a` still do the same in one stroke.
- `; w n` splits a worktree prompt below the focused pane. It reads a branch name, runs `worktree-create --no-space`, opens the change space with `herdr-app-pane open --worktree --focus`, and closes its own pane on every path but Ctrl-C. An empty name creates nothing. An error stays on screen until a key press.
- `; a`, `; shift-a` and `; w` no longer act alone. `; x` still closes a pane.
- `herdr-app-pane open --worktree --focus` and `--change-space --focus` show the change space, and focus the first pane of a new one. An existing change space is shown, not duplicated. A worktree shell that already sits beside the coordinator gets focus. `--unlisted --focus` stays a usage error.
- An open without a focus request still never takes focus, so an agent's `worktree-create` leaves focus alone.
- Docs: the leader paragraph in `herdr-app-cores.md` names the categories and says what a typed `;a` or `;w` now does. `GLOSSARY.md` gains Leader category and Worktree prompt, amends Leader and widens Focus request.

## Evidence

- `check three-stroke-keys-load`: a sandbox herdr-app with a scratch `HERDR_APP_HOME` and `HC_SESSION` loaded a keys.json with three-stroke leader bindings. No `keys.error` file; `herdr-app status` showed `errors: []`. Limit: scratch bindings, not the branch keys.json; no key was pressed.

## Check results

- `bin/test`: 129 files, 0 failed, after the rebase onto main at `a0956b7c`.
- `rubocop` on the five touched Ruby files: no offenses.
- shellcheck (`-s sh`) on the worktree prompt script from keys.json: clean (review round 2).
- Steep: not checked; the repository has no Steep setup.

## Review outcome

- Round 1 (Claude reviewer, `20a220e9`): one Important, two Nits. The Important (no live check) was dismissed: Etienne chose to ship without live key presses; the sandbox load is recorded and the docs now say what a typed category does. Both Nits were fixed.
- Round 2 (Claude reviewer, `e7a3ffe5`): no findings.
- Codex review: not enabled for this change.

## Limitations

- Live key presses were not exercised. `; a c`, `; a o`, `; a n`, `; a p`, `; w n` and the typing of an unmatched `; a x` were not pressed. Etienne checks them after `/finish` and the restow.
- Ctrl-C at the worktree prompt kills `sh` before `close` runs; the pane stays until `; x`.
- `test/finish_retire_test.rb` `test_logs_a_late_refusal_and_sends_one_line_to_the_notify_terminal` failed once in three full runs. It is unrelated to this change; a separate branch is proposed.

## Follow-up

- Three issues for `eirvandelden/keyboardio-config` are drafted and wait for Etienne's approval of their text: the F18 leader through Karabiner-Elements, the Model 100 F18 key and bracket redesign, and regrouping the other `;` shortcuts into categories.
