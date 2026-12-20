# Delivery account: whole-tree-lint-fixes

## Behaviour delivered

- `agents/.agents/skills/rails-upgrade/scripts/fetch-changelogs.sh` reads the version through a here-string instead of a pipe, so shellcheck 0.12.0 no longer reports SC2337. The regex, messages and exit codes are unchanged.
- The rails-upgrade `SKILL.md` upstream comment names both local edits to the script, so a re-sync from superpowers-ruby keeps them.
- `test/rails_upgrade_fetch_changelogs_test.rb` proves that `8`, `8.1.x` and `8.1.3.1.1` are refused and that `8.1`, `8.1.0` and `8.1.3.1` pass the version check.
- `vscode/` is removed, together with `test_vscode_runs_global_steep` and the VS Code mention in the dotfiles-maintenance skill. Stylelint has no CSS file left to check.

## Evidence

All entries are fresh at e2cfb17f (later commits touch only `docs/changes/whole-tree-lint-fixes/`).

- lint `shellcheck-whole-tree`: `shellcheck -x -S warning` over every tracked `*.sh` and `*.bash` file, pass. SC2337 failed before the edit.
- lint `stylelint`, `stylelint-skips`: stylelint finds no file to check, pass.
- lint `pre-commit-all-files`: `lefthook run pre-commit --all-files` passes and leaves `git status --short` empty.
- lint `no-vscode`: no `vscode/` folder and no reference to it, pass.
- tests `touched-tests`, `bin-test`: 131 files, 0 failed (run with `env -u FPATH`, see limitations).
- check `fetch-changelogs-real-run`: against real GitHub, `8.1.x` and `8.1.3.1.1` are refused with exit 1; `8.0.2` fetched the consolidated changelog and 12 component files, exit 0.

## Review outcome

- Plan critique, round 1 (fresh Claude, Opus): 5 findings, all fixed in the plan before acceptance.
- Code review, round 1 (Claude reviewer, terminal t2jz): no Important finding. One nit, the `isolated_git` require in the new test, dismissed: `test/isolated_git_test.rb` `test_every_test_file_requires_the_helper` demands it in every test file.

## Limitations

- `bin/test` needs `env -u FPATH` in a shell that inherits a stale zsh FPATH; `rv_ci_fallback_test` fails 3 tests otherwise. Not from this change.
- VS Code on this Mac still reads its settings from the old `~/.homesick` clone; out of scope by decision.
