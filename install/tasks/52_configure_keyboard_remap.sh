#!/usr/bin/env bash
# install/tasks/52_configure_keyboard_remap.sh
#
# Keyboard remap task script (SteamOS only).
#
# Purpose:
# - Make Caps Lock send F13 on every keyboard except the Model 100, so the herdr-app leader
#   works on SteamOS (macOS has the `keyboard-remap` stow package).
# - Layer 1: a udev hwdb file maps the Caps Lock scan code to KEY_F13.
# - Layer 2: the xkb option `fkeys:basic_13-24` makes KEY_F13 the keysym `F13`. Without it
#   xkeyboard-config names the key `XF86Tools` and herdr-app never sees `f13`.
#
# Usage:
#   ./install/tasks/52_configure_keyboard_remap.sh
#
# Notes:
# - Needs sudo for /etc/udev/hwdb.d. HWDB_DIR overrides that directory (used by tests).
# - KDE Plasma reads the option from ~/.config/kxkbrc. Without kreadconfig6/kwriteconfig6 the
#   task warns and leaves the option to KDE's keyboard settings. Log out and in afterwards.
#
# Idempotency:
# - The hwdb file is copied only when it differs. The database is rebuilt on every run, so a
#   rebuild that failed after the copy is retried.
# - The option is added only when missing; other options in kxkbrc stay.

set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/00_common.sh"

XKB_OPTION="fkeys:basic_13-24"

install_hwdb() {
  local source_file="$1" target_dir="${HWDB_DIR:-/etc/udev/hwdb.d}" target
  target="${target_dir}/$(basename "$source_file")"

  if cmp -s "$source_file" "$target" 2>/dev/null; then
    log "keyboard-remap: hwdb file already installed."
  else
    sudo mkdir -p "$target_dir"
    sudo install -m 644 "$source_file" "$target"
    log "keyboard-remap: hwdb file installed."
  fi

  rebuild_hwdb
}

# Runs on every SteamOS run, so a failed rebuild after the copy is retried next time.
rebuild_hwdb() {
  sudo systemd-hwdb update
  sudo udevadm trigger --subsystem-match=input --action=change
}

# Print the Options value with the xkb option added once; keep the options already there.
merged_options() {
  local current="$1"

  case ",${current}," in
    *",${XKB_OPTION},"*) printf '%s' "$current" ;;
    ",,") printf '%s' "$XKB_OPTION" ;;
    *) printf '%s,%s' "$current" "$XKB_OPTION" ;;
  esac
}

set_xkb_option() {
  if ! need_cmd kreadconfig6 || ! need_cmd kwriteconfig6; then
    warn "keyboard-remap: kwriteconfig6 not found. Caps Lock sends XF86Tools until you add ${XKB_OPTION} in KDE's keyboard settings."
    return 0
  fi

  local current merged reset
  current="$(kreadconfig6 --file kxkbrc --group Layout --key Options)"
  reset="$(kreadconfig6 --file kxkbrc --group Layout --key ResetOldOptions)"
  merged="$(merged_options "$current")"

  if [[ "$merged" == "$current" && "$reset" == "true" ]]; then
    log "keyboard-remap: ${XKB_OPTION} already set, skipping."
    return 0
  fi

  kwriteconfig6 --file kxkbrc --group Layout --key Options "$merged"
  kwriteconfig6 --file kxkbrc --group Layout --key ResetOldOptions true
  log "keyboard-remap: ${XKB_OPTION} set. Log out and in to apply it."
}

main() {
  task_bootstrap

  determine_os
  log "os: detected: ${OS:-Unknown}${OS_PRETTY:+ (${OS_PRETTY})}"

  if [[ "${OS:-Unknown}" != "SteamOS" ]]; then
    log "keyboard-remap: not SteamOS, skipping."
    return 0
  fi

  require_cmd cmp sudo
  install_hwdb "$(task__repo_root)/install/hwdb/70-keyboard-remap.hwdb"
  set_xkb_option
}

main "$@"
