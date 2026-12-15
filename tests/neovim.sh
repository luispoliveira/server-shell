#!/bin/sh
# shellcheck disable=SC2016 # checks go to eval in single quotes on purpose (expanded there)
# Neovim (spec: neovim): origin per distro, the release as a tree, the minimal config.
# Runs as root in the "nosudo" image (zsh, nothing installed yet); needs the network:
#   docker run --rm --entrypoint sh server-shell:nosudo /src/tests/neovim.sh
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"
TMP=$(mktemp -d)
chmod 755 "$TMP"
trap 'rm -rf "$TMP"' EXIT
CLI="$SRC/bin/server-shell"
# shellcheck source=/dev/null
. /etc/os-release
VERSION_ID=${VERSION_ID:-testing} # debian:testing has none, and set -u would abort

# apt stubs that leave a mark when called
mkdir -p "$TMP/aptstub"
for c in apt-get apt-cache; do
  printf '#!/bin/sh\ntouch "$HOME/apt-called"\nexit 1\n' > "$TMP/aptstub/$c"
  chmod 755 "$TMP/aptstub/$c"
done
# origin H: the neovim origin the state of H records
origin() { awk -F'\t' '$1 == "component" && $2 == "neovim" { print $3 }' "$1/.local/state/server-shell/state" 2>/dev/null; }
# nvim_ge_011 H [AS]: nvim of an interactive zsh in H is >= 0.11
nvim_ge_011() {
  v=$(cd "$1" && HOME=$1 zsh -i -c 'nvim --version' 2>/dev/null | sed -n '1s/^NVIM v\([0-9.]*\).*/\1/p')
  [ -n "$v" ] && dpkg --compare-versions "$v" ge 0.11
}

# --- nosudo first: before root puts a system nvim on the PATH ---------------------

h=$(seeded_home nosudo)
out=$(as_nosudo "$h" "PATH=$TMP/aptstub:\$PATH sh $CLI install --with neovim" 2>&1); rc=$?
check "nosudo --with neovim: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "nosudo: origin release" [ "$(origin "$h")" = release ]
check "nosudo: the tree in ~/.local/lib/neovim" [ -d "$h/.local/lib/neovim/share/nvim/runtime" ]
check "nosudo: ~/.local/bin/nvim links into the tree" [ "$(readlink "$h/.local/bin/nvim")" = "$h/.local/lib/neovim/bin/nvim" ]
check "nosudo: no apt command runs" [ ! -e "$h/apt-called" ]
check "nosudo: nvim >= 0.11 in zsh -i" nvim_ge_011 "$h"

# --- root: apt only where it has >= 0.11 (Ubuntu 26.04) ---------------------------

h=$(seeded_home root)
out=$(HOME=$h sh "$CLI" install --with neovim 2>&1); rc=$?
check "root --with neovim: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
case "$ID:$VERSION_ID" in
  ubuntu:26.04)
    check "root, $ID $VERSION_ID: origin apt" [ "$(origin "$h")" = apt ]
    check "root, $ID $VERSION_ID: nothing in ~/.local/lib" [ ! -e "$h/.local/lib/neovim" ]
    ;;
  *)
    check "root, $ID $VERSION_ID: origin release" [ "$(origin "$h")" = release ]
    check "root, $ID $VERSION_ID: apt package neovim not installed" sh -c '! dpkg -s neovim >/dev/null 2>&1'
    ;;
esac
check "root: nvim >= 0.11 in zsh -i" nvim_ge_011 "$h"

# --- minimal config (root_home: the root install above) ---------------------------

# nv H ARGS: the nvim of zsh -i in H, run with HOME=H from H (stderr kept apart)
nv() {
  nh=$1; shift
  b=$(cd "$nh" && HOME=$nh zsh -i -c 'command -v nvim' 2>/dev/null)
  (cd "$nh" && HOME=$nh "$b" "$@")
}
# opt H EXPR: the Lua EXPR as nvim with the installed config sees it
opt() { h1=$1; shift; nv "$h1" --headless -c "lua io.stdout:write(tostring($1))" +qa 2>/dev/null; }

check "config: ~/.config/nvim links profile/nvim" [ "$(readlink "$h/.config/nvim")" = "$SRC/profile/nvim" ]
err=$(nv "$h" --headless +qa 2>&1 >/dev/null); rc=$?
check "nvim --headless +qa: exit 0" [ "$rc" -eq 0 ]
check "nvim --headless +qa: no stderr${err:+ ($err)}" [ -z "$err" ]
opts='table.concat({tostring(vim.o.number), tostring(vim.o.expandtab), vim.o.shiftwidth, tostring(vim.o.ignorecase), tostring(vim.o.smartcase), tostring(vim.o.undofile), vim.o.mouse}, " ")'
check "options: number expandtab shiftwidth=4 ignorecase smartcase undofile mouse=a" [ "$(opt "$h" "$opts")" = "true true 4 true true true a" ]
clip='vim.g.clipboard and vim.g.clipboard.name or "none"'
check "SSH_TTY set: clipboard OSC 52" [ "$(export SSH_TTY=x; opt "$h" "$clip")" = "OSC 52" ]
check "no SSH_TTY: no clipboard of its own" [ "$(unset SSH_TTY; opt "$h" "$clip")" = none ]
before=$(ls -A "$SRC/profile/nvim")
printf 'one\n' > "$h/edit.txt"
nv "$h" --headless "$h/edit.txt" -c 'normal Otwo' -c 'wq' >/dev/null 2>&1
check "edit and save: the file is written" [ "$(head -n 1 "$h/edit.txt")" = two ]
check "edit and save: nothing new in profile/nvim of the clone" [ "$(ls -A "$SRC/profile/nvim")" = "$before" ]

# own config before the install: backup, 2nd run, uninstall
h=$(seeded_home root)
mkdir -p "$h/.config/nvim"
printf 'set number\n' > "$h/.config/nvim/init.vim"
out=$(HOME=$h sh "$CLI" install --with neovim 2>&1); rc=$?
check "own init.vim: install exit 0" [ "$rc" -eq 0 ]
# shellcheck disable=SC2034 # read inside eval
bk=$(awk -F'\t' -v d="$h/.config/nvim" '$1 == "backup" && $2 == d { print $3 }' "$h/.local/state/server-shell/state" 2>/dev/null)
check "own init.vim: the directory in a recorded backup" eval '[ -n "$bk" ] && [ "$(cat "$bk/init.vim")" = "set number" ]'
check "own init.vim: ~/.config/nvim is the link" [ "$(readlink "$h/.config/nvim")" = "$SRC/profile/nvim" ]
backups() { find "$h/.config" -maxdepth 1 -name 'nvim-*' | wc -l; }
n=$(backups)
out=$(HOME=$h sh "$CLI" install 2>&1)
check "2nd run: no new backup" [ "$(backups)" -eq "$n" ]
out=$(HOME=$h sh "$CLI" uninstall neovim 2>&1); rc=$?
check "uninstall neovim: exit 0" [ "$rc" -eq 0 ]
check "uninstall neovim: own ~/.config/nvim back" eval '[ ! -L "$h/.config/nvim" ] && [ "$(cat "$h/.config/nvim/init.vim")" = "set number" ]'

if [ "$FAILS" -eq 0 ]; then echo "OK: neovim"; else echo "FAILED: $FAILS"; exit 1; fi
