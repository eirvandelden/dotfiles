# ~/.config/zsh/environment.zsh

export RUBY_CONFIGURE_OPTS="--enable-yjit --with-jemalloc --disable-install-doc"

# Native extensions (Ruby gems, etc.) build against Homebrew keg flags on macOS. On Linux the Nix gcc in the
# profile finds its own headers, so none of these are set.
if [[ -n "${HOMEBREW_PREFIX:-}" ]]; then
  # Append paths instead of overwriting so multiple deps can coexist.
  export CPPFLAGS="-I$HOMEBREW_PREFIX/opt/jemalloc/include ${CPPFLAGS:-}"
  export LDFLAGS="-L$HOMEBREW_PREFIX/opt/jemalloc/lib ${LDFLAGS:-}"

  # OpenSSL (needed for gems like trilogy)
  export OPENSSL_DIR="$HOMEBREW_PREFIX/opt/openssl@3"
  export CPPFLAGS="-I$OPENSSL_DIR/include ${CPPFLAGS:-}"
  export LDFLAGS="-L$OPENSSL_DIR/lib ${LDFLAGS:-}"
  export PKG_CONFIG_PATH="$OPENSSL_DIR/lib/pkgconfig:${PKG_CONFIG_PATH:-}"

  ## SQLite3
  # For compilers to find sqlite you may need to set:
  export CPPFLAGS="-I$HOMEBREW_PREFIX/opt/sqlite/include ${CPPFLAGS:-}"
  export LDFLAGS="-L$HOMEBREW_PREFIX/opt/sqlite/lib ${LDFLAGS:-}"

  # For pkg-config to find sqlite you may need to set:
  export PKG_CONFIG_PATH="$HOMEBREW_PREFIX/opt/sqlite/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
fi

export OBJC_DISABLE_INITIALIZE_FORK_SAFETY=YES
export DISABLE_SPRING=true

# configure ssh config file
export SSH_CONFIG_FILE="$HOME/.config/ssh/config"

# 1Password
# configure 1password ssh-agent to access configured keys
if [[ $OSTYPE == darwin* ]]; then
  export SSH_AUTH_SOCK=~/Library/Group\ Containers/2BUA8C4S2C.com.1password/t/agent.sock
else
  # Linux: the 1Password app (Flatpak or native) exposes the agent socket once its SSH agent is on.
  for _op_socket in "$HOME/.1password/agent.sock" "$HOME/.var/app/com.onepassword.OnePassword/.1password/agent.sock"; do
    if [[ -S "$_op_socket" ]]; then
      export SSH_AUTH_SOCK="$_op_socket"
      break
    fi
  done
  unset _op_socket
fi

# Add plugins (idempotent; prevents duplicate approval prompts when init files get sourced twice)
if [[ -z "${__OP_PLUGINS_LOADED:-}" ]]; then
  __OP_PLUGINS_LOADED=1
  export __OP_PLUGINS_LOADED

  if [[ -f "$HOME/.config/op/plugins.sh" ]]; then
    source "$HOME/.config/op/plugins.sh"
  fi
fi

# Ruby
## rv completions (interactive shells only; init is in paths.zsh)
if (( ${+commands[rv]} )); then
  eval "$(rv shell completions zsh)"
fi

## Determinate's /etc/zsh/zshrc hook puts the Nix profile ahead of everything after zshenv ran. rv's Ruby
## goes back in front, so `ruby` and `gem` stay rv's.
if [[ $OSTYPE == linux* ]] && (( ${+functions[find_rv_binary]} )) && _rv_bin="$(find_rv_binary)"; then
  eval "$("$_rv_bin" shell env zsh)"
fi
unset _rv_bin

## Add trusted ./bin for safe projects
function set_local_bin_path() {
  local cleaned
  cleaned="${1:-""}$(echo "$PATH" | sed -e 's,[^:]*\.git/[^:]*bin:,,g')"
  export PATH="$cleaned"
}

function add_trusted_local_bin_to_path() {
  if [[ -d "$PWD/.git/safe" ]]; then
    set_local_bin_path "$PWD/.git/safe/../../bin:"
  fi
}

if [[ -n "$ZSH_VERSION" && "$preexec_functions" != *add_trusted_local_bin_to_path* ]]; then
  preexec_functions+=("add_trusted_local_bin_to_path")
fi

# Nix (macOS: Determinate's script sets the daemon environment; on Linux paths.zsh puts the profile on PATH)
if [[ $OSTYPE == darwin* && -f '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]]; then
  source '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
fi

# direnv
if command -v direnv > /dev/null 2>&1; then
  eval "$(direnv hook zsh)"
fi

# nix-direnv (caches flake evaluations so `cd` stays instant)
if [[ -f "${XDG_DATA_HOME:-$HOME/.local/share}/nix-direnv/direnvrc" ]]; then
  source "${XDG_DATA_HOME:-$HOME/.local/share}/nix-direnv/direnvrc"
elif [[ -f "$HOME/.nix-profile/share/nix-direnv/direnvrc" ]]; then
  source "$HOME/.nix-profile/share/nix-direnv/direnvrc"
fi

# Javascript
## chnode — precmd hook for interactive shells (init is in paths.zsh)
if (( ${+functions[apply_default_node_version]} )) && [[ "${precmd_functions[*]}" != *"apply_default_node_version"* ]]; then
  precmd_functions+=(apply_default_node_version)
fi

# Databases
export MYSQL_HISTFILE="$HOME/.local/state/mysql/history"
