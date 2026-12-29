# Plan: Prune stale FPATH entries in .zshenv

Author: Etienne van Delden. Status: accepted (2026-12-27). Type: chore. Delivery: step-by-step.

## Problem

After a Homebrew zsh upgrade, a long-running herdr-app core still exports an `FPATH` that names the removed `Cellar/zsh/<old>` folder. Every new pane and every agent shell inherits it. `add-zsh-hook`, `compinit` and `is-at-least` then fail with "function definition file not found".

## Proposed outcome

A shell started with a stale `FPATH` drops the dead entries and loads those functions, with no core restart.

## Affected users and systems

Every zsh started from the dotfiles: herdr-app panes, agent Bash calls. macOS and Linux.

## Constraints

Playbook rule 12: edit the source `zsh/.zshenv`, never the symlink. No `stow` run. Memory: zsh-upgrade-strands-core-fpath.

## In scope

Two lines in `zsh/.zshenv`, at the top: `typeset -U fpath` and `fpath=(${^fpath}(N-/) ${commands[zsh]:A:h:h}/share/zsh/functions(N-/))`. The first keeps only existing directories. The second adds the function directory of the first `zsh` on `PATH`, which a stale `FPATH` also replaces. It assumes the Homebrew layout `<prefix>/share/zsh/functions`.

## Out of scope

Restarting the core. Symlinking the old Cellar path. Any change to `paths.zsh` or `.zshrc`.

## Acceptance criteria

- A shell started with `FPATH` naming a missing directory runs `add-zsh-hook` without error.
- Existing `FPATH` directories stay in order.

## Decisions

- Guard lives in `.zshenv`, not `.zshrc` — `.zshenv` runs in every shell, agent Bash calls included.
- No Cellar symlink — it edits Homebrew's Cellar (rule 8), and `brew cleanup` would remove it.

## Open questions

None.

## Design

### Domain terms

`fpath` / `FPATH`: zsh's tied array and variable for function search directories.

### Diagrams

Not affected: one line of shell config.

### Signatures

Not affected: no Ruby.

Not checked: this repository declined Steep for shell config.

### Complexity

One glob over about four entries per shell start.

### Invariants

After `.zshenv` runs, every `fpath` entry is an existing directory, and the Homebrew zsh functions directory is in it when that `zsh` is first on `PATH`.

### Alternatives

A Cellar symlink (rejected, above). A guard in `.zshrc` (rejected: agent shells do not read it).

## Design decisions

None.

## Integration points

The herdr-app core's inherited environment, see memory hc-core-inherits-starter-env.

## Files that change

`zsh/.zshenv` — add the two lines before `ZDOTDIR` is set.

## Order of work

1. Add the lines to `zsh/.zshenv`.
2. Run the checks below. No linter covers `zsh/.zshenv`: `shellcheck-zsh` globs `*.zsh` only, so the PR body lists no lint result for it.

## Risks

A dir on a slow mount costs one `stat`. If `zsh` is not on `PATH` when `.zshenv` runs, the functions directory is not restored (the old behaviour). The layout is Homebrew's: under `/bin/zsh` (`/usr/share/zsh/5.9/functions`) with `PATH=/usr/bin:/bin`, or on Arch and SteamOS (functions in subdirectories), nothing useful is added and a stale `FPATH` stays broken. A Homebrew zsh first on `PATH` adds its directory to the system zsh.

## Proof

- A shell with a stale `FPATH` runs `add-zsh-hook` → check: `env ZDOTDIR=/nonexistent FPATH=/nonexistent:$FPATH zsh -fc 'source zsh/.zshenv; autoload -Uz add-zsh-hook; add-zsh-hook precmd true && echo ok'` prints `ok`. The check must call the function, because `autoload` alone does not search.
- Existing entries stay in order → check: `zsh -c 'source zsh/.zshenv; print -l $fpath'` lists only existing directories in the original order.

---
Domain skills applied: None.
