#!/bin/sh
# Checks the install of the "server" profile is complete and starts clean, then runs
# the bootstrap a second time and fails if anything changed (spec: install-validation).
# Runs inside the test image; as root the image build already did the 1st run, otherwise
# this does it (without sudo: tmux has no release, so it must show up as skipped):
#   docker run --rm --entrypoint sh <img> /src/tests/idempotence.sh
#   docker run --rm --user nosudo --entrypoint sh <img> /src/tests/idempotence.sh
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
CLONE="$HOME/.local/share/server-shell"
STATE="$HOME/.local/state/server-shell/state"
export PATH="$HOME/.local/bin:$PATH"
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# On failure, also show the last install output (a download that failed shows up as skipped)
fail() { echo "FAIL: $*" >&2; [ -s "$TMP/out" ] && cat "$TMP/out" >&2; exit 1; }
install() {
  SERVER_SHELL_REPO=$SRC sh "$SRC/tools/install.sh" --profile server > "$TMP/out" 2>&1 ||
    { cat "$TMP/out"; fail "install run exited $?"; }
}

if [ ! -e "$STATE" ]; then
  install
  [ "$(id -u)" -eq 0 ] || grep -A30 'skipped:' "$TMP/out" | grep -q '^  tmux: ' ||
    fail "tmux not listed as skipped without sudo: $(cat "$TMP/out")"
fi

check_install() {
  command -v zsh >/dev/null || fail "zsh missing"
  for c in $(server_cmds "$SRC"); do
    # without sudo tmux is skipped (no release): no binary, no config link
    if [ "$c" = tmux ] && [ "$(id -u)" -ne 0 ]; then
      [ ! -e "$HOME/.tmux.conf" ] || fail "$HOME/.tmux.conf linked though tmux was skipped"
      continue
    fi
    command -v "$c" >/dev/null || fail "$c missing"
  done
  [ "$(id -u)" -ne 0 ] || [ "$(readlink "$HOME/.tmux.conf")" = "$CLONE/profile/tmux.conf" ] ||
    fail "$HOME/.tmux.conf is not the symlink to the clone"
  [ -s "$HOME/.zsh_plugins_post.zsh" ] || fail "plugin bundle $HOME/.zsh_plugins_post.zsh missing"
  [ -f "$HOME/.local/share/antidote/antidote.zsh" ] || fail "antidote missing"
  [ -s "$HOME/.zsh_plugins.zsh" ] || fail "static plugin bundle $HOME/.zsh_plugins.zsh missing"
  [ "$(readlink "$HOME/.zshrc")" = "$CLONE/profile/.zshrc" ] || fail "$HOME/.zshrc is not the symlink to the clone"
  [ "$(readlink "$HOME/.config/starship.toml")" = "$CLONE/profile/starship.toml" ] ||
    fail "$HOME/.config/starship.toml is not the symlink to the clone"
  cmp -s "$HOME/.zshrc" "$SRC/profile/.zshrc" || fail "$HOME/.zshrc differs from the working tree profile/.zshrc"
  err=$(zsh -i -c exit 2>&1 >/dev/null) || fail "zsh -i -c exit exited $?"
  [ -z "$err" ] || fail "zsh startup wrote to stderr: $err"
}

check_install
snapshot > "$TMP/before"
install
check_install
snapshot > "$TMP/after"
diff "$TMP/before" "$TMP/after" || fail "2nd install run changed the state (diff above)"
echo "OK: install complete and 2nd run is idempotent"
