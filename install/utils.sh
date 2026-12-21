#!/usr/bin/env bash
# install/utils.sh
#
# Shared utilities for ./install.sh
#
# Strategy (see the dotfiles-maintenance skill, agents/.agents/skills/dotfiles-maintenance/SKILL.md):
# - Idempotent: safe to run repeatedly.
# - Support: macOS, SteamOS (Arch), Debian-based.
# - macOS: Homebrew. SteamOS and Debian: Nix (the package manager) through the flake at the repository
#   root, so nothing the installer does on Linux writes to SteamOS's root partition. Flatpak covers the
#   apps listed in the FLATPAK section of packages.conf.
#
# NOTE: This file is intended to be sourced by install.sh (not executed).

set -euo pipefail

###############################################################################
# Logging / errors
###############################################################################

log()  { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

need_cmd() { command -v "$1" >/dev/null 2>&1; }

require_cmd() {
  local missing=()
  local cmd
  for cmd in "$@"; do
    if ! need_cmd "$cmd"; then
      missing+=("$cmd")
    fi
  done
  if (( ${#missing[@]} > 0 )); then
    die "Missing required command(s): ${missing[*]}"
  fi
}

###############################################################################
# OS detection
###############################################################################
# Exports:
#   OS: macOS | SteamOS | Debian | Unknown
#   OS_KERNEL: uname -s
#   OS_DISTRO_ID: /etc/os-release ID (if present)
#   OS_PRETTY: /etc/os-release PRETTY_NAME (if present)

determine_os() {
  OS_KERNEL="$(uname -s 2>/dev/null || echo Unknown)"
  OS_DISTRO_ID=""
  OS_PRETTY=""
  OS="Unknown"

  if [[ "$OS_KERNEL" == "Darwin" ]]; then
    OS="macOS"
  elif [[ "$OS_KERNEL" == "Linux" ]]; then
    # OS_RELEASE_FILE lets a test reach the SteamOS branch on any Linux host.
    local os_release="${OS_RELEASE_FILE:-/etc/os-release}"
    if [[ -r "$os_release" ]]; then
      # shellcheck disable=SC1090
      . "$os_release"
      OS_DISTRO_ID="${ID:-}"
      OS_PRETTY="${PRETTY_NAME:-}"
    fi

    case "${OS_DISTRO_ID}" in
      steamos|holo|arch)
        OS="SteamOS"
        ;;
      debian|ubuntu|linuxmint|pop|elementary|kali|raspbian)
        OS="Debian"
        ;;
      *)
        # Heuristic fallback
        if need_cmd apt-get || need_cmd apt; then
          OS="Debian"
        elif need_cmd pacman; then
          OS="SteamOS"
        else
          OS="Unknown"
        fi
        ;;
    esac
  fi

  export OS OS_KERNEL OS_DISTRO_ID OS_PRETTY
}

###############################################################################
# Homebrew bootstrap + shellenv
###############################################################################

brew_path_candidates() {
  cat <<'EOF'
/opt/homebrew/bin/brew
/usr/local/bin/brew
/home/linuxbrew/.linuxbrew/bin/brew
EOF
  if [[ -n "${HOME:-}" ]]; then
    printf '%s\n' "${HOME}/.linuxbrew/bin/brew"
  fi
}

brew_shellenv_eval() {
  # Make brew available in the current shell session.
  if need_cmd brew; then
    # shellcheck disable=SC2046
    eval "$(brew shellenv)"
    return 0
  fi

  local candidate
  while IFS= read -r candidate; do
    if [[ -x "$candidate" ]]; then
      # shellcheck disable=SC2046
      eval "$("$candidate" shellenv)"
      return 0
    fi
  done < <(brew_path_candidates)

  return 1
}

install_homebrew_if_missing() {
  if brew_shellenv_eval; then
    return 0
  fi

  log "Installing Homebrew…"
  require_cmd curl /bin/bash

  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  brew_shellenv_eval || die "Homebrew installed but brew is still not available (PATH/shellenv issue)."
}

###############################################################################
# OS prerequisites
###############################################################################

ensure_prereqs_macos() {
  log "Ensuring macOS prerequisites…"
  require_cmd xcode-select

  # If already installed, xcode-select -p succeeds
  if xcode-select -p >/dev/null 2>&1; then
    return 0
  fi

  # Interactive GUI prompt; acceptable for local setup.
  xcode-select --install || true
}

nix_installer_planner() {
  # Usage: nix_installer_planner
  # Prints the Determinate installer planner: steam-deck for SteamOS, linux for every other Linux.
  case "${OS_DISTRO_ID:-}" in
    steamos|holo) printf 'steam-deck\n' ;;
    *) printf 'linux\n' ;;
  esac
}

