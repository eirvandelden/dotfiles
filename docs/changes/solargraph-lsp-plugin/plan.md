# Plan: Solargraph LSP plugin for Claude Code

Author: Etienne van Delden. Status: accepted (2026-12-01). Type: chore. Delivery: step-by-step.

## Problem

Claude Code's Ruby LSP is `ruby-lsp`, which cannot read the `dragonruby-yard-doc` stubs through a `.solargraph.yml`. DragonRuby projects get no API types in Claude Code.

## Proposed outcome

Claude Code runs Solargraph for Ruby files in every repository, so triple-triad and cozy-builder see the DragonRuby API types.

## Affected users and systems

Etienne's Claude Code sessions in every Ruby repository. Rails repositories lose `ruby-lsp` features.

## Constraints

Two LSP plugins on `.rb` leave one idle, so `ruby-lsp` is disabled. A plugin path in `settings.json` must be absolute. Playbook rule 12: Etienne runs `stow`, Claude does not.

## In scope

A local marketplace `local-plugins` in the `claude` stow package with one plugin, `solargraph-lsp`. Registering and enabling it in `claude/.claude/settings.json`. Disabling `ruby-lsp@claude-plugins-official`.

## Out of scope

The `.solargraph.yml` files (separate changes in triple-triad and cozy-builder), editor setup, installing Solargraph.

## Acceptance criteria

- `claude plugin validate` accepts the marketplace.
- After `stow` and a restart, `solargraph-lsp@local-plugins` is enabled and `ruby-lsp@claude-plugins-official` is disabled.

## Flagged concerns

`ruby-lsp` is disabled in every repository, Rails ones included. Side chosen: one LSP everywhere, as Etienne chose a user-level plugin.

## Decisions

- User-level Solargraph plugin in dotfiles — chosen by Etienne over a per-repo plugin and over skipping Claude Code.
- Disable `ruby-lsp` globally — two LSPs on `.rb` leave one idle, and the order is undocumented.

## Open questions

None.

## Design

Not affected: configuration only.

## Proof

- Criterion 1 → check: `claude plugin validate <worktree>/claude/.claude/local-plugins`.
- Criterion 2 → check: after Etienne runs `stow`, `claude plugin list` shows both states.

## Files that change

- `claude/.claude/local-plugins/.claude-plugin/marketplace.json` — new.
- `claude/.claude/local-plugins/plugins/solargraph-lsp/.claude-plugin/plugin.json` — new.
- `claude/.claude/settings.json` — marketplace, plugin enabled, `ruby-lsp` disabled.

## Order of work

1. Add the marketplace and plugin files.
2. Edit `settings.json`.
3. Run the checks.

---
Domain skills applied: dotfiles-maintenance.
