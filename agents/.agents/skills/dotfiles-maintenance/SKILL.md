---
name: dotfiles-maintenance
description: Use when working inside the dotfiles repository itself — stow packages, bootstrap/install scripts, symlinks, or machine environment setup.
---

# Dotfiles Maintenance

All configuration is managed through a dotfiles repository at `~/Developer/dotfiles`, symlinked into `~/` and `~/.config/` using GNU Stow. This is true on every machine. Work-specific configuration lives in a separate private repository at `~/Developer/dotfiles-work`.

## Editors and language servers

- Primary editor is Nova on macOS. Secondary editor is Zed.
- Use Solargraph as the default Ruby language server. Experiment with Ruby LSP but do not assume it is always available.

## Ruby, linters, CI

- Ruby version manager is `rv` (spinel-coop/rv) — no RVM/rbenv/chruby. Use `rv ruby run -- COMMAND` to run a command in the correct Ruby context on a version mismatch, rather than installing or switching versions.
- Use RuboCop for Ruby, `scss-lint` for legacy SCSS, and Herb where it adds value. Never add linter disable comments; if a file already has them, no need to remove them just for that.
- Run Bundler Audit and Brakeman before pushing; CI runs the full test suite.

## Shell, packages, Node, git signing

- Default shell zsh, default terminal Ghostty. Shell config lives in `~/.config/zsh/` (`.zshrc`, `paths.zsh`, `environment.zsh`, `aliases.zsh`, `prompt.zsh`, modular `functions/` loaders). Work-specific overlays supported (e.g. `aliases.work.zsh`).
- macOS: Homebrew (`brew`), declared in `packages.conf`. SteamOS and Debian: Nix, the package manager (not NixOS), from `flake.nix` and `flake.lock`; the package list is `nix/packages.json`, and a test keeps it in step with `BREW`. Nothing on Linux writes to SteamOS's root partition. Update with `nix flake update`, a commit, then `nix profile upgrade dotfiles`. `flatpak` covers GUI apps.
- Ruby built with YJIT and jemalloc; default version in `ruby/.ruby-version`; the repository root `.ruby-version` must name the same version, so a bump touches both. Global gems (bundler, rubocop, kamal, solargraph, etc.) installed by `40_install_default_ruby_gems.sh`.
- macOS Node version manager `chnode` (tkareine/chnode tap); default version in `node/.node-version`. New Nodes are installed through brew (`brew install node`, linked into `~/.nodes/node-<version>`), never built with `node-build`.
- Linux Node: `nodejs_26` from the Nix profile; a repository that needs another version gets it from its own devShell through direnv and nix-direnv. Global npm packages install under `~/.local/share/npm`.
- SSH signing via 1Password (ed25519 key, `gpg.format = ssh`). Git hooks come from lefthook: each repo runs it from its own repo config, with the shared config as a remote; see `new-repo-setup`. Trusted binstubs via the `.git/safe` convention.

## Stow packages, bootstrap, cross-platform

Each top-level directory in the dotfiles repo is a Stow package. See `references/repository-layout.md` for the current package list and the cross-platform package-manager breakdown.

See `references/herdr-app-cores.md` for the herdr-app core and the change spaces.

See `references/herdr-app-look.md` for the herdr-app Solunized themes, the right sidebar and the sandbox look check.

- `bootstrap.sh` is a curlable POSIX script that clones the repo and runs the installer.
- `install.sh` orchestrates numbered scripts (`00_common.sh` through `50_stow_all.sh`) covering OS updates, prerequisites, packages, runtimes, gems, npm packages, and stow.

## Symlink safety (hard rule — also enforced in core playbook)

- NEVER overwrite, delete, or modify symlinks directly. Always edit the source file in `~/Developer/dotfiles/<package>/`, never the symlinked target in `~/` or `~/.config/`.
- NEVER run `stow` or `stow -R` without explicit instruction.
- NEVER create new stow packages (top-level directories) without explicit instruction.

## Core values hook

`claude/.claude/core-values.yml` mirrors a handful of PLAYBOOK.md §7 rules — the judgment-based ones a linter can't enforce — so `hooks/core-values.rb` can reinject them on every session start and prompt. Edit both together: a rule that changes in PLAYBOOK.md and not here is the one the agent stops following, since the hook's copy is what keeps getting read after the first message. Like any other hook script, it only runs on this machine once the `claude` package is stowed again.

## Agent skills

One source per skill: `agents/.agents/skills/<skill-name>/SKILL.md`, with an `agents/openai.yaml` next to it for Codex's invocation policy. Stowing `agents` installs it at `~/.agents/skills/<skill-name>`, the path Codex actually scans — `~/.codex/skills/` is not read by Codex. `claude/.claude/skills/<skill-name>` is a relative link to the source, so stowing `claude` installs it at `~/.claude/skills/`. Never add a skill source under `claude/.claude/skills/`; the parity test fails on it.

Stow handles installation on the next install run. MCP setup and Codex daemon notes for both tools: `agents/.agents/MCP.md`.