nix_default_profile() {
  # Usage: nix_default_profile
  # Prints the default Nix profile folder: NIX_DEFAULT_PROFILE when set (tests), else /nix/var/nix/profiles/default.
  printf '%s\n' "${NIX_DEFAULT_PROFILE:-/nix/var/nix/profiles/default}"
}

nix_profile_on_path() {
  # Usage: nix_profile_on_path
  # Linux only (own uname check: it runs before determine_os). Puts the user's Nix profile and the
  # default profile on PATH, so every task, each its own process, finds the Nix tools.
  [[ "$(uname -s 2>/dev/null || true)" == "Linux" ]] || return 0

  local dir
  for dir in "$(nix_default_profile)/bin" "${HOME}/.nix-profile/bin"; do
    if [[ -d "$dir" && ":${PATH}:" != *":${dir}:"* ]]; then
      PATH="${dir}:${PATH}"
    fi
  done
  export PATH
}

ensure_nix() {
  # Usage: ensure_nix
  # Installs Nix with the Determinate installer when the default profile has no nix. Needs curl.
  if [[ -x "$(nix_default_profile)/bin/nix" ]]; then
    return 0
  fi

  need_cmd curl || die "install curl first, then run the installer again."

  local planner installer
  planner="$(nix_installer_planner)"
  installer="$(mktemp)"
  log "nix: installing with the Determinate installer (${planner} planner)…"
  if ! { curl --proto '=https' --tlsv1.2 -fsSL -o "$installer" https://install.determinate.systems/nix \
    && sh "$installer" install "$planner" --no-confirm; }; then
    rm -f "$installer"
    die "the Nix installer failed."
  fi
  rm -f "$installer"

  nix_profile_on_path
  [[ -x "$(nix_default_profile)/bin/nix" ]] || die "Nix installed but nix is still not available."
}

nix_daemon_ready() {
  # Usage: nix_daemon_ready
  if ! { need_cmd systemctl && systemctl is-active --quiet nix-daemon.socket; }; then
    die "the Nix daemon is not running. Run: sudo systemctl enable --now nix-daemon.socket"
  fi
}

ensure_prereqs_linux() {
  # Usage: ensure_prereqs_linux
  # SteamOS and Debian: Nix only. Writes nothing to the root partition.
  log "Ensuring Linux prerequisites (Nix)…"

  if [[ "${OS:-Unknown}" == "Debian" ]]; then
    if ! { need_cmd zsh && need_cmd curl; }; then
      die "install zsh and curl first (sudo apt-get install zsh curl)."
    fi
  fi

  ensure_nix
  nix_daemon_ready
}

ensure_prereqs() {
  case "${OS:-Unknown}" in
    macOS)  ensure_prereqs_macos ;;
    SteamOS|Debian) ensure_prereqs_linux ;;
    *) die "Unsupported OS for prerequisites: ${OS:-Unknown}" ;;
  esac
}

###############################################################################
# Package installation helpers
###############################################################################

brew_is_formula_installed() {
  brew list --formula -1 "$1" &>/dev/null
}

brew_is_cask_installed() {
  brew list --cask -1 "$1" &>/dev/null
}

brew_tap_one() {
  # Usage: brew_tap_one <tap>
  # Taps a Homebrew tap if not already tapped.
  local tap="$1"

  if brew tap | grep -x "$tap" >/dev/null; then
    return 0
  fi

  log "brew: tapping: $tap"
  brew tap "$tap"
}

brew_install_one() {
  # Best-effort: try as formula first, then as cask on macOS only.
  local name="$1"

  if brew_is_formula_installed "$name"; then
    return 0
  fi

  # On macOS, support casks in BREW_MACOS, but we won't guess here unless formula install fails.
  if brew install "$name" >/dev/null 2>&1; then
    return 0
  fi

  if [[ "${OS:-Unknown}" == "macOS" ]]; then
    if brew_is_cask_installed "$name"; then
      return 0
    fi
    brew install --cask "$name"
    return 0
  fi

  return 1
}

