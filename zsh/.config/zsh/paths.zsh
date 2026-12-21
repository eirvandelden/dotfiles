# paths.zsh — single source of truth for PATH construction.
# All PATH modifications go here. rv comes after every other tool; only the
# unlocked codex shim (step 6) goes after it, since that directory holds only codex.
#
# Sourced from .zshenv so it runs for every shell type, including
# non-interactive shells used by editors, IDEs, and AI coding agents.

# 0. Ensure standard system paths are always present, behind everything else.
# Non-login shells (Conductor, editors, CI) may start with a stripped PATH.
# A directory that is already on PATH keeps its place.
for system_dir in /usr/local/bin /usr/bin /bin /usr/sbin /sbin; do
  [[ ":$PATH:" == *":$system_dir:"* ]] || path+=("$system_dir")
done
unset system_dir

# 1. Homebrew (macOS) — must come first so later tools can rely on HOMEBREW_PREFIX. Linux installs its
# packages through Nix (step 1b) and has no Homebrew here.
# brew shellenv prints nothing when PATH already starts with its bin and sbin,
# so give the brew command a PATH without them. The printed PATH line expands
# this shell's own PATH.
if [[ $OSTYPE == darwin* && -z "${HOMEBREW_PREFIX:-}" ]]; then
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(PATH=/usr/bin:/bin /opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(PATH=/usr/bin:/bin /usr/local/bin/brew shellenv)"
  fi
fi

# Puts brew's keg-only curl, then Homebrew's bin and sbin, ahead of the
# system directories. Also runs when a parent shell set HOMEBREW_PREFIX, and
# again from .zprofile after macOS path_helper. rv, chnode and the unlocked
# codex shim come after it, so they stay ahead of Homebrew.
function prepend_homebrew_path() {
  [[ -n "${HOMEBREW_PREFIX:-}" ]] || return 0
  path=("$HOMEBREW_PREFIX/opt/curl/bin" "$HOMEBREW_PREFIX/bin" "$HOMEBREW_PREFIX/sbin" "${path[@]}") # .zshenv sets typeset -U path
}

prepend_homebrew_path

# 1b. Nix (Linux only): the user's profile and the default profile hold every package the installer
# manages. Prepending the bin folders directly, instead of sourcing nix-daemon.sh, keeps child shells
# whose PATH was reset working: that script skips itself once __ETC_PROFILE_NIX_SOURCED is set.
# NIX_DEFAULT_PROFILE lets a test point at a scratch folder. The Nix store is read-only, so global npm
# packages install under $HOME; install/utils.sh `npm_global_prefix` uses the same path.
if [[ $OSTYPE == linux* ]]; then
  for _nix_bin in "${NIX_DEFAULT_PROFILE:-/nix/var/nix/profiles/default}/bin" "$HOME/.nix-profile/bin"; do
    [[ -d "$_nix_bin" ]] && path=("$_nix_bin" "${path[@]}") # .zshenv sets typeset -U path
  done
  unset _nix_bin
  export NPM_CONFIG_PREFIX="$HOME/.local/share/npm"
  path=("$NPM_CONFIG_PREFIX/bin" "${path[@]}")
fi

# 2. Extra PATH entries
export PATH="$PATH:$HOME/.rd/bin:$HOME/.local/bin" # .rd = Rancher Desktop
# QMK's ARM compiler (Keyboardio Model 100). Homebrew installs both kegs keg-only.
for _qmk_bin in "${HOMEBREW_PREFIX:-}"/opt/{arm-none-eabi-gcc@8,arm-none-eabi-binutils}/bin; do
  [[ -d "$_qmk_bin" ]] && path+=("$_qmk_bin")
done
unset _qmk_bin

# 3. SSL certificate configuration (depends on HOMEBREW_PREFIX from step 1; Linux has none)
if [[ -n "${HOMEBREW_PREFIX:-}" ]]; then
  export SSL_CERT_FILE="$HOMEBREW_PREFIX/etc/openssl@3/cert.pem"
fi

# Hook helper is needed here because paths.zsh is sourced from .zshenv.
autoload -Uz add-zsh-hook

# 4. rv (Ruby version manager) — MUST come after every other tool (step 6 adds
# only the codex shim).
# rv shell init prepends Ruby paths to PATH, so anything added after this
# would end up ahead of Ruby and break version management.
# Prints the rv binary: Homebrew's, else the Nix profile's. Fails when there is none.
function find_rv_binary() {
  local candidate
  for candidate in "${HOMEBREW_PREFIX:-/opt/homebrew}/bin/rv" "$HOME/.nix-profile/bin/rv"; do
    [[ -x "$candidate" ]] && { print -r -- "$candidate"; return 0; }
  done
  return 1
}

if _rv_bin="$(find_rv_binary)"; then
  eval "$("$_rv_bin" shell init zsh)"
  # rv's built-in init uses `preexec` which doesn't fire in non-interactive
  # shells (editors, AI agents, CI). Adding `chpwd` ensures rv re-evaluates
  # .ruby-version whenever the working directory changes.
  add-zsh-hook chpwd _rv_autoload_hook
fi
unset _rv_bin

# 5. chnode (Node version manager) — mirrors the rv pattern above.
# Sourced here so non-interactive shells (editors, AI agents, CI) also
# get the correct Node version on startup and on directory change.
# Node version rule, first match wins (deliberately not chnode_auto's, which
# lets ~/.node-version replace the node a parent shell passed down):
#   1. the nearest .node-version above $PWD that is not ~/.node-version
#   2. the CHNODE_ROOT this shell inherited from its parent
#   3. ~/.node-version
# .zprofile puts the selected node back ahead of Homebrew's after path_helper.
if [[ -n "${HOMEBREW_PREFIX:-}" && -f "$HOMEBREW_PREFIX/opt/chnode/share/chnode/chnode.sh" ]]; then
  source "$HOMEBREW_PREFIX/opt/chnode/share/chnode/chnode.sh"
  # chnode.sh already dropped a root it does not know. Not exported: a child
  # shell inherits this shell's current CHNODE_ROOT instead.
  typeset -g _inherited_chnode_root="${CHNODE_ROOT:-}"
  typeset -g _applied_node_source=""

  # Sets REPLY to the version in file $1, without whitespace (a CRLF file
  # leaves a trailing \r) or a leading v. Fails when the file names none.
  function _chnode_file_version() {
    [[ -r "$1" ]] || return 1
    read -r REPLY < "$1"
    REPLY="${REPLY//[[:space:]]/}"
    REPLY="${REPLY#v}"
    [[ -n "$REPLY" ]]
  }

  # Sets REPLY to the nearest project .node-version that names a version, if
  # any; an empty one is skipped, as chnode_auto did. No subshell, so
  # the per-prompt hook stays cheap. -ef: $PWD may spell HOME differently.
  function _chnode_project_file() {
    local dir="$PWD"
    REPLY=""
    while true; do
      if [[ ! "$dir/.node-version" -ef "$HOME/.node-version" ]] && _chnode_file_version "$dir/.node-version"; then
        REPLY="$dir/.node-version"
        return 0
      fi
      [[ -z "$dir" || "$dir" == "/" ]] && return 1
      dir="${dir%/*}"
    done
  }

  # Sets reply to (source, chnode argument) for the rule above.
  function _chnode_wanted_node() {
    local file
    reply=()
    if _chnode_project_file; then
      file="$REPLY"
    elif [[ -n "$_inherited_chnode_root" ]]; then
      reply=("inherited:$_inherited_chnode_root" "${_inherited_chnode_root##*/}")
      return 0
    else
      file="$HOME/.node-version"
    fi
    _chnode_file_version "$file" || return 1
    reply=("$file:$REPLY" "$REPLY")
  }

  # No version source left: undo the node this hook chose, as chnode_auto did.
  # A manual `chnode X` stays, since the hook did not choose it.
  function _chnode_forget_applied_node() {
    [[ -n "$_applied_node_source" ]] || return 0
    _applied_node_source=""
    chnode --reset
  }

  # A manual `chnode X` stays until the version source changes. The helpers
  # write REPLY and reply; the locals keep the shell's own values intact.
  function apply_default_node_version() {
    local REPLY
    local -a reply
    _chnode_wanted_node || { _chnode_forget_applied_node; return 0; }
    [[ "${reply[1]:-}" == "$_applied_node_source" ]] && return 0
    [[ -n "${reply[2]:-}" ]] || return 0

    _applied_node_source="${reply[1]}"
    chnode "${reply[2]}"
  }

  apply_default_node_version
  add-zsh-hook chpwd apply_default_node_version
fi

# 6. After `unlock`, its codex shim goes first (see functions/secrets.zsh), so a
# nested `codex` starts sessions off the shared daemon. .zprofile does this
# again after macOS path_helper reorders PATH in login shells.
if [[ -n "${UNLOCKED_BIN:-}" && -x "$UNLOCKED_BIN/codex" ]]; then
  path=("$UNLOCKED_BIN" "${path[@]}") # .zshenv sets typeset -U path
fi
