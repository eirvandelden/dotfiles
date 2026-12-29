# Plan: Move the FPATH guard into the ZDOTDIR .zshenv

Author: Etienne van Delden. Status: accepted (2026-12-29). Type: bugfix. Delivery: step-by-step.

## Problem

PR #348 put the stale-`FPATH` guard in `zsh/.zshenv` (`~/.zshenv`). launchd exports `ZDOTDIR=~/.config/zsh` to every pane. With `ZDOTDIR` set, zsh reads only `$ZDOTDIR/.zshenv`, so the guard never runs. New panes still fail with "add-zsh-hook: function definition file not found". The #348 checks sourced the file by hand and never started a real shell.

## Proposed outcome

A new pane started with a stale `FPATH` loads `add-zsh-hook`, `compinit` and `is-at-least`, with no core restart.

## Affected users and systems

Every zsh from the dotfiles with `ZDOTDIR` set: herdr-app panes, agent Bash calls.

## Constraints

Playbook rule 12: edit sources, never links; no `stow`. Memory: zsh-upgrade-strands-core-fpath.

## In scope

Move the two guard lines and their comment from `zsh/.zshenv` to `zsh/.config/zsh/.zshenv`, before `source "$ZDOTDIR/paths.zsh"`. That file runs in every shell: `zsh/.zshenv` sources it explicitly when `ZDOTDIR` is unset.

## Out of scope

Restarting the core. Other zsh layouts than Homebrew (stated in #348). Any other change to either `.zshenv`.

## Acceptance criteria

- A shell started with the normal `ZDOTDIR` and an `FPATH` naming a missing directory runs `add-zsh-hook` without error.
- With `ZDOTDIR` unset, the same holds through `~/.zshenv`.

## Flagged concerns

None.

## Decisions

- Guard lives in `zsh/.config/zsh/.zshenv` only — that file runs in both startup paths, so one copy suffices.
- Verify with a real shell start, never by sourcing the file by hand — the #348 check missed this bug.

## Open questions

None.

## Design

### Domain terms

`ZDOTDIR`: the directory zsh reads its startup files from. When set, `~/.zshenv` is skipped.

### Diagrams

Not affected: one block of shell config moves.

### Signatures

Not affected: no Ruby.

Not checked: this repository declined Steep for shell config.

### Complexity

Unchanged: one glob over about four entries per shell start.

### Invariants

After the ZDOTDIR `.zshenv` runs, every `fpath` entry is an existing directory, and the Homebrew zsh functions directory is in it when that `zsh` is first on `PATH`.

### Alternatives

Keep the guard in both files (rejected: duplicate). Drop `ZDOTDIR` from launchd (rejected: GUI apps need it).

## Design decisions

None.

## Integration points

launchd `ZDOTDIR` (set by `zsh/.zshenv`) and the herdr-app core's inherited environment.

## Files that change

- `zsh/.zshenv` — remove the guard.
- `zsh/.config/zsh/.zshenv` — add the guard before `paths.zsh` is sourced.

## Order of work

1. Move the lines.
2. Run the checks below. No linter covers either file.

## Risks

None new. The guard now runs after the `ZDOTDIR` bootstrap, which does not touch `fpath`.

## Proof

- Normal `ZDOTDIR` → check: `env ZDOTDIR=$PWD/zsh/.config/zsh FPATH=/opt/homebrew/Cellar/zsh/5.9.2/share/zsh/functions:/opt/homebrew/share/zsh/site-functions zsh -c 'autoload -Uz add-zsh-hook; add-zsh-hook precmd _probe && echo ok' 2>&1` prints `ok` and no "function definition file not found". It starts a real shell and reads `.zshenv` through `ZDOTDIR`.
- `ZDOTDIR` unset → check: the same command through a throwaway `HOME` with `.zshenv` linked to `zsh/.zshenv` and `.config/zsh` linked to `zsh/.config/zsh`, with `ZDOTDIR` and `ZDOTDIR_LOADED` unset, prints `ok`. The bootstrap runs `launchctl setenv ZDOTDIR`, so the check restores launchd's real `ZDOTDIR` afterwards.

---
Domain skills applied: None.
