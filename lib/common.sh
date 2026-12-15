# shellcheck shell=sh
# Shared helpers for bin/server-shell and components/*.sh (sourced, never run).

log() { printf 'server-shell: %s\n' "$*"; }

die() {
  printf 'server-shell: %s\n' "$*" >&2
  exit 1
}

# Sets OS_ID (debian|ubuntu|macos) or dies; macOS is detected first since it has no /etc/os-release
detect_os() {
  if [ "$(uname -s)" = Darwin ]; then
    [ "$(id -u)" -ne 0 ] || die "on macOS do not run as root (Homebrew refuses root); run as your user"
    # brew outside the PATH (no "brew shellenv" in this shell): use it from where it is
    if ! command -v brew >/dev/null 2>&1; then
      for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        [ -x "$b" ] && PATH="${b%/brew}:$PATH" && break
      done
      command -v brew >/dev/null 2>&1 ||
        die "Homebrew is required on macOS; install it from https://brew.sh, then run again"
    fi
    OS_ID=macos
    return 0
  fi
  OS_ID=unknown
  if [ -r /etc/os-release ]; then
    # shellcheck source=/dev/null
    OS_ID=$(. /etc/os-release && echo "$ID")
  fi
  case "$OS_ID" in
    debian | ubuntu) ;;
    *) die "unsupported system: $OS_ID (only Debian, Ubuntu and macOS)" ;;
  esac
}

# Path of the current user's login shell
login_shell() {
  if [ "$OS_ID" = macos ]; then
    dscl . -read "/Users/$(id -un)" UserShell | sed 's/^UserShell: *//'
  else
    getent passwd "$(id -un)" | cut -d: -f7
  fi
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
  as_root apt-get update -qq </dev/null
  APT_UPDATED=1
}

# True when apt can install the package; false without privileges (nothing could be installed)
pkg_available() {
  has_priv || return 1
  apt_update_once
  apt-cache policy "$1" 2>/dev/null | grep -q 'Candidate: [^(]'
}

STATE_FILE="$HOME/.local/state/server-shell/state"

# State lines, fields split by TAB: component NAME ORIGIN (present|apt|brew|release)
# [VERSION, for a catalog release], link DEST SRC, backup DEST BAK, file PATH,
# shell PREVIOUS, gitconfig-include PATH, package COMPONENT PKG (an apt package a
# component installed beyond its catalog one), group GROUP USER (USER added to GROUP)

# Appends a line to the state file unless it is already there
state_add() {
  mkdir -p "$(dirname "$STATE_FILE")"
  touch "$STATE_FILE"
  grep -qxF "$1" "$STATE_FILE" || printf '%s\n' "$1" >> "$STATE_FILE"
}

# A component line for NAME, with or without origin (older versions wrote none)
installed() {
  [ -f "$STATE_FILE" ] &&
    awk -F'\t' -v n="$1" '$1 == "component" && $2 == n { f = 1 } END { exit !f }' "$STATE_FILE"
}

# state_component NAME ORIGIN [VERSION]: records NAME once, and an origin already
# recorded wins; a release reinstalled at another version gets that version
state_component() {
  if ! installed "$1"; then
    line=$(printf 'component\t%s\t%s' "$1" "$2")
    [ -z "${3:-}" ] || line=$(printf '%s\t%s' "$line" "$3")
    state_add "$line"
  elif [ "$2" = release ] && [ -n "${3:-}" ] && [ "$(component_origin "$1")" = release ]; then
    awk -F'\t' -v OFS='\t' -v n="$1" -v v="$3" '$1 == "component" && $2 == n { $4 = v } { print }' \
      "$STATE_FILE" > "$STATE_FILE.tmp" && mv "$STATE_FILE.tmp" "$STATE_FILE"
  fi
}

# Version recorded for NAME (a catalog release); empty otherwise
component_version() { awk -F'\t' -v n="$1" '$1 == "component" && $2 == n { print $4; exit }' "$STATE_FILE" 2>/dev/null; }

# Recorded origin of NAME; a line without one counts as present
component_origin() {
  o=$(awk -F'\t' -v n="$1" '$1 == "component" && $2 == n { print $3; exit }' "$STATE_FILE" 2>/dev/null)
  echo "${o:-present}"
}

# backup_name DEST: DEST-<epoch>, or DEST-<epoch>.<n> when that name is taken (two
# backups of DEST in the same second)
backup_name() {
  b="$1-$(date +%s)" n=0
  c=$b
  while [ -e "$c" ] || [ -L "$c" ]; do n=$((n + 1)); c="$b.$n"; done
  echo "$c"
}

# link_file DEST SRC: symlink DEST to SRC; anything else at DEST is moved to a backup first
link_file() {
  dest=$1 src=$2
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    bak=$(backup_name "$dest")
    mv "$dest" "$bak"
    state_add "$(printf 'backup\t%s\t%s' "$dest" "$bak")"
  fi
  ln -s "$src" "$dest"
  state_add "$(printf 'link\t%s\t%s' "$dest" "$src")"
}

# state_drop KIND VALUE: removes the state lines of that kind whose 2nd field is VALUE
state_drop() {
  awk -F'\t' -v k="$1" -v v="$2" '!($1 == k && $2 == v)' "$STATE_FILE" > "$STATE_FILE.tmp" &&
    mv "$STATE_FILE.tmp" "$STATE_FILE"
}

# restore DEST: undoes link_file. Removes the link when it is still the recorded one and
# puts back the oldest backup (the user's original); later backups stay, listed. A DEST
# the user replaced is left as is. With no link recorded (a moved directory, like
# ~/.oh-my-zsh), the backup comes back when nothing is at DEST.
restore() {
  dest=$1
  src=$(awk -F'\t' -v d="$dest" '$1 == "link" && $2 == d { print $3; exit }' "$STATE_FILE")
  baks=$(awk -F'\t' -v d="$dest" '$1 == "backup" && $2 == d { print $3 }' "$STATE_FILE")
  first=$(printf '%s\n' "$baks" | sed -n 1p)
  if [ -n "$src" ] && [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    rm -f "$dest"
  elif [ -e "$dest" ] || [ -L "$dest" ]; then
    [ -z "$src$first" ] || log "warning: $dest is not what server-shell left there; left as is, backup not restored"
    first=
  fi
  if [ -n "$first" ] && { [ -e "$first" ] || [ -L "$first" ]; }; then
    mv "$first" "$dest"
    printf '%s\n' "$baks" | sed 1d | while IFS= read -r b; do
      [ -n "$b" ] && log "other backup of $dest kept: $b"
    done
  fi
  state_drop link "$dest"
  state_drop backup "$dest"
}

# stdin from /dev/null: apt never eats what the user typed for a later question
pkg_install() {
  apt_update_once
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "$@" </dev/null >/dev/null
}

# Homebrew install, quiet like apt; its output is shown only when it fails
brew_install() {
  out=$(brew install --quiet "$@" 2>&1) || { printf '%s\n' "$out" >&2; return 1; }
}

# sha256 of a file: sha256sum on Linux, shasum on macOS
sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}
