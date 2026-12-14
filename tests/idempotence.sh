#!/bin/sh
# Checks the install is complete and starts clean, then runs the bootstrap a second
# time and fails if anything changed (spec: install-validation). Runs inside the
# test image; as root the image build already did the 1st run, otherwise this does it:
#   docker run --rm --entrypoint sh <img> /src/tests/idempotence.sh
#   docker run --rm --user nosudo --entrypoint sh <img> /src/tests/idempotence.sh
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
CLONE="$HOME/.local/share/server-shell"
STATE="$HOME/.local/state/server-shell/state"
export PATH="$HOME/.local/bin:$PATH"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
install() { SERVER_SHELL_REPO=$SRC sh "$SRC/tools/install.sh" || fail "install run exited $?"; }

if [ ! -e "$STATE" ]; then
  install
fi

check_install() {
  command -v zsh >/dev/null || fail "zsh missing"
  command -v starship >/dev/null || fail "starship missing"
  [ -f "$HOME/.local/share/antidote/antidote.zsh" ] || fail "antidote missing"
  [ -s "$HOME/.zsh_plugins.zsh" ] || fail "static plugin bundle $HOME/.zsh_plugins.zsh missing"
  [ "$(readlink "$HOME/.zshrc")" = "$CLONE/profile/.zshrc" ] || fail "$HOME/.zshrc is not the symlink to the clone"
  [ "$(readlink "$HOME/.config/starship.toml")" = "$CLONE/profile/starship.toml" ] ||
    fail "$HOME/.config/starship.toml is not the symlink to the clone"
  cmp -s "$HOME/.zshrc" "$SRC/profile/.zshrc" || fail "$HOME/.zshrc differs from the working tree profile/.zshrc"
  err=$(zsh -i -c exit 2>&1 >/dev/null) || fail "zsh -i -c exit exited $?"
  [ -z "$err" ] || fail "zsh startup wrote to stderr: $err"
}

snapshot() {
  readlink "$HOME/.zshrc" "$HOME/.config/starship.toml"
  cksum < "$STATE"
  cksum < "$HOME/.zsh_plugins.zsh"
  for f in "$HOME"/.zshrc-* "$HOME"/.config/starship.toml-*; do [ -e "$f" ] && echo "backup $f"; done
}

check_install
snapshot > "$TMP/before"
install
check_install
snapshot > "$TMP/after"
diff "$TMP/before" "$TMP/after" || fail "2nd install run changed the state (diff above)"
echo "OK: install complete and 2nd run is idempotent"
