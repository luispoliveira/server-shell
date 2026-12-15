#!/bin/sh
# macOS install (spec: install-validation, "Instalação no macOS"). Runs on a Mac or the
# macos-latest CI runner, never in Docker, as a normal user with Homebrew:
#   sh tests/macos.sh
# Installs the "server" profile into a throwaway HOME, so your own ~/.zshrc is never
# touched; the tools stay brew-installed on the machine. --yes so no question waits.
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
# run from the throwaway HOME: mise reads <dir>/.config/mise/config.toml of every parent of the
# current directory as a project config, so a checkout under your real HOME would pick up yours
cd "$HOME" || fail "cannot cd to $HOME"
CLONE="$HOME/.local/share/server-shell"
STATE="$HOME/.local/state/server-shell/state"

install() {
  SERVER_SHELL_REPO=$REPO sh "$REPO/tools/install.sh" --yes --profile server || fail "install run exited $?"
}

check_install() {
  [ -f "$HOME/.local/share/antidote/antidote.zsh" ] || fail "antidote missing"
  [ -s "$HOME/.zsh_plugins.zsh" ] || fail "static plugin bundle missing"
  brew list --formula starship >/dev/null 2>&1 || fail "starship is not installed by Homebrew"
  # only the CLI link: tools come from Homebrew
  [ "$(ls -A "$HOME/.local/bin")" = server-shell ] || fail "tools written to $HOME/.local/bin on macOS: $(ls -A "$HOME/.local/bin")"
  for c in $(server_cmds "$SRC"); do command -v "$c" >/dev/null || fail "$c missing"; done
  [ "$(readlink "$HOME/.tmux.conf")" = "$CLONE/profile/tmux.conf" ] || fail "$HOME/.tmux.conf is not the symlink to the clone"
  [ -s "$HOME/.zsh_plugins_post.zsh" ] || fail "plugin bundle $HOME/.zsh_plugins_post.zsh missing"
  [ "$(readlink "$HOME/.zshrc")" = "$CLONE/profile/.zshrc" ] || fail "$HOME/.zshrc is not the symlink to the clone"
  [ "$(readlink "$HOME/.config/starship.toml")" = "$CLONE/profile/starship.toml" ] ||
    fail "$HOME/.config/starship.toml is not the symlink to the clone"
  for c in zsh antidote starship; do
    awk -F'\t' -v n="$c" '$1 == "component" && $2 == n && $3 != "" { f = 1 } END { exit !f }' "$STATE" || fail "state has no component line with origin for $c"
  done
  awk -F'\t' '$1 == "component" && $2 == "starship" && ($3 == "brew" || $3 == "present") { f = 1 } END { exit !f }' "$STATE" ||
    fail "starship origin is not brew (or present, if it was there before)"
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
PATH=/usr/bin:/bin:/usr/sbin:/sbin SERVER_SHELL_REPO=$REPO sh "$REPO/tools/install.sh" --yes --profile server ||
  fail "install with Homebrew outside the PATH exited $?"
check_install
snapshot > "$TMP/after"
diff "$TMP/before" "$TMP/after" || fail "2nd install run changed the state (diff above)"

# Lifecycle (spec: lifecycle): list, doctor, update, uninstall, then install again
CLI="$HOME/.local/bin/server-shell"
sh "$CLI" list | grep -q "^starship	installed" || fail "list does not show starship installed"
sh "$CLI" doctor || fail "doctor found problems on a fresh install"
sh "$CLI" update || fail "update exited $?"
check_install
had_brew=$(awk -F'\t' '$1 == "component" && $3 == "brew"' "$STATE")
sh "$CLI" uninstall > "$TMP/out" 2>&1 || { cat "$TMP/out"; fail "uninstall exited $?"; }
for f in .local/share/server-shell .local/state/server-shell .local/share/antidote .zsh_plugins.zsh \
  .zsh_plugins_post.zsh .zshrc .tmux.conf .config/starship.toml .local/bin/server-shell \
  .cache/server-shell Library/Caches/antidote; do
  if [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; then fail "uninstall left ~/$f"; fi
done
brew list --formula starship >/dev/null 2>&1 || fail "uninstall removed a Homebrew package"
[ -z "$had_brew" ] || grep -q "brew uninstall" "$TMP/out" || fail "uninstall did not print the brew uninstall command"
install
check_install

# mise (spec: dev-runtimes): Homebrew, Node 26 in the interactive zsh, runtimes kept on uninstall
SERVER_SHELL_REPO=$REPO sh "$REPO/tools/install.sh" --yes --with mise || fail "install --with mise exited $?"
awk -F'\t' '$1 == "component" && $2 == "mise" && ($3 == "brew" || $3 == "present") { f = 1 } END { exit !f }' "$STATE" ||
  fail "mise origin is not brew (or present)"
zsh -i -c 'node --version' 2>/dev/null | grep -q '^v26\.' || fail "node 26 not on the interactive zsh PATH"
sh "$CLI" uninstall mise > "$TMP/out" 2>&1 || { cat "$TMP/out"; fail "uninstall mise exited $?"; }
[ -d "$HOME/.local/share/mise" ] || fail "uninstall mise removed ~/.local/share/mise"
grep -q '\.local/share/mise' "$TMP/out" || fail "uninstall mise did not name ~/.local/share/mise"

# neovim (spec: neovim): Homebrew, clean headless start, own ~/.config/nvim back on uninstall
mkdir -p "$HOME/.config/nvim"
printf 'set number\n' > "$HOME/.config/nvim/init.vim"
SERVER_SHELL_REPO=$REPO sh "$REPO/tools/install.sh" --yes --with neovim || fail "install --with neovim exited $?"
awk -F'\t' '$1 == "component" && $2 == "neovim" && ($3 == "brew" || $3 == "present") { f = 1 } END { exit !f }' "$STATE" ||
  fail "neovim origin is not brew (or present)"
[ "$(readlink "$HOME/.config/nvim")" = "$CLONE/profile/nvim" ] || fail "$HOME/.config/nvim is not the symlink to the clone"
zsh -i -c 'nvim --headless +qa' 2>"$TMP/err" >/dev/null || fail "nvim --headless +qa exited $?"
[ ! -s "$TMP/err" ] || fail "nvim --headless +qa wrote to stderr: $(cat "$TMP/err")"
sh "$CLI" uninstall neovim > "$TMP/out" 2>&1 || { cat "$TMP/out"; fail "uninstall neovim exited $?"; }
if [ -L "$HOME/.config/nvim" ] || [ "$(cat "$HOME/.config/nvim/init.vim")" != "set number" ]; then
  fail "uninstall neovim did not put the own ~/.config/nvim back"
fi
# docker (spec: docker): never installed here; Docker Desktop counts as present, never a group question
had_docker=$(command -v docker || true)
SERVER_SHELL_REPO=$REPO sh "$REPO/tools/install.sh" --yes --with docker > "$TMP/out" 2>&1 || { cat "$TMP/out"; fail "install --with docker exited $?"; }
if [ -z "$had_docker" ] && brew list --formula docker >/dev/null 2>&1; then fail "install --with docker installed the Homebrew docker"; fi
! grep -q "docker group" "$TMP/out" || fail "install --with docker asked about the docker group"
if [ -n "$had_docker" ]; then
  awk -F'\t' '$1 == "component" && $2 == "docker" && $3 == "present" { f = 1 } END { exit !f }' "$STATE" ||
    fail "docker (Docker Desktop) origin is not present"
  sh "$CLI" uninstall docker > "$TMP/out" 2>&1 || { cat "$TMP/out"; fail "uninstall docker exited $?"; }
  ! grep -q "brew uninstall\|apt-get remove" "$TMP/out" || fail "uninstall docker printed a remove command"
else
  grep -q "docker: not found; install Docker Desktop" "$TMP/out" || fail "docker not skipped with the Docker Desktop reason"
  ! awk -F'\t' '$1 == "component" && $2 == "docker"' "$STATE" | grep -q . || fail "skipped docker is in the state"
fi
echo "OK: macOS install complete, 2nd run idempotent, update, uninstall, reinstall, mise, neovim and docker"
