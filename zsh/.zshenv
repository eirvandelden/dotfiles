# A long-running parent (the herdr-app core) can export an FPATH that names a
# directory a zsh upgrade removed. That FPATH also replaces zsh's own function
# directory, so add-zsh-hook, compinit and is-at-least fail to load. Keep only
# existing directories, then add the function directory of the first zsh on PATH.
# That works for Homebrew zsh (<prefix>/share/zsh/functions). Other layouts, such
# as /bin/zsh or Arch, are not covered: their stale-FPATH shells stay broken.
typeset -U fpath
fpath=(${^fpath}(N-/) ${commands[zsh]:A:h:h}/share/zsh/functions(N-/))

# Point Zsh to ~/.config/zsh folder
export ZDOTDIR="$HOME/.config/zsh"

# Expose ZDOTDIR to launchd so GUI apps (Conductor, VS Code, etc.) inherit it
# and their terminal-shell-integration wrappers can source the real config.
# macOS only — launchctl does not exist on Linux/SteamOS.
# Skip if already correct so we only spawn launchctl on the first shell per login.
# Use the absolute path /bin/launchctl: this file runs before paths.zsh, and some
# GUI-spawned shells (e.g. Conductor's terminal) start with a PATH that doesn't
# resolve "launchctl" by name yet.
if [[ "$OSTYPE" == darwin* ]]; then
  if [[ "$(/bin/launchctl getenv ZDOTDIR 2>/dev/null)" != "$ZDOTDIR" ]]; then
    /bin/launchctl setenv ZDOTDIR "$ZDOTDIR"
  fi
fi

# Source $ZDOTDIR/.zshenv explicitly to ensure it runs in both login and non-login shells.
# For login shells, zsh auto-loads $ZDOTDIR/.zshenv after reading ~/.zshenv, so there's no
# double-sourcing. For non-login shells (like Ghostty), setting ZDOTDIR in ~/.zshenv may be
# too late for zsh to auto-load $ZDOTDIR/.zshenv, so we source it explicitly here.
# This guard prevents double-sourcing in the unlikely event it's already been loaded.
if [[ -f "$ZDOTDIR/.zshenv" && -z "${ZDOTDIR_LOADED:-}" ]]; then
  export ZDOTDIR_LOADED=1
  source "$ZDOTDIR/.zshenv"
fi

# Note: Do NOT source .zshrc from here.
# When ZDOTDIR is set, zsh will load startup files from $ZDOTDIR automatically.
# Sourcing .zshrc again causes double-loading (and duplicate side effects like repeated 1Password prompts).
