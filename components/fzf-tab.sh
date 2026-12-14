# shellcheck shell=sh
# fzf-tab: completion menu with fzf. A zsh plugin, loaded from the bundle built after
# compinit (profile/zsh_plugins_post.txt); nothing to install here.

# Read by bin/server-shell without sourcing (one per line, this exact form)
# shellcheck disable=SC2034
PROFILES="server dev"
# shellcheck disable=SC2034
DESCRIPTION="completion menu with fzf (zsh plugin)"
# shellcheck disable=SC2034
DEPENDS="fzf"

install_fzf_tab() { :; }
