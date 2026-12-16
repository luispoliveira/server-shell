# server-shell zsh profile. ~/.zshrc is a symlink to this file in the server-shell
# clone, so it is overwritten on update: put local changes in ~/.zshrc.local and
# per-server values or secrets in ~/.env.

# Read by oh-my-zsh's lib/ (history, completion), so set before the plugins load
CASE_SENSITIVE=true
COMPLETION_WAITING_DOTS=true
HISTFILE=$HOME/.zsh_history
HISTSIZE=50000
SAVEHIST=10000
ZSH_CACHE_DIR=${XDG_CACHE_HOME:-$HOME/.cache}/server-shell
[[ -d $ZSH_CACHE_DIR/completions ]] || mkdir -p $ZSH_CACHE_DIR/completions
fpath=($ZSH_CACHE_DIR/completions $fpath)

# Homebrew (macOS) when its shellenv is not loaded yet; before ~/.local/bin so that stays first
if (( ! $+commands[brew] )); then
  for _ss_b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [[ -x $_ss_b ]] && { eval "$($_ss_b shellenv)"; break; }
  done
  unset _ss_b
fi

export PATH="$HOME/.local/bin:$HOME/bin:$HOME/.yarn/bin:$PATH"

# en_US.UTF-8 when generated; minimal images only have C.UTF-8
if locale -a 2>/dev/null | grep -qiE '^en_US\.utf-?8$'; then
  export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
else
  export LANG=C.UTF-8 LC_ALL=C.UTF-8
fi

# Plugins: static bundle built by the installer from profile/zsh_plugins.txt.
# compdef calls made while the plugins load are queued until compinit has run.
typeset -ga _ss_compdefs
compdef() { _ss_compdefs+=("${(j: :)@}") }
source $HOME/.zsh_plugins.zsh
unfunction compdef
autoload -Uz compinit && compinit -d $ZSH_CACHE_DIR/zcompdump
for _ss_c in $_ss_compdefs; do compdef ${=_ss_c}; done
unset _ss_c _ss_compdefs

# Tools, each only when installed; ll, la and lt only with eza (ls, cat, cd stay as they are).
# fzf binds Tab too: before the plugins below, so fzf-tab keeps Tab. Its script sets
# the zle option, which fails without a terminal (zsh -i -c): that message is dropped
(( $+commands[fzf] )) && source <(fzf --zsh 2>/dev/null) 2>/dev/null
# Plugins that need compinit first (fzf-tab, autosuggestions, syntax-highlighting,
# history-substring-search): static bundle built from profile/zsh_plugins_post.txt
[[ -r $HOME/.zsh_plugins_post.zsh ]] && source $HOME/.zsh_plugins_post.zsh
if (( $+widgets[history-substring-search-up] )); then
  bindkey '^[[A' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
fi
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"
# After fzf so it gets Ctrl-R; Up stays with history-substring-search
(( $+commands[atuin] )) && eval "$(atuin init zsh --disable-up-arrow)"
# Runtimes of ~/.config/mise/config.toml (profile/mise.toml) on the PATH; no network
(( $+commands[mise] )) && eval "$(mise activate zsh)"
if (( $+commands[eza] )); then
  alias ll='eza -l' la='eza -la' lt='eza --tree --level=2'
fi

setopt inc_append_history share_history

# Prompt: profile/starship.toml, linked to ~/.config/starship.toml
if (( $+commands[starship] )); then
  eval "$(starship init zsh)"
fi

# Personal customizations
if [ -f "$HOME/.env" ]
then
    source "$HOME/.env"
fi

# Environment label in the prompt (profile/starship.toml): SERVER_SHELL_ENV (from ~/.env)
# upper-cased, in one of two variables because an env_var style cannot depend on the value
unset _SERVER_SHELL_ENV_PROD _SERVER_SHELL_ENV_OTHER
if [[ -n ${SERVER_SHELL_ENV:-} ]]; then
  case ${(L)SERVER_SHELL_ENV} in
    prod | production) export _SERVER_SHELL_ENV_PROD=${(U)SERVER_SHELL_ENV} ;;
    *) export _SERVER_SHELL_ENV_OTHER=${(U)SERVER_SHELL_ENV} ;;
  esac
fi

# Upstream sync shortcuts
alias us-main="git checkout main; git fetch upstream && git reset --hard upstream/main && git push; git checkout -"
alias us-master="git checkout master; git fetch upstream && git reset --hard upstream/master && git push; git checkout -"
alias us-develop="git checkout develop; git fetch upstream && git reset --hard upstream/develop && git push; git checkout -"

# Instructor mode to disable distractions.
function instructor() {
  export PS1="\\$ "
  _zsh_autosuggest_disable
  clear
}

# We can force this mode by setting the INSTRUCTOR env var
if [ -n "${INSTRUCTOR+1}" ]; then
  instructor
fi

# Rename git branch master to main
function rename-master() {
  git branch -m master main
  git push origin HEAD
  git branch -u origin/main
}

# Local overrides, loaded last so they win (never written by the installer)
if [ -f "$HOME/.zshrc.local" ]; then
  source "$HOME/.zshrc.local"
fi
