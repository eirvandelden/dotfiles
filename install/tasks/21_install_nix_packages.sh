#!/usr/bin/env bash
# install/tasks/21_install_nix_packages.sh
#
# Nix package install task script (Linux).
#
# Purpose:
# - Add the flake's package environment ("dotfiles") to the user's Nix profile, or upgrade it.
# - Replaces the AUR and APT tasks: nothing here writes to SteamOS's root partition.
# - Uses the same underlying functions as `install.sh` (from `install/utils.sh`).
#
# Usage:
#   ./install/tasks/21_install_nix_packages.sh
#
# Notes:
# - Skips on macOS, where Homebrew installs the packages.
# - The package list is `nix/packages.json`; `flake.lock` fixes every version.
# - Refuses a profile element that came from another checkout, and a flake git does not track.
#
# Idempotency:
# - A rerun with an unchanged `flake.lock` downloads nothing.

set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/00_common.sh"

main() {
  task_bootstrap

  determine_os
  log "os: detected: ${OS:-Unknown}${OS_PRETTY:+ (${OS_PRETTY})}"

  if [[ "${OS:-Unknown}" == "macOS" ]]; then
    log "nix: skipping (OS is macOS; Homebrew installs the packages)."
    return 0
  fi

  local root
  root="$(task__repo_root)"

  nix_daemon_ready
  nix_flake_tracked "$root"
  nix_profile_sync "$root"

  log "nix: package install complete."
}

main "$@"
