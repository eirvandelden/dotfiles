# Plan: Fix the two whole-tree lint failures

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-20). Type: chore. Delivery: autonomous. Codex: no.

## Problem

Lint over the whole tree fails on two files outside any open change. `deliver` refuses while a failed evidence entry stands, so `portrait-layout-dotfiles` cannot deliver.

- The local shellcheck (0.12.0, newer than CI's apt package) reports SC2337 (warning) at `agents/.agents/skills/rails-upgrade/scripts/fetch-changelogs.sh:392`. The script runs `set -euo pipefail`, and in `echo "$VERSION" | grep -qE '^[0-9]+\.[0-9]+(\.[0-9]+){0,2}$'` the exit code of `grep -q` races. CI's Lint workflow (`.github/workflows/lint.yml`, `shellcheck -x -S warning` over `git ls-files '*.sh' '*.bash'`) hits it too once Ubuntu's shellcheck catches up.
- `lefthook run pre-commit --all-files` runs `npx --no stylelint` (`lefthook.yml` lines 5 and 209) on `vscode/styles.css`, the only tracked CSS file. Stylelint exits with `ConfigurationError: No configuration provided`.

## Proposed outcome

`shellcheck -x -S warning` over every tracked shell script and `lefthook run pre-commit --all-files` both pass locally. The repository no longer carries VS Code configuration. `portrait-layout-dotfiles` rebases on this change after merge and delivers.

## Affected users and systems

- Etienne's local lint runs and lefthook hooks; the CI Lint workflow with a future shellcheck.
- The vendored `rails-upgrade` skill (from `lucianghinda/superpowers-ruby` 7.5.0).
- `vscode/` (not a stow package in `packages.conf`), `test/rbs_inline_tooling_test.rb`, and the `dotfiles-maintenance` skill, which names VS Code as a secondary editor.
- Not affected: the installed VS Code. `~/Library/Application Support/Code/User/settings.json` and `keybindings.json` link into the old `~/.homesick/repos/dotfiles/vscode/` clone, not into this repository.

## Constraints

- Personal repository; chore.
- Playbook: no linter config edit made only to pass a check; no linter disable comments.
- Vendored skills name their upstream, and their local edits, in an `<!-- upstream: … -->` comment in `SKILL.md` (precedent: `agents/.agents/skills/brainstorming/SKILL.md`).
- Approved permissions: none needed. The change adds no dependency, system tool, migration, deploy file or stow package.

## In scope

1. `fetch-changelogs.sh:392`: replace the pipe with a here-string, `grep -qE '^[0-9]+\.[0-9]+(\.[0-9]+){0,2}$' <<< "$VERSION"`. Same regex, same messages, same exit codes.
2. `agents/.agents/skills/rails-upgrade/SKILL.md` line 5: name both local script edits in the upstream comment — the separate declaration and assignment of the url (commit dd740712) and the here-string at the version check.
3. A test for the script's version check: an invalid version is refused, and a 2-, 3- and 4-segment version passes the check.
4. Delete `vscode/` whole: `keybindings.json`, `launch.json`, `settings.json`, `styles.css`, `tasks-ruby.json`.
5. Delete `test_vscode_runs_global_steep` from `test/rbs_inline_tooling_test.rb` (it asserts on `vscode/settings.json`).
6. `agents/.agents/skills/dotfiles-maintenance/SKILL.md:12`: drop VS Code; Zed stays the secondary editor.

## Out of scope

- The `portrait-layout-dotfiles` change itself.
- Upgrading CI's shellcheck.
- An upstream issue or PR for superpowers-ruby.
- A stylelint config, or a change to `lefthook.yml`.
- The old `~/.homesick/repos/dotfiles` clone and the VS Code links into it (playbook rule 12: never touch symlinks).
- Other VS Code mentions that are not about this repository's config: `.vscode/*` in `git/.config/git/ignore.global`, the comment in `neovim/.config/nvim/lua/plugins/completion.lua`, and the comment in `zsh/.zshenv`.

## Acceptance criteria

- Shellcheck at warning level passes on every tracked shell script: `shellcheck -x -S warning $(git ls-files '*.sh' '*.bash')` exits 0 with shellcheck 0.12.0.
- The changelog script still refuses a version like `8`, `8.1.x` or `8.1.3.1.1` with "does not look like a valid version number" and exit 1.
- The changelog script still accepts `8.1`, `8.1.0` and `8.1.3.1` past the version check: it goes on to check that the tag exists on GitHub.
- The whole-tree pre-commit run passes: `lefthook run pre-commit --all-files` exits 0, stylelint has no file to check, and the run leaves the working tree unchanged.
- The repository holds no `vscode/` folder, and no test or skill points at it.
- The rails-upgrade `SKILL.md` names both local edits to `fetch-changelogs.sh`, so a re-sync from upstream keeps them.

## Decisions

- Fix both failures on a separate branch first; `portrait-layout-dotfiles` rebases on it after merge — playbook rule 25 (Etienne, 2026-12-20).
- Delete the whole `vscode/` folder — VS Code is no longer used.
- Drop VS Code from the `dotfiles-maintenance` skill line — the line would otherwise point at config that no longer exists.
- Edit the vendored script locally and record the edit in the rails-upgrade `SKILL.md` upstream comment — follows the brainstorming precedent, no upstream contact.
- Keep the old `~/.homesick` clone and its VS Code links out of scope, noted as a risk — they do not touch this repository.
- Autonomous delivery without Codex — the chore is small and `portrait-layout-dotfiles` waits on it.

## Open questions

None.

## Design

### Domain terms

- Vendored skill: a skill copied from an upstream repository, with its upstream named in an `<!-- upstream: … -->` comment (`SKILLS-INDEX.md`, `VENDORED-LICENSES.md`). No new terms.

### Diagrams

Not affected: no objects change; one shell line, one deleted folder, one deleted test, two doc lines.

### Signatures

Not affected: no Ruby class or method changes. The new test is a Minitest class with test methods only.

Not checked: the dotfiles test suite has no Steep setup.

### Complexity

Not affected: the here-string replaces a pipe and a subshell; no new path.

### Invariants

- The version check accepts 2 to 4 numeric segments and nothing else, enforced by the regex at `fetch-changelogs.sh:392`, proven by the new script test.
- Every local edit to a vendored file is named in its `SKILL.md` upstream comment, enforced by review (no automated check exists).

### Alternatives

Settled in the interview:

- Failure 2: delete only `styles.css` (keeps dead VS Code config), add a stylelint config (needs a preset dependency, or is a config edit only to pass), narrow the lefthook glob (config edit only to pass). Rejected for deleting all of `vscode/`.
- Failure 1: `[[ $VERSION =~ … ]]` drops grep but moves further from upstream; a draft upstream issue adds contact for one line. Rejected for the here-string, the smallest diff from upstream.

## Design decisions

- Removing `test_vscode_runs_global_steep` is not deleting a failing test to pass a suite: the test guards config that this change removes at Etienne's request.
- The script test stubs `curl` on `PATH`, so the accepting cases never reach the network. An accepting case asserts that the version error is absent and that stdout holds `Checking that 'v<version>' exists on GitHub...`, which the script prints only past the version check.

## Integration points

- `.github/workflows/lint.yml` (unchanged; runs shellcheck over the same files).
- `lefthook.yml` (unchanged; stylelint has no CSS file left to check).
- `bin/test` picks up the new `test/*_test.rb` file.

## Files that change

- `agents/.agents/skills/rails-upgrade/scripts/fetch-changelogs.sh` — here-string at line 392.
- `agents/.agents/skills/rails-upgrade/SKILL.md` — upstream comment names the local edits.
- `test/rails_upgrade_fetch_changelogs_test.rb` — new; version check behaviour.
- `vscode/` — deleted.
- `test/rbs_inline_tooling_test.rb` — `test_vscode_runs_global_steep` removed.
- `agents/.agents/skills/dotfiles-maintenance/SKILL.md` — line 12 drops VS Code.

## Order of work

1. Run `shellcheck -x -S warning agents/.agents/skills/rails-upgrade/scripts/fetch-changelogs.sh` and watch it fail with SC2337 at line 392. This is the red check: the race does not show in a test.
2. Write `test/rails_upgrade_fetch_changelogs_test.rb`, run it, watch it pass on the current script (behaviour is unchanged).
3. Change line 392 to the here-string. Run the test and shellcheck on the script; both pass.
4. Update the rails-upgrade `SKILL.md` upstream comment. Commit.
5. Delete `vscode/`, `test_vscode_runs_global_steep`, and the VS Code mention in the dotfiles-maintenance skill. Commit.
6. Run `bin/test`, whole-tree shellcheck, `lefthook run pre-commit --all-files --command stylelint`, and `lefthook run pre-commit --all-files` followed by `git status --short`.

## Risks

- The installed VS Code still reads its settings from the old `~/.homesick` clone; deleting `vscode/` here changes nothing for it, and nothing in this repository can update those settings any more.
- A future re-sync of rails-upgrade from upstream could drop the here-string; the `SKILL.md` comment is the guard.
- Shellcheck 0.12.0 may flag other scripts not yet seen; whole-tree shellcheck in step 5 shows that.

## Proof

- Shellcheck passes on every tracked shell script → check: `shellcheck -x -S warning $(git ls-files '*.sh' '*.bash')`
- Refuses `8`, `8.1.x` and `8.1.3.1.1` → `test/rails_upgrade_fetch_changelogs_test.rb` `test_refuses_a_version_that_is_not_two_to_four_numeric_segments`
- Accepts `8.1`, `8.1.0`, `8.1.3.1` → `test/rails_upgrade_fetch_changelogs_test.rb` `test_accepts_two_to_four_numeric_segments`
- Whole-tree pre-commit passes and changes nothing → check: `lefthook run pre-commit --all-files --command stylelint`, then `lefthook run pre-commit --all-files && test -z "$(git status --short)"`
- No `vscode/` folder and no reference to it → check: `test ! -e vscode && ! git grep -n -E '(^|[^.])vscode/' -- ':!docs/changes'` (the pattern skips `.vscode/*` in the global git ignore), and `! git grep -n "VS Code" -- agents/.agents/skills/dotfiles-maintenance`
- Rails-upgrade `SKILL.md` names both local edits → check: read line 5 of `agents/.agents/skills/rails-upgrade/SKILL.md`
- Invariant: the version check accepts 2 to 4 numeric segments only, enforced by `fetch-changelogs.sh:392` → the two tests above.

Per changed file, the unit tests expected:

- `fetch-changelogs.sh`: `refuses a version that is not two to four numeric segments`, `accepts two to four numeric segments`.

Test setup: a temporary directory with an executable `curl` stub that exits non-zero, put first on `PATH`; a second `Dir.mktmpdir` as the output directory, so no run writes into the repository; run the script with `Open3.capture3` and assert on exit status, stdout and stderr.

---
Domain skills applied: glossary, dotfiles-maintenance.

## Critique

### Round 1 (Claude, opus, plan mode)

- The accepting test only checks that the version error is absent, so it can pass for the wrong reason (for example a non-executable stub) → fixed (accepting cases also assert the `Checking that ... exists on GitHub...` line; the stub is executable; output goes to a temporary directory)
- The refusing test does not cover the upper bound of the `{0,2}` quantifier → fixed (`8.1.3.1.1` added to the refusing test and its criterion)
- `lefthook run pre-commit --all-files` runs `rubocop -a` with `stage_fixed` and can change files unnoticed → fixed (the proof runs stylelint alone, then the full run followed by an empty `git status --short`)
- No proof check covers the VS Code line in the dotfiles-maintenance skill → fixed (added `! git grep -n "VS Code" -- agents/.agents/skills/dotfiles-maintenance`)
- The order of work does not start red → fixed (step 1 runs shellcheck on the script and watches SC2337 fail before any edit)
