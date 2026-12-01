#!/usr/bin/env bash
# install/tasks/55_install_herdr_app_mods.sh
#
# herdr-app mod install task script.
#
# Purpose:
# - Clone (or fast-forward) the third-party herdr-app mods listed in `packages.conf` (HERDR_APP_MODS)
#   and link each into ~/.config/herdr-app/mods.
# - This is a standalone task you can run while debugging a specific platform.
# - Uses the same underlying functions as `install.sh` (from `install/utils.sh`).
#
# Usage:
#   ./install/tasks/55_install_herdr_app_mods.sh
#
# Notes:
# - Requires `git`. Runs `herdr-app check` on each link when herdr-app is installed.
# - Runs after stow, so the stowed herdr-app package is in place first.
# - Idempotent: a clone is fast-forwarded, a link into the clone is kept, any other path at the link
#   is left alone and fails the task.
# - herdr-app does not reload a symlinked mod folder: restart herdr-app from a plain terminal to load a change.
# - This task (re-)loads `packages.conf`.

set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/00_common.sh"

main() {
  task_bootstrap

  log "herdr-app: installing mods…"
  install_herdr_app_mods "${HERDR_APP_MODS[@]}"

  log "herdr-app: mod install complete."
}

main "$@"
