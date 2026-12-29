# Review: move-fpath-guard-to-zdotdir-zshenv

## Round 1 — 2026-12-29T12:57:25Z — 284b7264

Base: `origin/main` (86bf969c). No uncommitted changes. No `REVIEW.md` or `REVIEW.local.md` at the repository root: the passes follow `agents/.agents/skills/new-repo-setup/references/REVIEW.md`.

Bugs: none. Proof 1 (real shell, `ZDOTDIR` set, stale `FPATH` naming the removed `zsh/5.9.2` Cellar directory) prints `ok` on this branch; the same command with origin/main's `zsh/.config/zsh/.zshenv` fails with "add-zsh-hook: function definition file not found". Proof 2 (throwaway `HOME` linked to the branch files, `ZDOTDIR` and `ZDOTDIR_LOADED` unset) prints `ok`; launchd's `ZDOTDIR` was restored to `~/.config/zsh` afterwards. Its only other output, "chnode: unknown Node.js: 26", comes from the empty throwaway `HOME`.

Security: none.

Compliance: the diff changes exactly the two files the plan names, plus `plan.md`. The guard sits before `source "$ZDOTDIR/paths.zsh"`, as planned. Both acceptance criteria hold by the plan's proof commands. No test was touched; `test/editor_test.rb` reads the ZDOTDIR `.zshenv` only for `EDITOR`/`VISUAL`.

Design: matches the plan's Invariants and Alternatives.

Not a finding: with a stale `FPATH` and a `PATH` that lacks the Homebrew `bin` (for example `/usr/bin:/bin`), the guard adds no functions directory and `paths.zsh` still fails. That is the pre-existing "first zsh on PATH" limit from #348, which the plan puts out of scope.

- [ ] Nit: `typeset -U fpath` duplicates the `typeset -gU cdpath fpath mailpath path` eight lines above it; in `~/.zshenv` it was needed, here it can go — `zsh/.config/zsh/.zshenv:27` → fixed (refactor(zsh): drop the duplicate typeset -U fpath)

## Round 2 — 2026-12-29T12:59:22Z — 960603c1

Base: `origin/main` (86bf969c), fetched for this round. No uncommitted changes besides this file. No `REVIEW.md` or `REVIEW.local.md` at the repository root: the passes follow `agents/.agents/skills/new-repo-setup/references/REVIEW.md`.

Round 1's nit holds: 960603c1 removes only the duplicate `typeset -U fpath`. The `typeset -gU cdpath fpath mailpath path` above the guard still dedups `fpath`, so the guard's append of an existing functions directory adds no duplicate.

Bugs: none. Proof 1 at HEAD (real shell, `ZDOTDIR` set, `FPATH` naming the removed `zsh/5.9.2` Cellar directory) prints `ok`; `is-at-least` and `compinit` also load, and `fpath` is the site-functions directory plus `Cellar/zsh/5.9.3/share/zsh/functions`. The same command with origin/main's `zsh/.config/zsh/.zshenv` fails with "add-zsh-hook: function definition file not found". Proof 2 (throwaway `HOME` linked to the branch files, `ZDOTDIR` and `ZDOTDIR_LOADED` unset) prints `ok`; launchd's `ZDOTDIR` was restored to `~/.config/zsh` afterwards. "chnode: unknown Node.js: 26" again comes from the empty throwaway `HOME`.

Security: none.

Compliance: the diff changes exactly the two files the plan names, plus `plan.md`. Both acceptance criteria hold by the plan's proof commands; the plan names no automated test, as the files are configuration. `test/editor_test.rb`, the only test that reads a `.zshenv`, passes (17 runs, 0 failures). No test was touched.

Design: matches the plan's Invariants and Alternatives.

No findings.
