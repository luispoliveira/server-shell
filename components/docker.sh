# shellcheck shell=sh
# docker: installed from the catalog (docker.io of the distro; macOS: Docker Desktop,
# never installed here). This adds docker-cli (Debian) and the distro's compose v2 plugin when missing and
# offers the docker group, which is root without a password, only to someone at a
# terminal. dockerd is left to the package.

configure_docker() {
  [ "$OS_ID" = macos ] && return 0
  # Debian's docker.io is the daemon only: the CLI is docker-cli (Ubuntu has none, nor needs it)
  if has_priv && ! command -v docker >/dev/null 2>&1 && pkg_available docker-cli; then
    log "installing docker-cli (apt)"
    if pkg_install docker-cli; then
      state_add "$(printf 'package\tdocker\tdocker-cli')"
    else
      log "warning: apt-get install docker-cli failed"
    fi
  fi
  # compose v2 only: docker-compose-v2 (Ubuntu), else docker-compose when it is v2 (Debian 13)
  if has_priv && ! docker compose version >/dev/null 2>&1; then
    p=
    if pkg_available docker-compose-v2; then
      p=docker-compose-v2
    elif pkg_available docker-compose &&
      dpkg --compare-versions "$(apt-cache policy docker-compose | sed -n 's/^ *Candidate: //p')" ge 2; then
      p=docker-compose
    fi
    if [ -z "$p" ]; then
      log "warning: no compose v2 package; docker compose is not available"
    elif log "installing $p (apt)" && pkg_install "$p"; then
      state_add "$(printf 'package\tdocker\t%s' "$p")"
    else
      log "warning: apt-get install $p failed"
    fi
  fi

  u=$(id -un)
  [ "$(id -u)" -eq 0 ] && return 0
  id -nG "$u" | tr ' ' '\n' | grep -qx docker && return 0
  warn="members can get root on this machine without a password"
  # same conditions as chsh in components/zsh.sh; --yes never grants root
  if [ "${SERVER_SHELL_YES:-}" != 1 ] && [ -z "${SERVER_SHELL_NO_TTY:-}" ] && has_priv && (exec </dev/tty) 2>/dev/null; then
    printf 'server-shell: add %s to the docker group? Members can get root on this machine without a password. [y/N] ' "$u" >/dev/tty
    read -r answer </dev/tty || answer=
    case "$answer" in
      y | Y)
        if as_root usermod -aG docker "$u"; then
          state_add "$(printf 'group\tdocker\t%s' "$u")"
          log "added $u to the docker group; log out and back in for it to take effect"
        fi
        return 0
        ;;
    esac
  fi
  log "$u is not in the docker group ($warn); to add it run: sudo usermod -aG docker $u"
}

# Only prints: the compose package joins the apt remove line (docker.io comes from its
# catalog origin), and the group change is undone by hand
unconfigure_docker() {
  pkgs_apt="$pkgs_apt$(awk -F'\t' '$1 == "package" && $2 == "docker" { printf " %s", $3 }' "$STATE_FILE")"
  if [ "$(id -u)" -eq 0 ]; then s=; else s='sudo '; fi
  awk -F'\t' '$1 == "group" && $2 == "docker" { print $3 }' "$STATE_FILE" | while IFS= read -r u; do
    log "$u left in the docker group; to remove it run: ${s}gpasswd -d $u docker"
  done
  state_drop package docker
  state_drop group docker
}
