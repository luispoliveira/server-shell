#!/bin/sh
# shellcheck disable=SC2013 # component names are single words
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

origin() { awk -F'\t' -v n="$1" '$1 == "component" && $2 == n { print $3 }' "$STATE"; }

# Every component has a valid origin, and it matches where the command is (spec: shell-installer)
check_origins() {
  awk -F'\t' '$1 == "component" && $3 !~ /^(present|apt|brew|release)$/ { print; bad = 1 } END { exit bad }' "$STATE" ||
    fail "component lines without a valid origin (above)"
  if [ "$(id -u)" -eq 0 ]; then want_zsh=apt; else want_zsh=present; fi
  [ "$(origin zsh)" = "$want_zsh" ] || fail "zsh origin is '$(origin zsh)', want $want_zsh"
  [ "$(origin antidote)" = release ] || fail "antidote origin is '$(origin antidote)', want release"
  [ "$(id -u)" -eq 0 ] || [ "$(origin fzf)" = release ] || fail "without sudo, fzf origin is '$(origin fzf)', want release"
  for n in $(awk -F'\t' '$1 == "component" && $3 == "release" { print $2 }' "$STATE"); do
    c=$(grep "^$n|" "$SRC/catalog.txt" | cut -d'|' -f2)
    [ -n "$c" ] || continue
    [ -x "$HOME/.local/bin/$c" ] || fail "$n has origin release but no ~/.local/bin/$c"
    v=$(grep "^$n|" "$SRC/catalog.txt" | cut -d'|' -f7)
    awk -F'\t' -v n="$n" -v v="$v" '$1 == "component" && $2 == n && $4 == v { f = 1 } END { exit !f }' "$STATE" ||
      fail "$n has origin release but the state does not record version $v"
  done
  for n in $(awk -F'\t' '$1 == "component" && $3 == "apt" && $2 != "zsh" { print $2 }' "$STATE"); do
    p=$(grep "^$n|" "$SRC/catalog.txt" | cut -d'|' -f4)
    dpkg -s "$p" >/dev/null 2>&1 || fail "$n has origin apt but the package $p is not installed"
  done
}

# Generated files are in the state, for uninstall
check_files() {
  for f in "$HOME/.local/share/antidote" "$HOME/.zsh_plugins.zsh" "$HOME/.zsh_plugins_post.zsh"; do
    grep -qxF "$(printf 'file\t%s' "$f")" "$STATE" || fail "state has no file line for $f"
  done
  for c in fd bat; do
    [ ! -L "$HOME/.local/bin/$c" ] || grep -qxF "$(printf 'file\t%s' "$HOME/.local/bin/$c")" "$STATE" ||
      fail "state has no file line for the $c symlink"
  done
}

check_install
check_origins
check_files
snapshot > "$TMP/before"
install
! grep -q 'installing' "$TMP/out" || fail "2nd run installed something again: $(grep installing "$TMP/out")"
check_install
snapshot > "$TMP/after"
diff "$TMP/before" "$TMP/after" || fail "2nd install run changed the state (diff above)"

# A state written by an older version: a component line without origin still counts
# as installed, is not duplicated and reads as origin present
legacy=$(printf 'component\tfzf')
awk -F'\t' -v l="$legacy" '$1 == "component" && $2 == "fzf" { print l; next } { print }' "$STATE" > "$TMP/st"
cat "$TMP/st" > "$STATE"
install
[ "$(awk -F'\t' '$1 == "component" && $2 == "fzf"' "$STATE" | wc -l)" -eq 1 ] || fail "legacy fzf line duplicated"
grep -qxF "$legacy" "$STATE" || fail "legacy fzf line rewritten"
echo "OK: install complete and 2nd run is idempotent"
