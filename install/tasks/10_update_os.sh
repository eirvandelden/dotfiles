#!/usr/bin/env bash
# install/tasks/10_update_os.sh
#
# Per-OS update task script.
#
# Purpose:
# - Run the OS update step(s) manually, without running the full installer.
# - Keep the logic readable and consistent with the main installer strategy.
#
# Usage:
#   ./install/tasks/10_update_os.sh
#
# Notes:
# - This task loads `install/utils.sh` and `packages.conf` via `00_common.sh`.
# - It detects the OS and runs the appropriate update routine.
# - This task is intentionally focused on OS updating only (no package installation).
#
# Supported OS:
# - macOS
# - SteamOS (Arch); no pacman: the SteamOS updater does the update. Other pacman distros get a pacman hint.
# - Debian-based Linux

set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/00_common.sh"

update_os__macos() {
  log "os: update: macOS (softwareupdate)…"

  require_cmd sudo softwareupdate

  # Refresh catalog and install all updates. Reboot may be required for some updates.
  sudo softwareupdate --install --all || warn "softwareupdate returned non-zero; some updates may require manual intervention."
}

update_os__steamos() {
  # determine_os groups every pacman distro with SteamOS; only SteamOS has the A/B updater.
  case "${OS_DISTRO_ID:-}" in
    steamos|holo)
      # SteamOS replaces its read-only root partition on each update; a pacman update fights that.
      log "os: update: SteamOS: update it through the SteamOS updater (Settings > System > Check for updates)."
      ;;
    *)
      log "os: update: ${OS_DISTRO_ID:-pacman distro}: update it yourself with: sudo pacman -Syu"
      ;;
  esac
  log "os: update: packages come from Nix; update them with: nix flake update, then nix profile upgrade dotfiles."
}

update_os__debian() {
  log "os: update: Debian-based (apt/apt-get)…"

  require_cmd sudo

  if need_cmd apt-get; then
    sudo apt-get update -y
    # Use dist-upgrade to handle dependency changes; keep it non-interactive.
    sudo DEBIAN_FRONTEND=noninteractive apt-get dist-upgrade -y
  elif need_cmd apt; then
    sudo apt update -y
    sudo DEBIAN_FRONTEND=noninteractive apt full-upgrade -y
  else
    die "apt/apt-get not found; cannot update Debian-based system."
  fi
}

main() {
  task_bootstrap
  determine_os

  log "os: detected: ${OS:-Unknown}${OS_PRETTY:+ (${OS_PRETTY})}"

  case "${OS:-Unknown}" in
    macOS)
      update_os__macos
      ;;
    SteamOS)
      update_os__steamos
      ;;
    Debian)
      update_os__debian
      ;;
    *)
      die "Unsupported OS for update task: ${OS:-Unknown}"
      ;;
  esac

  log "os: update complete."
}

main "$@"
