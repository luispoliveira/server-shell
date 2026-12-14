# shellcheck shell=sh
# Shared helpers for bin/server-shell and components/*.sh (sourced, never run).

log() { printf 'server-shell: %s\n' "$*"; }

die() {
  printf 'server-shell: %s\n' "$*" >&2
  exit 1
}

# Sets OS_ID (debian|ubuntu) or dies; macOS is detected first since it has no /etc/os-release
detect_os() {
  if [ "$(uname -s)" = Darwin ]; then
    die "macOS is not supported yet (planned for phase 2)"
  fi
  OS_ID=unknown
  if [ -r /etc/os-release ]; then
    # shellcheck source=/dev/null
    OS_ID=$(. /etc/os-release && echo "$ID")
  fi
  case "$OS_ID" in
    debian | ubuntu) ;;
    *) die "unsupported system: $OS_ID (only Debian and Ubuntu)" ;;
  esac
}

# Root, or a user with sudo: allowed to install system packages
has_priv() {
  [ "$(id -u)" -eq 0 ] || command -v sudo >/dev/null 2>&1
}

as_root() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

apt_update_once() {
  [ -n "${APT_UPDATED:-}" ] && return 0
  as_root apt-get update -qq
  APT_UPDATED=1
}

# True when apt can install the package; false without privileges (nothing could be installed)
pkg_available() {
  has_priv || return 1
  apt_update_once
  apt-cache policy "$1" 2>/dev/null | grep -q 'Candidate: [^(]'
}

STATE_FILE="$HOME/.local/state/server-shell/state"

# Appends a line to the state file unless it is already there
state_add() {
  mkdir -p "$(dirname "$STATE_FILE")"
  touch "$STATE_FILE"
  grep -qxF "$1" "$STATE_FILE" || printf '%s\n' "$1" >> "$STATE_FILE"
}

# link_file DEST SRC: symlink DEST to SRC; anything else at DEST is moved to DEST-<epoch> first
link_file() {
  dest=$1 src=$2
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    bak="$dest-$(date +%s)"
    mv "$dest" "$bak"
    state_add "$(printf 'backup\t%s\t%s' "$dest" "$bak")"
  fi
  ln -s "$src" "$dest"
  state_add "$(printf 'link\t%s\t%s' "$dest" "$src")"
}

pkg_install() {
  apt_update_once
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "$@" >/dev/null
}
