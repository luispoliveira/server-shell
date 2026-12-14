#!/bin/sh
# Checks the 1st install run left a complete install, then runs the installer a
# second time and fails if the shell config changed (spec: install-validation).
# Runs inside the test image:
#   docker run --rm --entrypoint sh <img> /tmp/server-shell/tests/idempotence.sh
# ponytail: extra ~/.zshrc-<ts> backups are tolerated until modular-installer.
set -u

SRC="${SERVER_SHELL_SRC:-/tmp/server-shell}"
CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

snapshot() {
  cksum "$HOME/.zshrc" "$CUSTOM/themes/luispoliveira.zsh-theme" 2>&1
  ls "$CUSTOM/plugins" 2>&1
}

# zsh -i -c exit exits 0 even when oh-my-zsh.sh is missing, so check the files
for f in "$HOME/.oh-my-zsh/oh-my-zsh.sh" "$CUSTOM/themes/luispoliveira.zsh-theme" \
         "$CUSTOM/plugins/zsh-autosuggestions" "$CUSTOM/plugins/zsh-syntax-highlighting"; do
  [ -e "$f" ] || fail "1st install run left $f missing"
done

zsh -i -c exit || fail "zsh -i -c exit before the 2nd run"
snapshot > "$TMP/before"

REPO_RAW="file://$SRC" sh "$SRC/tools/install.sh" || fail "2nd install run exited $?"

zsh -i -c exit || fail "zsh -i -c exit after the 2nd run"
snapshot > "$TMP/after"

diff "$TMP/before" "$TMP/after" || fail "2nd install run changed the state (diff above)"
echo "OK: 2nd install run is idempotent"
