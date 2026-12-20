# Review: whole-tree-lint-fixes

## Round 1 — 2026-12-20T14:15Z — e2cfb17f

The repository has no `REVIEW.md` or `REVIEW.local.md`, so this round uses the default passes: Bugs, Security, Compliance and Design. origin/main has no commit that this branch lacks, and the working tree is clean.

Checks: `bin/test` with rv's Ruby ran 131 files, and 130 passed. `test/rv_ci_fallback_test.rb` fails 3 tests on the stderr line "add-zsh-hook: function definition file not found". This shell inherits an FPATH that names `/opt/homebrew/Cellar/zsh/5.9.2`, and only 5.9.3 is installed. `env -u FPATH bin/test test/rv_ci_fallback_test.rb` passes all 14 tests, and the branch does not touch that test or `paths.zsh`. Shellcheck 0.12.0 with `-x -S warning` over every tracked `*.sh` and `*.bash` file exits 0. The whole-tree pre-commit run covered every command except rubocop with `lefthook run pre-commit --all-files --command …`. Each command passed, and stylelint found no file to check. Rubocop ran read-only over the whole tree with `rubocop --force-exclusion` (no `-a`) and reported no offense in 141 files. `git status --short` stayed empty after the checks.

Bugs: the here-string keeps the regex, both messages and exit 1. The new test proves that `8`, `8.1.x` and `8.1.3.1.1` are refused. It also proves that `8.1`, `8.1.0` and `8.1.3.1` get past the check to the `Checking that 'v<version>' exists on GitHub...` line. The `curl` stub exits 22, so no case reaches the network, and every run writes into a temporary directory.

Security: no new input path. The test passes the version as an argument, through `Open3.capture3` with no shell.

Compliance:

- Shellcheck passes on every tracked shell script → whole-tree shellcheck run above, exit 0.
- Refuses `8`, `8.1.x`, `8.1.3.1.1` → `test_refuses_a_version_that_is_not_two_to_four_numeric_segments` in `test/rails_upgrade_fetch_changelogs_test.rb`.
- Accepts `8.1`, `8.1.0`, `8.1.3.1` → `test_accepts_two_to_four_numeric_segments` in the same file.
- Whole-tree pre-commit passes and changes nothing → per-command lefthook run and read-only rubocop above, with an empty `git status --short`.
- No `vscode/` folder and no reference to it → `test ! -e vscode`, the Proof `git grep` for `vscode/`, and the `git grep` for "VS Code" in dotfiles-maintenance all pass. The remaining mentions are the three that the plan keeps out of scope.
- The rails-upgrade `SKILL.md` names both local edits → line 5 names the url declaration (dd740712, whose message records it) and the here-string (SC2337).
- Both tests named in `## Proof` exist. The deleted `test_vscode_runs_global_steep` guarded only the removed `vscode/settings.json`. The plan records this under Design decisions, so the deletion does not weaken a test.

Design: no new class or public production method. The glossary `Avoid:` words do not occur in the added lines. Each of the three code commits holds one logical change.

- [ ] Nit: The test requires `isolated_git`, but nothing in it runs git. `fetch-changelogs.sh` calls only `curl`, and the test makes no repository. That helper exists for tests that commit in temporary repositories, so this require only makes a reader look for git use that is not there. Commit e2cfb17f adds the require and gives no reason. Remove it, or record why it stays — `test/rails_upgrade_fetch_changelogs_test.rb:5` → dismissed: test/isolated_git_test.rb test_every_test_file_requires_the_helper demands the require in every test file under test/, so it stays; the repository rule is the reason, not git use
