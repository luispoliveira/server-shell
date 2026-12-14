# shellcheck shell=sh
# zsh: system package, and the login shell only when someone at a terminal says yes.

install_zsh() {
  if ! command -v zsh >/dev/null 2>&1; then
    has_priv || die "zsh is not installed and there is no root or sudo; ask an administrator to install zsh, then run again"
    log "installing zsh"
    pkg_install zsh
  fi

  zsh_path=$(command -v zsh)
  login_shell=$(getent passwd "$(id -un)" | cut -d: -f7)
  [ "${login_shell##*/}" = zsh ] && return 0

  if (exec </dev/tty) 2>/dev/null; then
    printf 'server-shell: make zsh your login shell? [y/N] ' >/dev/tty
    read -r answer </dev/tty || answer=
    case "$answer" in
      y | Y) chsh -s "$zsh_path" ;;
    esac
  else
    log "no terminal, login shell left as is; to use zsh run: chsh -s $zsh_path"
  fi
}
