# shellcheck shell=sh
# shellcheck disable=SC2034 # ORIGIN is read by bin/server-shell
# zsh: system package (macOS: the system /bin/zsh, nothing installed), and the login
# shell only when someone at a terminal says yes.

install_zsh() {
  if [ "$OS_ID" != macos ] && ! command -v zsh >/dev/null 2>&1; then
    has_priv || die "zsh is not installed and there is no root or sudo; ask an administrator to install zsh, then run again"
    log "installing zsh"
    pkg_install zsh
    ORIGIN=apt
  fi

  # macOS: always the system zsh; a Homebrew zsh first on the PATH is not in /etc/shells
  if [ "$OS_ID" = macos ]; then zsh_path=/bin/zsh; else zsh_path=$(command -v zsh); fi
  shell=$(login_shell)
  [ "${shell##*/}" = zsh ] && return 0

  # SERVER_SHELL_NO_TTY: update asks nothing, even in a terminal
  if [ "${SERVER_SHELL_YES:-}" != 1 ] && [ -z "${SERVER_SHELL_NO_TTY:-}" ] && (exec </dev/tty) 2>/dev/null; then
    printf 'server-shell: make zsh your login shell? [y/N] ' >/dev/tty
    read -r answer </dev/tty || answer=
    case "$answer" in
      # the shell before, so uninstall can put it back
      y | Y) chsh -s "$zsh_path"; state_add "$(printf 'shell\t%s' "$shell")" ;;
    esac
  else
    log "login shell left as is (no terminal or --yes); to use zsh run: chsh -s $zsh_path"
  fi
}