install_brew_taps() {
  # Usage: install_brew_taps "${BREW_TAPS[@]}"
  require_cmd brew

  local taps=("$@")
  local tap
  for tap in "${taps[@]}"; do
    [[ -z "$tap" ]] && continue
    brew_tap_one "$tap"
  done
}

install_brew_packages() {
  # Usage: install_brew_packages "${BREW[@]}"
  require_cmd brew

  local pkgs=("$@")
  local pkg
  for pkg in "${pkgs[@]}"; do
    [[ -z "$pkg" ]] && continue

    if brew_is_formula_installed "$pkg" || brew_is_cask_installed "$pkg"; then
      log "brew: already installed: $pkg"
      continue
    fi

    log "brew: installing: $pkg"
    if ! brew_install_one "$pkg"; then
      die "brew could not install '$pkg' (consider moving it to BREW_MACOS)"
    fi
  done
}

###############################################################################
# Nix packages (Linux)
###############################################################################
#
# One flake at the repository root holds every Linux package; `nix profile` installs it as the
# element "dotfiles". Flatpak (FLATPAK list) covers the GUI apps.

nix_flake_tracked() {
  # Usage: nix_flake_tracked <repo root>
  # A flake sees only files git tracks, so an untracked flake file would be missing from the build.
  git -C "$1" ls-files --error-unmatch flake.nix flake.lock nix/packages.json nix/rv.nix >/dev/null 2>&1 ||
    die "flake.nix, flake.lock, nix/packages.json or nix/rv.nix is not tracked by git. Run: git -C $1 add flake.nix flake.lock nix"
}

nix_profile_element_source() {
  # Usage: nix_profile_element_source <name>
  # Prints the checkout the profile element came from (its originalUrl, without git+file:// or a query),
  # or nothing when the profile has no such element. Without an element no JSON parser is needed.
  local name="$1" listing url
  listing="$(nix profile list --json)"
  grep -q "\"${name}\"" <<<"$listing" || return 0

  url="$(printf '%s' "$listing" | jq -r --arg name "$name" '.elements[$name].originalUrl // empty')"
  url="${url#git+}"
  url="${url#file://}"
  printf '%s\n' "${url%%\?*}"
}

nix_profile_sync() {
  # Usage: nix_profile_sync <repo root>
  # Adds the flake's "dotfiles" package environment to the profile, or upgrades it. Dies on an element
  # that came from another checkout (such as a removed worktree), leaving the profile unchanged.
  local root="$1" source
  source="$(nix_profile_element_source dotfiles)"

  if [[ -z "$source" ]]; then
    log "nix: adding the dotfiles package environment"
    nix profile add "${root}#dotfiles"
  elif [[ "$source" == "$root" ]]; then
    log "nix: upgrading the dotfiles package environment"
    nix profile upgrade dotfiles
  else
    die "the profile element dotfiles came from ${source}, not ${root}. Run: nix profile remove dotfiles, then run the installer again."
  fi
}

npm_global_prefix() {
  # Usage: npm_global_prefix
  # The Nix store is read-only, so global npm packages install under $HOME. paths.zsh uses the same path.
  printf '%s\n' "${HOME}/.local/share/npm"
}

flatpak_is_installed() {
  # Usage: flatpak_is_installed <app-id>
  # True for an app installed for the user or system-wide.
  flatpak info --user "$1" >/dev/null 2>&1 || flatpak info --system "$1" >/dev/null 2>&1
}

ensure_flathub_remote() {
  # Add flathub remote for the current user if missing.
  # This is safe/idempotent.
  require_cmd flatpak
  if flatpak remotes --user 2>/dev/null | grep -x "flathub" >/dev/null; then
    return 0
  fi
  log "flatpak: adding flathub remote (user)…"
  flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
}

