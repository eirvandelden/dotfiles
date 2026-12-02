# Delivery account: no-pane-change-space

## Behaviour delivered

- In herdr-app, `worktree-create --no-pane <name>` makes the change space for the new worktree: a login shell, no focus. It never opens a pane beside the caller. When herdr-app makes no space, it warns once and opens nothing.
- `worktree-create --no-space <name>` makes nothing on any backend and wins over `--no-pane`. The herdr-app plan hand-off passes it, so its change space still starts with the plan agent.
- New `herdr-app-pane open <cwd> --change-space` placement and `worktree-pane space <path>` command carry this.
- The herdr TUI behaves as before.
- Rex is removed: the `rex` package, install task 53 and its `install.sh` line, the Rex branches in the worktree tools, dispatchers and `deliver`, the Rex-only `play-tone.sh` hooks, gh-dash and Codex rule entries, Rex tests, prose and glossary terms.

## Evidence

- Live check in herdr-app (head `eabff940`): `worktree-create --no-pane livecheck` in a scratch repository, with `HERDR_APP_PANE` at this branch's CLI, exited 0 and printed only the worktree path. One change space `livecheck` appeared with one login-shell terminal. The active space stayed the same. A second call made no new space. `worktree-pane close` removed the space.
- The Rex grep over contents and file names, outside `docs/changes`, prints nothing.

## Check results

- Tests: `bin/test`, 126 files, 0 failed.
- Lint: rubocop (25 files, no offences), shellcheck, markdownlint, yamllint on the gh-dash config: clean.
- Not run: `steep check`, because the repository has no Steepfile.

## Review outcome

- Round 1 (Claude reviewer, `b74320c5`): three nits, all fixed: `Create#opening` no longer mutates `argv`; the change-space refusal warning no longer calls a late space a duplicate; `direction` no longer lists `change_space`.
- Round 2 (Claude reviewer, `eabff940`): no findings.
- Codex review: not enabled for this change.

## Limitations and follow-ups

- dotfiles-work `test/branch_guard_live_test.rb:174` still passes `--no-pane`. Inside herdr-app it makes a change space for its temporary worktree until a dotfiles-work change moves it to `--no-space`.
- Before `/finish`, Etienne runs from the main checkout: `launchctl bootout gui/$(id -u)/com.eirvandelden.rex-golden-ratio`, then `stow -D -t "$HOME" rex`, then trashes dangling links under `~/.config/rex` and `~/Library/LaunchAgents`. After the merge, restow `git` and `herdr-app` from main.
