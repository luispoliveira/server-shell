#!/bin/sh
# shellcheck disable=SC2016 # checks go to eval/sh -c in single quotes on purpose (expanded there)
# mise and the dev runtimes (spec: dev-runtimes): mise from the catalog release, its
# config linked from profile/mise.toml, Node and Python installed, a runtimes failure
# that only warns, uninstall that keeps the runtimes. Runs as root in the "nosudo" image
# (zsh, nothing installed yet), nosudo cases through su; needs the network:
#   docker run --rm --entrypoint sh server-shell:nosudo /src/tests/mise.sh
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"
TMP=$(mktemp -d)
chmod 755 "$TMP"
trap 'rm -rf "$TMP"' EXIT

# inst ARGS: the bootstrap into $h, from the working tree, as root
inst() { HOME=$h SERVER_SHELL_REPO=$SRC sh "$SRC/tools/install.sh" "$@"; }
# ss ARGS: the installed CLI of $h
ss() { HOME=$h sh "$h/.local/share/server-shell/bin/server-shell" "$@"; }
state() { cat "$h/.local/state/server-shell/state"; }
# zi CMD: a login-like interactive zsh of $h runs CMD
zi() { (cd "$h" && HOME=$h zsh -i -c "$1"); }
pinned=$(grep '^mise|' "$SRC/catalog.txt" | cut -d'|' -f7)

# apt stubs that leave a mark when called
mkdir -p "$TMP/aptstub"
for c in apt-get apt-cache; do
  printf '#!/bin/sh\ntouch "$HOME/apt-called"\nexit 1\n' > "$TMP/aptstub/$c"
  chmod 755 "$TMP/aptstub/$c"
done

# --- mise without privileges (first: no libatomic1 on the image yet) -----------------

h=$(seeded_home nosudo)
out=$(as_nosudo "$h" "PATH=$TMP/aptstub:\$PATH SERVER_SHELL_REPO=$SRC sh $SRC/tools/install.sh --with mise" 2>&1); rc=$?
check "nosudo --with mise: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "nosudo: mise in ~/.local/bin" [ -x "$h/.local/bin/mise" ]
check "nosudo: no apt command runs" [ ! -e "$h/apt-called" ]
# libatomic1 (Node 26's prebuilt binary needs it): only a warning with the admin's command
check "nosudo: libatomic1 missing before any root install" eval '! dpkg -s libatomic1 >/dev/null 2>&1'
check "nosudo: warning with apt-get install libatomic1" eval 'out_has "warning: .*apt-get install libatomic1"'
check "nosudo: mise in the state" eval 'state | grep -q "^component	mise	"'
check "nosudo: no package line for mise" eval '! state | grep -q "^package	mise	"'

# --- dev profile, mise from the catalog release (root) ----------------------------