install_flatpak_packages() {
  # Usage: install_flatpak_packages "${FLATPAK[@]}"
  # Linux only (SteamOS + Debian). Skips on macOS.
  [[ "${OS:-Unknown}" != "macOS" ]] || return 0

  local pkgs=("$@")
  if (( ${#pkgs[@]} == 0 )); then
    return 0
  fi

  if ! need_cmd flatpak; then
    warn "flatpak not found; skipping FLATPAK packages."
    return 0
  fi

  ensure_flathub_remote

  local pkg
  for pkg in "${pkgs[@]}"; do
    [[ -z "$pkg" ]] && continue

    if flatpak_is_installed "$pkg"; then
      log "flatpak: already installed: $pkg"
      continue
    fi

    log "flatpak: installing: $pkg"
    flatpak install --user --noninteractive --or-update flathub "$pkg"
  done
}

###############################################################################
# Runtime installs (Ruby via rv + Node)
###############################################################################

read_version_file() {
  local path="$1"
  [[ -f "$path" ]] || die "Version file not found: $path"
  local version
  version="$(tr -d ' \t\r\n' <"$path")"
  [[ -n "$version" ]] || die "Version file is empty: $path"
  printf '%s' "$version"
}

rv_is_ruby_installed() {
  # Usage: rv_is_ruby_installed <version>
  #
  # rv outputs rows like:
  #   ruby-3.4.8          [installed] /.../bin/ruby
  #   ruby-3.2.9          [available]
  # and may prefix the active version with '*'.
  #
  # We consider a version installed if there's a line whose first column matches
  # either:
  # - ruby-<version>
  # - <version>
  # and that line contains "[installed]".
  local version="$1"
  local v_escaped
  v_escaped="$(printf '%s' "$version" | sed 's/[.[\*^$()+?{|\\]/\\&/g')"

  rv ruby list 2>/dev/null | tr -d '\r' | grep -E "^[[:space:]]*\*?[[:space:]]*(ruby-)?${v_escaped}[[:space:]]+\\[installed\\]([[:space:]]|$)" >/dev/null
}

install_ruby_runtime() {
  local version_file="${1:-ruby/.ruby-version}"
  require_cmd rv

  local version
  version="$(read_version_file "$version_file")"
  # Accept both "3.x.y" and "ruby-3.x.y" formats.
  version="${version#ruby-}"

  if rv_is_ruby_installed "$version"; then
    log "ruby: already installed via rv: ${version}"
    return 0
  fi

  log "ruby: installing via rv: ${version}"
  rv ruby install "$version"

  log "ruby: installed via rv: ${version}"
}

node_prefix_for() {
  local version="$1"
  printf '%s' "${HOME}/.nodes/node-${version}"
}

node_is_installed() {
  local prefix="$1"
  [[ -L "$prefix" ]] || return 1
  [[ "$(readlink "$prefix")" == "$(brew --prefix node)" ]] || return 1
  "${prefix}/bin/node" --version >/dev/null 2>&1
}

node_major_matches_brew() {
  local requested="${1#v}" brew_version
  brew_version="$("$(brew --prefix node)/bin/node" --version)" || return 1
  brew_version="${brew_version#v}"
  [[ "${requested%%.*}" == "${brew_version%%.*}" ]]
}

node_ensure_brew_formula() {
  brew list --formula node >/dev/null 2>&1 && return 0
  log "node: installing the brew formula"
  brew install node || die "brew install node failed"
}

install_node_runtime() {
  local version_file="${1:-node/.node-version}"
  require_cmd brew

  local version prefix
  version="$(read_version_file "$version_file")"
  prefix="$(node_prefix_for "$version")"

  if node_is_installed "$prefix"; then
    node_major_matches_brew "$version" || die "node: requested ${version}, but brew provides $("$(brew --prefix node)/bin/node" --version)"
    log "node: already installed: ${version} (${prefix})"
    return 0
  fi

  if [[ -L "$prefix" && "$(readlink "$prefix")" == "$(brew --prefix node)" ]]; then
    brew list --formula node >/dev/null 2>&1 &&
      die "node: ${prefix} links to brew's node, but it does not run; run \`brew reinstall node\`"
    die "node: ${prefix} links to brew's node, but the formula is not installed; run \`brew install node\`"
  fi

  if [[ -e "$prefix" || -L "$prefix" ]]; then
    die "node: ${prefix} exists and is not a link to brew's node; remove it first"
  fi

  node_ensure_brew_formula
  node_major_matches_brew "$version" || die "node: requested ${version}, but brew provides $("$(brew --prefix node)/bin/node" --version)"

  log "node: linking brew's node as ${version} (prefix: ${prefix})"
  mkdir -p "$(dirname "$prefix")"
  ln -s "$(brew --prefix node)" "$prefix"

  log "node: installed: ${version} (${prefix})"
}

ensure_node_runtime() {
  # Usage: ensure_node_runtime <version file>
  # macOS: links brew's node. Linux: node comes from the Nix profile, so only check its major version.
  local version_file="${1:-node/.node-version}"

  if [[ "${OS:-Unknown}" == "macOS" ]]; then
    install_node_runtime "$version_file"
    return 0
  fi

  local wanted actual
  wanted="$(read_version_file "$version_file")"
  wanted="${wanted#v}"
  need_cmd node || die "node: not found. The Nix profile provides it; run ./install/tasks/21_install_nix_packages.sh."
  actual="$(node --version)"
  actual="${actual#v}"

  if [[ "${wanted%%.*}" != "${actual%%.*}" ]]; then
    die "node: ${version_file} asks for ${wanted}, but the Nix profile provides ${actual}. Change nodejs_26 in nix/packages.json."
  fi
  log "node: provided by the Nix profile: v${actual}"
}

###############################################################################
# Language packages (Ruby gems + npm globals)
###############################################################################

rv_ruby_on_path() {
  # Usage: rv_ruby_on_path
  # A fresh run from bash has no zsh parent to put rv's Ruby on PATH. When gem is missing, ask rv for
  # its default Ruby's environment.
  need_cmd gem && return 0
  need_cmd rv || return 0
  eval "$(rv shell env bash)"
}

install_ruby_gems() {
  # Installs into whatever `gem` is on PATH (the active Ruby).
  # You should ensure your shell points to the Ruby you want before running, or
  # adjust install.sh to export PATH to the installed Ruby prefix.
  require_cmd gem

  log "gem: updating RubyGems (best-effort)…"
  gem update --system || warn "gem update --system failed; continuing."

  local gems=("$@")
  local g
  for g in "${gems[@]}"; do
    [[ -z "$g" ]] && continue
    if gem list -i "$g" >/dev/null 2>&1; then
      log "gem: already installed: $g"
    else
      log "gem: installing: $g"
      gem install "$g"
    fi
  done
}

install_npm_packages() {
  require_cmd npm

  local pkgs=("$@")
  local p
  for p in "${pkgs[@]}"; do
    [[ -z "$p" ]] && continue
    if npm -g ls --depth=0 "$p" >/dev/null 2>&1; then
      log "npm: already installed: $p"
    else
      log "npm: installing: $p"
      npm install -g "$p"
    fi
  done
}

###############################################################################
# GitHub CLI extensions
###############################################################################

gh_extension_is_installed() {
  # Usage: gh_extension_is_installed <owner/repo>
  gh extension list 2>/dev/null | awk -F'\t' '{print $2}' | grep -x "$1" >/dev/null
}

install_gh_extensions() {
  # Usage: install_gh_extensions "${GH_EXTENSIONS[@]}"
  require_cmd gh

  local extensions=("$@")
  local ext
  for ext in "${extensions[@]}"; do
    [[ -z "$ext" ]] && continue

    if gh_extension_is_installed "$ext"; then
      log "gh extension: already installed: $ext"
      continue
    fi

    # gh_extension_is_installed needs `gh extension list`, which needs
    # authentication. Unauthenticated, it always reports false, so this
    # line does not claim "installing": `gh extension install` itself is
    # a no-op with its own message when the extension is already there.
    log "gh extension: ensuring installed: $ext"
    gh extension install "$ext"
  done
}

###############################################################################
# herdr-app mods
###############################################################################

herdr_app_mod_link_ok() {
  # Usage: herdr_app_mod_link_ok <link> <mods dir>
  # True when <link> is free, or is already a link into <mods dir>. Anything else is not ours to replace.
  local link="$1" mods_dir="$2"
  [[ -e "$link" || -L "$link" ]] || return 0
  [[ -L "$link" && "$(readlink "$link")" == "$mods_dir"/* ]]
}

herdr_app_mod_pin() {
  # Usage: herdr_app_mod_pin <repo dir> <tag>   (detached at the tag; fetches only when the tag is not local)
  local repo_dir="$1" tag="$2" target
  if ! target="$(git -C "$repo_dir" rev-parse -q --verify "refs/tags/$tag^{commit}")"; then
    git -C "$repo_dir" fetch --quiet --tags --force origin
    target="$(git -C "$repo_dir" rev-parse -q --verify "refs/tags/$tag^{commit}")" ||
      die "herdr-app: $(basename "$(dirname "$repo_dir")")/$(basename "$repo_dir") has no tag $tag"
  fi
  if [[ "$(git -C "$repo_dir" rev-parse HEAD)" == "$target" ]] && ! git -C "$repo_dir" symbolic-ref -q HEAD >/dev/null; then
    return 0
  fi
  git -C "$repo_dir" checkout --quiet --detach "$target"
}

herdr_app_mod_sync() {
  # Usage: herdr_app_mod_sync <repo dir> <repo url> [tag]
  # Clones when missing. With a tag the clone stays detached there and is never pulled. Without one, a
  # detached clone returns to the default branch, then fast-forwards.
  local repo_dir="$1" url="$2" tag="${3:-}" fresh=false default_branch
  if [[ ! -d "$repo_dir/.git" ]]; then
    fresh=true
    mkdir -p "$(dirname "$repo_dir")"
    git clone --quiet "$url" "$repo_dir"
  fi
  if [[ -n "$tag" ]]; then
    herdr_app_mod_pin "$repo_dir" "$tag"
    return 0
  fi
  if [[ "$fresh" == true ]]; then
    return 0
  fi
  if ! git -C "$repo_dir" symbolic-ref -q HEAD >/dev/null; then
    default_branch="$(git -C "$repo_dir" symbolic-ref --short refs/remotes/origin/HEAD)"
    git -C "$repo_dir" checkout --quiet "${default_branch#origin/}"
  fi
  git -C "$repo_dir" pull --quiet --ff-only
}

herdr_app_mod_was() {
  # Usage: herdr_app_mod_was <clone dir>   (the release tag a detached HEAD sits on; else the short commit)
  # A release tag is a tag with a dot. Prints nothing without a clone.
  [[ -d "$1/.git" ]] || return 0
  if git -C "$1" symbolic-ref -q HEAD >/dev/null; then
    git -C "$1" rev-parse --short HEAD
  else
    git -C "$1" describe --tags --exact-match --match '*.*' 2>/dev/null || git -C "$1" rev-parse --short HEAD
  fi
}

herdr_app_mod_detached() {
  # Usage: herdr_app_mod_detached <clone dir>   (prints yes when the clone sits on a detached HEAD; call before the sync)
  [[ -d "$1/.git" ]] || return 0
  git -C "$1" symbolic-ref -q HEAD >/dev/null || echo yes
}

herdr_app_mod_state() {
  # Usage: herdr_app_mod_state <clone dir> <was> <tag> [detached]   (after the sync: cloned|kept|moved|pulled)
  local dir="$1" was="$2" tag="${3:-}" detached="${4:-}" before
  [[ -n "$was" ]] || { echo cloned; return 0; }
  before="$(git -C "$dir" rev-parse -q --verify "$was^{commit}" || true)"
  if [[ "$before" == "$(git -C "$dir" rev-parse HEAD)" ]]; then
    echo kept
  elif [[ -n "$tag" || -n "$detached" ]]; then
    echo moved
  else
    echo pulled
  fi
}

herdr_app_pins_agree() {
  # Usage: herdr_app_pins_agree <entry>...   (mod and layout entries; dies when one repository has two pins)
  local entry spec repo pin i count=0
  local seen_repos=() seen_pins=()
  for entry in "$@"; do
    [[ -z "$entry" ]] && continue
    spec="${entry#*=}"
    spec="${spec%%:*}"
    repo="${spec%%@*}"
    pin=""
    [[ "$spec" == *@* ]] && pin="${spec#*@}"
    for ((i = 0; i < count; i++)); do
      if [[ "${seen_repos[$i]}" == "$repo" && "${seen_pins[$i]}" != "$pin" ]]; then
        die "herdr-app: $repo is pinned at both '${seen_pins[$i]:-none}' and '${pin:-none}'; use one pin"
      fi
    done
    seen_repos[count]="$repo"
    seen_pins[count]="$pin"
    count=$((count + 1))
  done
}

herdr_app_mod_check() {
  # Usage: herdr_app_mod_check <name> <link> <clone dir> <cloned|pulled|moved|kept> [was] [tag]
  if ! command -v herdr-app >/dev/null 2>&1; then
    log "herdr-app mod: herdr-app is not installed, skipping the check of $1."
    return 0
  fi
  herdr-app check "$2" || herdr_app_mod_check_failed "$1" "$3" "$4" "${5:-}" "${6:-}"
}

herdr_app_mod_moved_advice() {
  # Usage: herdr_app_mod_moved_advice <clone dir> [was] [tag]   (a pin takes only a tag and the next run re-pins)
  if [[ -n "${2:-}" ]] && git -C "$1" rev-parse -q --verify "refs/tags/$2" >/dev/null; then
    echo "Set the pin back to $2 in packages.conf and run the task again."
  elif [[ -n "${3:-}" ]]; then
    echo "Remove the pin from packages.conf and run the task again."
  else
    echo "Go back with: git -C $1 checkout ${2:-the earlier commit}."
  fi
}

herdr_app_mod_check_failed() {
  # Usage: herdr_app_mod_check_failed <name> <clone dir> <cloned|pulled|moved|kept> [was] [tag]
  local advice="Remove the link and the clone $2 to undo it."
  case "$3" in
    pulled) advice="Roll back with: git -C $2 reset --hard ORIG_HEAD" ;;
    moved) advice="$(herdr_app_mod_moved_advice "$2" "${4:-}" "${5:-}")" ;;
    kept) advice="The clone did not move in this run." ;;
  esac
  die "herdr-app mod: herdr-app check failed for $1. The link now points at the failed version, so a restart can load it. $advice If a restart loaded it, ctrl-shift-l switches the layout back."
}

install_herdr_app_mods() {
  # Usage: install_herdr_app_mods "${HERDR_APP_MODS[@]}"   (items are <name>=<owner>/<repo>[@X.Y.Z]:<path in repo>)
  # HERDR_APP_MODS_GIT_BASE (default https://github.com) and HERDR_APP_MODS_DIR (default
  # ~/.local/share/herdr-app-mods) let a test use a local repository. Links go in $HERDR_APP_HOME/mods
  # (default ~/.config/herdr-app/mods).
  require_cmd git

  local base="${HERDR_APP_MODS_GIT_BASE:-https://github.com}"
  local mods_dir="${HERDR_APP_MODS_DIR:-$HOME/.local/share/herdr-app-mods}"
  local links_dir="${HERDR_APP_HOME:-$HOME/.config/herdr-app}/mods"
  local entry name rest repo tag path link was detached state
  for entry in "$@"; do
    [[ -z "$entry" ]] && continue
    [[ "$entry" == *=*/*:* ]] || die "herdr-app mod: expected <name>=<owner>/<repo>[@X.Y.Z]:<path>, got: $entry"
    name="${entry%%=*}"
    rest="${entry#*=}"
    repo="${rest%%:*}"
    path="${rest#*:}"
    tag=""
    if [[ "$repo" == *@* ]]; then
      tag="${repo#*@}"
      repo="${repo%%@*}"
    fi
    link="$links_dir/$name"

    herdr_app_mod_link_ok "$link" "$mods_dir" || die "herdr-app mod: $link is not a link into $mods_dir; leaving it alone"

    was="$(herdr_app_mod_was "$mods_dir/$repo")"
    detached="$(herdr_app_mod_detached "$mods_dir/$repo")"
    log "herdr-app mod: syncing $name from $repo${tag:+ at $tag}"
    herdr_app_mod_sync "$mods_dir/$repo" "$base/$repo" "$tag"
    state="$(herdr_app_mod_state "$mods_dir/$repo" "$was" "$tag" "$detached")"
    [[ -d "$mods_dir/$repo/$path" ]] || die "herdr-app mod: $repo has no folder $path"
    mkdir -p "$links_dir"
    ln -sfn "$mods_dir/$repo/$path" "$link"
    herdr_app_mod_check "$name" "$link" "$mods_dir/$repo" "$state" "$was" "$tag"
  done

  log "herdr-app mod: restart herdr-app from a plain terminal to load a changed mod."
}

install_herdr_app_layouts() {
  # Usage: install_herdr_app_layouts "${HERDR_APP_LAYOUTS[@]}"   (items are <name>=<owner>/<repo>[@X.Y.Z])
  # Links layouts/<name>.json and every mods/* folder of the repository into the herdr-app home. The
  # clones folder and the git base are the same as for install_herdr_app_mods.
  require_cmd git

  local base="${HERDR_APP_MODS_GIT_BASE:-https://github.com}"
  local mods_dir="${HERDR_APP_MODS_DIR:-$HOME/.local/share/herdr-app-mods}"
  local home_dir="${HERDR_APP_HOME:-$HOME/.config/herdr-app}"
  local entry name repo tag clone layout_link folder mod was detached state
  for entry in "$@"; do
    [[ -z "$entry" ]] && continue
    [[ "$entry" == *=*/* && "$entry" != *:* ]] || die "herdr-app layout: expected <name>=<owner>/<repo>[@X.Y.Z], got: $entry"
    name="${entry%%=*}"
    repo="${entry#*=}"
    tag=""
    if [[ "$repo" == *@* ]]; then
      tag="${repo#*@}"
      repo="${repo%%@*}"
    fi
    clone="$mods_dir/$repo"
    layout_link="$home_dir/layouts/$name.json"

    herdr_app_mod_link_ok "$layout_link" "$mods_dir" || die "herdr-app layout: $layout_link is not a link into $mods_dir; leaving it alone"

    was="$(herdr_app_mod_was "$clone")"
    detached="$(herdr_app_mod_detached "$clone")"
    log "herdr-app layout: syncing $name from $repo${tag:+ at $tag}"
    herdr_app_mod_sync "$clone" "$base/$repo" "$tag"
    state="$(herdr_app_mod_state "$clone" "$was" "$tag" "$detached")"
    [[ -f "$clone/layouts/$name.json" ]] || die "herdr-app layout: $repo has no file layouts/$name.json"

    for folder in "$clone"/mods/*/; do
      [[ -d "$folder" ]] || continue
      mod="$(basename "$folder")"
      herdr_app_mod_link_ok "$home_dir/mods/$mod" "$mods_dir" ||
        die "herdr-app layout: $home_dir/mods/$mod is not a link into $mods_dir; leaving it alone"
    done

    mkdir -p "$home_dir/layouts" "$home_dir/mods"
    ln -sfn "$clone/layouts/$name.json" "$layout_link"
    for folder in "$clone"/mods/*/; do
      [[ -d "$folder" ]] || continue
      mod="$(basename "$folder")"
      ln -sfn "${folder%/}" "$home_dir/mods/$mod"
      herdr_app_mod_check "$mod" "$home_dir/mods/$mod" "$clone" "$state" "$was" "$tag"
    done
  done

  log "herdr-app layout: restart herdr-app from a plain terminal to load a changed layout."
}

###############################################################################
# Stow configuration
###############################################################################

stow_shares_target_directory() {
  # A package "shares" when a second dotfiles repo installs into the same
  # directory. Listed in STOW_SHARED by the packages.conf that owns the package.
  local app="$1"

  declare -p STOW_SHARED >/dev/null 2>&1 || return 1

  local shared
  for shared in "${STOW_SHARED[@]}"; do
    [[ "$shared" == "$app" ]] && return 0
  done
  return 1
}

stow_configure() {
  # Usage: stow_configure <stow_root_dir> "${STOW[@]}"
  local stow_dir="$1"
  shift || true

  require_cmd stow

  [[ -d "$stow_dir" ]] || die "Stow directory not found: $stow_dir"

  local apps=("$@")
  local app
  for app in "${apps[@]}"; do
    [[ -z "$app" ]] && continue
    [[ -d "${stow_dir}/${app}" ]] || die "Stow package not found: ${stow_dir}/${app}"

    local options=(--restow)
    if stow_shares_target_directory "$app"; then
      # Without this, the first repo to run claims the whole shared directory as
      # one symlink and the second repo aborts with a conflict.
      options+=(--no-folding)
      log "stow: applying: $app (shared directory, linking file by file)"
    else
      log "stow: applying: $app"
    fi

    stow --dir "$stow_dir" --target "$HOME" "${options[@]}" "$app"
  done
}
