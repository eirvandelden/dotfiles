export ZDOTDIR="$HOME/.config/zsh"

# Set default browser for macOS
if [[ "$OSTYPE" == darwin* ]]; then
  export BROWSER='open'
fi

# Editors
export EDITOR='editor'
export VISUAL='editor'
export PAGER='less'

# Language
if [[ -z "$LANG" ]]; then
  export LANG='en_US.UTF-8'
fi

# Ensure path arrays do not contain duplicates
typeset -gU cdpath fpath mailpath path

# A long-running parent (the herdr-app core) can export an FPATH that names a
# directory a zsh upgrade removed. That FPATH also replaces zsh's own function
# directory, so add-zsh-hook, compinit and is-at-least fail to load. Keep only
# existing directories, then add the function directory of the first zsh on PATH.
# That works for Homebrew zsh (<prefix>/share/zsh/functions). Other layouts, such
# as /bin/zsh or Arch, are not covered: their stale-FPATH shells stay broken.
fpath=(${^fpath}(N-/) ${commands[zsh]:A:h:h}/share/zsh/functions(N-/))

# Centralised PATH construction (Homebrew, extras, rv)
source "$ZDOTDIR/paths.zsh"

# Less
export LESS='-F -g -i -M -R -S -w -X -z-4'

# Try both `lesspipe` and `lesspipe.sh` as either might exist
if (( $#commands[(i)lesspipe(|.sh)] )); then
  export LESSOPEN="| /usr/bin/env $commands[(i)lesspipe(|.sh)] %s 2>&-"
fi

# TMPDIR fallback
if [[ ! -d "$TMPDIR" ]]; then
  export TMPDIR="/tmp/$LOGNAME"
  mkdir -p -m 700 "$TMPDIR"
fi

TMPPREFIX="${TMPDIR%/}/zsh"

# GPG agent — only meaningful when a controlling terminal exists.
[[ -t 0 ]] && export GPG_TTY=$(tty)

# Node-build definitions path (macOS only: node-build and chnode are not installed on Linux)
if [[ $OSTYPE == darwin* ]]; then
  export NODE_BUILD_DEFINITIONS="/opt/homebrew/opt/node-build-update-defs/share/node-build"
fi

# Prompt is intentionally loaded from `.zshrc` only to avoid double-loading.
# (Both `.zshenv` and `.zshrc` can be sourced during startup depending on shell type.)