sources_before=$(ls -A /etc/apt/sources.list.d 2>/dev/null)
h=$(seeded_home root)
out=$(inst --profile dev 2>&1); rc=$?
check "root --profile dev: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
# every dev component (catalog lines and components/ with PROFILES) is in the state, unless skipped
want=$(grep -v '^#' "$SRC/catalog.txt" | awk -F'|' '(" " $3 " ") ~ / dev / { print $1 }'
  grep -l '^PROFILES=.*dev' "$SRC"/components/*.sh | sed 's|.*/||; s|\.sh$||')
missing=
for n in $want; do
  state | grep -q "^component	$n	" || printf '%s\n' "$out" | grep -q "^  $n: " || missing="$missing $n"
done
check "root --profile dev: server components, lazygit and mise installed${missing:+ (missing:$missing)}" [ -z "$missing" ]
check "root --profile dev: lazygit and mise among them" eval 'state | grep -q "^component	lazygit	" && state | grep -q "^component	mise	"'
check "root: mise in ~/.local/bin" [ -x "$h/.local/bin/mise" ]
check "root: state has mise from the release at the pinned version" \
  grep -qxF "$(printf 'component\tmise\trelease\t%s' "$pinned")" "$h/.local/state/server-shell/state"
check "root: libatomic1 installed" eval 'dpkg -s libatomic1 >/dev/null 2>&1'
check "root: state has the package line for libatomic1" grep -qxF "$(printf 'package\tmise\tlibatomic1')" "$h/.local/state/server-shell/state"
check "root: no apt source added" [ "$(ls -A /etc/apt/sources.list.d 2>/dev/null)" = "$sources_before" ]
root_home=$h

# --- config and runtimes (root install above) -------------------------------------

# mx CMD...: a mise-managed command of $h, outside zsh (activation is the .zshrc's job)
mx() { (cd "$h" && HOME=$h "$h/.local/bin/mise" exec -- "$@"); }
check "config: ~/.config/mise/config.toml links profile/mise.toml" \
  [ "$(readlink "$h/.config/mise/config.toml")" = "$h/.local/share/server-shell/profile/mise.toml" ]
check "runtimes: node is 26.x" eval 'mx node --version | grep -q "^v26\."'
check "runtimes: python is 3.15.x" eval 'mx python --version | grep -q "^Python 3\.15\."'

# activation in the .zshrc; "offline" through a proxy nobody listens on
case "$(zi 'command -v node' 2>/dev/null)" in "$h/.local/share/mise/"*) act=1 ;; *) act= ;; esac
check "zsh: node from ~/.local/share/mise" [ -n "$act" ]
check "zsh: node 26 in the interactive zsh" eval 'zi "node --version" 2>/dev/null | grep -q "^v26\."'
err=$(cd "$h" && HOME=$h zsh -i -c exit 2>&1 >/dev/null)
check "zsh with mise: empty stderr" [ -z "$err" ]
[ -z "$err" ] || printf '%s\n' "$err"
err=$(cd "$h" && HOME=$h HTTP_PROXY=http://127.0.0.1:9 HTTPS_PROXY=http://127.0.0.1:9 zsh -i -c exit 2>&1 >/dev/null); rc=$?
check "zsh with mise, no network: exit 0 and empty stderr" eval '[ "$rc" -eq 0 ] && [ -z "$err" ]'

# runtimes gone (as after a failed install): update, with the network, puts them back
rm -rf "$h/.local/share/mise/installs"
out=$(ss update 2>&1); rc=$?
check "update without runtimes: exit 0" [ "$rc" -eq 0 ]
check "update without runtimes: node 26 again" eval 'mx node --version | grep -q "^v26\."'

# a machine with the previous runtimes (Node 24, Python 3.14): update moves to the new ones
# and keeps the old ones in ~/.local/share/mise; installed from / so no project config applies
(cd / && HOME=$h "$h/.local/bin/mise" install node@24 python@3.14 >/dev/null 2>&1)
out=$(ss update 2>&1); rc=$?
check "previous runtimes, update: exit 0" [ "$rc" -eq 0 ]
check "previous runtimes, update: node 26 in the interactive zsh" eval 'zi "node --version" 2>/dev/null | grep -q "^v26\."'
check "previous runtimes, update: python 3.15 in the interactive zsh" eval 'zi "python --version" 2>/dev/null | grep -q "^Python 3\.15\."'
check "previous runtimes, update: node 24 kept in ~/.local/share/mise" eval 'ls -d "$h"/.local/share/mise/installs/node/24* >/dev/null 2>&1'

h=$(seeded_home root)
mkdir -p "$h/.config/mise"
printf 'mine\n' > "$h/.config/mise/config.toml"
# fake mise first in the PATH: counts as present, logs its calls, "install" fails
mkdir -p "$TMP/fakemise"
printf '#!/bin/sh\necho "$*" >> "$HOME/mise-calls"\n[ "$1" = install ] && exit 1\nexit 0\n' > "$TMP/fakemise/mise"
chmod 755 "$TMP/fakemise/mise"
out=$(PATH="$TMP/fakemise:$PATH" inst --with mise 2>&1); rc=$?
check "runtimes fail: exit 0" [ "$rc" -eq 0 ]
check "runtimes fail: warning about the mise runtimes" eval 'out_has "warning: .*mise"'
check "runtimes fail: mise still in the state" eval 'state | grep -q "^component	mise	"'
check "libatomic1 already present: no package line for mise" eval '! state | grep -q "^package	mise	"'
check "own config: kept in a backup recorded in the state" \
  eval '[ "$(cat "$h"/.config/mise/config.toml-*)" = mine ] && state | grep -q "^backup	$h/.config/mise/config.toml	"'
backups() { find "$h/.config/mise" -name "config.toml-*" | wc -l; }
n=$(backups)
out=$(PATH="$TMP/fakemise:$PATH" ss install 2>&1)
check "2nd run: no new config backup" [ "$(backups)" -eq "$n" ]
calls=$(grep -c '^install' "$h/mise-calls")
out=$(PATH="$TMP/fakemise:$PATH" ss update 2>&1)
check "update after a failure: mise install runs again" [ "$(grep -c '^install' "$h/mise-calls")" -gt "$calls" ]

# --- uninstall ------------------------------------------------------------------------

out=$(PATH="$TMP/fakemise:$PATH" ss uninstall mise 2>&1)
check "uninstall, own config: the original is back" [ "$(cat "$h/.config/mise/config.toml")" = mine ]

h=$root_home
out=$(ss uninstall mise 2>&1); rc=$?
check "uninstall mise: exit 0" [ "$rc" -eq 0 ]
check "uninstall mise: ~/.local/bin/mise gone" [ ! -e "$h/.local/bin/mise" ]
check "uninstall mise: config symlink gone" eval '[ ! -e "$h/.config/mise/config.toml" ] && [ ! -L "$h/.config/mise/config.toml" ]'
check "uninstall mise: runtimes kept in ~/.local/share/mise" [ -d "$h/.local/share/mise/installs/node" ]
check "uninstall mise: output names ~/.local/share/mise" out_has '\.local/share/mise'
check "uninstall mise: state has no mise" eval '! state | grep -q "^component	mise	"'
check "uninstall mise: libatomic1 still installed" eval 'dpkg -s libatomic1 >/dev/null 2>&1'
check "uninstall mise: apt-get remove has libatomic1" eval 'printf "%s\n" "$out" | grep "apt-get remove" | grep -qw libatomic1'
check "uninstall mise: no package line left" eval '! state | grep -q "^package	mise	"'

if [ "$FAILS" -eq 0 ]; then echo "OK: mise"; else echo "FAILED: $FAILS"; exit 1; fi
