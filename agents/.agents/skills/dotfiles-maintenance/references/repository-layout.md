# Dotfiles Repository Layout Detail

**Stow packages**

Each top-level directory in the dotfiles repo is a Stow package. Key packages include: `zsh`, `git`, `ghostty`, `ruby`, `node`, `neovim`, `zed`, `lefthook`, `rubocop`, `solargraph`, `1password`, `ssh`, `secrets`, `lazygit`, `pumadev`, `caddy`, `claude`, `markdownlint`.

**Cross-platform**

The dotfiles support macOS, SteamOS/Arch, and Debian-based Linux. Platform-specific packages are separated: `packages.conf` holds `BREW`, `BREW_MACOS` and `FLATPAK`; the Linux packages live in `nix/packages.json`, which `flake.nix` reads.
