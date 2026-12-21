#!/usr/bin/env bash
# install/tasks/20_install_brew_packages.sh
#
# Homebrew package install task script.
#
# Purpose:
# - Install Homebrew (if missing) and then install Brew packages from `packages.conf`.
# - This is a standalone task you can run while debugging a specific platform.
# - Uses the same underlying functions as `install.sh` (from `install/utils.sh`).
#
# Usage:
#   ./install/tasks/20_install_brew_packages.sh
#
# What it installs (from packages.conf), on macOS only:
# - BREW
# - BREW_MACOS
#
# Notes:
# - This task (re-)loads `packages.conf`.
# - On Linux it installs nothing: the Nix task (21) installs the packages.
# - It does not install Flatpak packages.
# - It does not install Ruby/Node runtimes or language packages.

set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/00_common.sh"

main() {
  task_bootstrap

  determine_os
  log "os: detected: ${OS:-Unknown}${OS_PRETTY:+ (${OS_PRETTY})}"

  if [[ "${OS:-Unknown}" != "macOS" ]]; then
    log "brew: not used on Linux; packages come from Nix."
    return 0
  fi

  # Ensure Homebrew exists and is available in this shell.
  install_homebrew_if_missing
  require_cmd brew

  # Tap any required taps first
  if (( ${#BREW_TAPS[@]} > 0 )); then
    log "brew: adding taps…"
    install_brew_taps "${BREW_TAPS[@]}"
  fi

  log "brew: installing packages (all systems)…"
  install_brew_packages "${BREW[@]}"

  log "brew: installing packages (macOS)…"
  install_brew_packages "${BREW_MACOS[@]}"

  local work_conf="${HOME}/Developer/dotfiles-work/packages.conf"
  if [[ -f "$work_conf" ]]; then
    log "brew: loading work packages from ${work_conf}…"
    # shellcheck disable=SC1090
    source "$work_conf"

    if declare -p BREW_MACOS_WORK >/dev/null 2>&1 && (( ${#BREW_MACOS_WORK[@]} > 0 )); then
      log "brew: installing work packages (macOS)…"
      install_brew_packages "${BREW_MACOS_WORK[@]}"
    else
      log "brew: no work packages configured (BREW_MACOS_WORK is empty or undefined)."
    fi
  else
    log "brew: dotfiles-work not found, skipping work packages."
  fi

  log "brew: package install complete."
}

main "$@"
