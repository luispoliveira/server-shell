#!/bin/sh
# macOS install (spec: install-validation, "Instalação no macOS"). Runs on a Mac or the
# macos-latest CI runner, never in Docker, as a normal user with Homebrew:
#   sh tests/macos.sh
# Installs into a throwaway HOME, so your own ~/.zshrc is never touched; it may
# "brew install starship" on the machine. --yes so no question waits for a terminal.
set -u

SRC=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

[ "$(uname -s)" = Darwin ] || fail "this test runs on macOS only"

# The bootstrap clones a git repo: turn the working tree (uncommitted changes included) into one
REPO="$TMP/repo"
mkdir "$REPO"
(cd "$SRC" && tar --exclude ./.git -cf - .) | (cd "$REPO" && tar -xf -)
git -C "$REPO" init -q
git -C "$REPO" add -A
git -C "$REPO" -c user.name=test -c user.email=test@example.com commit -qm "working tree"

export HOME="$TMP/home"
mkdir "$HOME"
CLONE="$HOME/.local/share/server-shell"
STATE="$HOME/.local/state/server-shell/state"

install() {
  SERVER_SHELL_REPO=$REPO sh "$REPO/tools/install.sh" --yes || fail "install run exited $?"
}

check_install() {
  [ -f "$HOME/.local/share/antidote/antidote.zsh" ] || fail "antidote missing"
  [ -s "$HOME/.zsh_plugins.zsh" ] || fail "static plugin bundle missing"
  brew list --formula starship >/dev/null 2>&1 || fail "starship is not installed by Homebrew"
  [ ! -e "$HOME/.local/bin/starship" ] || fail "starship written to $HOME/.local/bin on macOS"
  [ "$(readlink "$HOME/.zshrc")" = "$CLONE/profile/.zshrc" ] || fail "$HOME/.zshrc is not the symlink to the clone"
  [ "$(readlink "$HOME/.config/starship.toml")" = "$CLONE/profile/starship.toml" ] ||
    fail "$HOME/.config/starship.toml is not the symlink to the clone"
  for c in zsh antidote starship; do
    grep -qxF "$(printf 'component\t%s' "$c")" "$STATE" || fail "state has no component line for $c"
  done
  err=$(zsh -i -c exit 2>&1 >/dev/null) || fail "zsh -i -c exit exited $?"
  [ -z "$err" ] || fail "zsh startup wrote to stderr: $err"
  # A new terminal whose PATH has no Homebrew yet: the .zshrc loads brew shellenv
  PATH=/usr/bin:/bin:/usr/sbin:/sbin zsh -i -c 'command -v starship' >/dev/null 2>"$TMP/err" ||
    fail "starship not found when Homebrew is outside the PATH"
  [ ! -s "$TMP/err" ] || fail "zsh startup without Homebrew on the PATH wrote to stderr: $(cat "$TMP/err")"
}

brew list --formula zsh >/dev/null 2>&1 && had_zsh=1 || had_zsh=0
install
check_install
[ "$had_zsh" = 1 ] || ! brew list --formula zsh >/dev/null 2>&1 || fail "the install added a Homebrew zsh"
snapshot > "$TMP/before"
# 2nd run from a shell whose PATH has no Homebrew: the installer finds brew by itself
PATH=/usr/bin:/bin:/usr/sbin:/sbin SERVER_SHELL_REPO=$REPO sh "$REPO/tools/install.sh" --yes ||
  fail "install with Homebrew outside the PATH exited $?"
check_install
snapshot > "$TMP/after"
diff "$TMP/before" "$TMP/after" || fail "2nd install run changed the state (diff above)"
echo "OK: macOS install complete and 2nd run is idempotent"
