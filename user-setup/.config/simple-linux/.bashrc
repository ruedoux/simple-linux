# shellcheck shell=bash

# Fix environment when su is used without '-' (preserves calling user's HOME)
_CURRENT_USER="$(id -un 2>/dev/null)"
_CURRENT_HOME="$(getent passwd "$_CURRENT_USER" 2>/dev/null | cut -d: -f6)"
if [ -n "$_CURRENT_HOME" ] && [ "$HOME" != "$_CURRENT_HOME" ]; then
    export HOME="$_CURRENT_HOME"
    cd "$HOME" 2>/dev/null || true
fi
unset _CURRENT_USER _CURRENT_HOME

# Reset XDG vars only when they don't match the current $HOME
# (Hyprland's env.lua sets them session-wide; su inherits them cross-user)
if [[ "${XDG_CACHE_HOME:-}"  != "$HOME/.cache"       ]]; then export XDG_CACHE_HOME="$HOME/.cache";       fi
if [[ "${XDG_CONFIG_HOME:-}" != "$HOME/.config"      ]]; then export XDG_CONFIG_HOME="$HOME/.config";      fi
if [[ "${XDG_DATA_HOME:-}"   != "$HOME/.local/share"  ]]; then export XDG_DATA_HOME="$HOME/.local/share";   fi
if [[ "${XDG_STATE_HOME:-}"  != "$HOME/.local/state"  ]]; then export XDG_STATE_HOME="$HOME/.local/state";  fi

[[ $- != *i* ]] && return

# Plain prompt, used only until oh-my-posh is installed
PS1='[\u@\h \W]\$ '

[ -f /usr/share/bash-completion/bash_completion ] && . /usr/share/bash-completion/bash_completion

# SHELL
export HISTFILESIZE=10000
export HISTSIZE=500
export HISTTIMEFORMAT="%F %T "
export HISTCONTROL=erasedups:ignoredups:ignorespace
shopt -s histappend
PROMPT_COMMAND='history -a'

bind "set completion-ignore-case on"
bind "set show-all-if-ambiguous On"
bind "set bell-style none"

eval "$(dircolors -b)"

# ALIASES
alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias ll='ls -Flah'
cd() { builtin cd "$@" && ls -a; }
alias cp='cp -i'
alias mv='mv -i'
alias cls='clear'
alias home='cd ~'
alias cd..='cd ..'
alias ..='cd ..'

# FUNCTIONS
extract() {
  local archive
  for archive in "$@"; do
    if [ ! -f "$archive" ]; then
      echo "'$archive' is not a valid file!"
      continue
    fi

    case "$archive" in
      *.tar|*.tar.*|*.tgz|*.tbz2) tar xvf "$archive" ;;
      *.gz|*.Z) gunzip "$archive" ;;
      *.bz2) bunzip2 "$archive" ;;
      *.zip) unzip "$archive" ;;
      *.rar) rar x "$archive" ;;
      *.7z) 7z x "$archive" ;;
      *) echo "don't know how to extract '$archive'..." ;;
    esac
  done
}

# Runs yazi, then moves the shell to the directory it was closed in
y() {
  local tmp cwd
  tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
  command yazi "$@" --cwd-file="$tmp"
  IFS= read -r -d '' cwd < "$tmp"
  command rm -f -- "$tmp"
  if [ "$cwd" != "$PWD" ] && [ -d "$cwd" ]; then
    builtin cd -- "$cwd" || return
  fi
}

# ENV
export DOTNET_CLI_TELEMETRY_OPTOUT=1 # For all the dotnet users :)
export EDITOR=nvim
export PYENV_ROOT="$HOME/.pyenv"
export SL_ROOT_PATH="$HOME/.config/simple-linux"
export BASHRC_EXTENSION_PATH="$SL_ROOT_PATH/bashrc-extension.sh"
export PATH="$PYENV_ROOT/bin:$PATH:$HOME/.local/bin:$SL_ROOT_PATH"

if [ -f "$BASHRC_EXTENSION_PATH" ]; then
  . "$BASHRC_EXTENSION_PATH"
else
  echo "extend the .bashrc functionality by creating '${BASHRC_EXTENSION_PATH}' file - DO NOT EDIT ~/.bashrc UPDATE COMMANDS OVERWRITE IT"
fi

if command -v pyenv >/dev/null; then
  eval "$(pyenv init - bash)"
else
  echo "Please install pyenv in order to easily manage python versions"
fi

if command -v fastfetch >/dev/null; then
  fastfetch --config "$HOME/.config/fastfetch/config.jsonc"
fi

if command -v oh-my-posh >/dev/null; then
  eval "$(oh-my-posh init bash --config "$HOME/.config/oh-my-posh/default.json")"
fi
