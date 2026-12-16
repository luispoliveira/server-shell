#!/bin/sh
# shellcheck disable=SC2016 # checks go to eval/sh -c in single quotes on purpose (expanded there)
# Managing an install (spec: lifecycle): CLI on the PATH, list, doctor, uninstall,
# oh-my-zsh migration, update. Runs as root inside the test image, each scenario with
# its own throwaway HOME (nosudo ones through su):
#   docker run --rm --entrypoint sh <img> /src/tests/lifecycle.sh
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"

# inst ARGS: the bootstrap into $h, from the working tree
inst() { HOME=$h SERVER_SHELL_REPO=$SRC sh "$SRC/tools/install.sh" "$@"; }
# ss ARGS: the installed CLI of $h (the clone), as the user of $h would run it
ss() { HOME=$h sh "$h/.local/share/server-shell/bin/server-shell" "$@"; }
state() { cat "$h/.local/state/server-shell/state"; }
# list_line NAME: the list line of NAME, fields split by single spaces
list_line() { printf '%s\n' "$out" | awk -F'\t' -v n="$1" '$1 == n { $1 = $1; print }'; }

# --- CLI on the PATH, list ------------------------------------------------------

h=$(seeded_home root)
out=$(inst 2>&1); rc=$?
check "minimal install: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "CLI: ~/.local/bin/server-shell links the clone" [ "$(readlink "$h/.local/bin/server-shell")" = "$h/.local/share/server-shell/bin/server-shell" ]
out=$(cd "$h" && HOME=$h zsh -i -c 'server-shell list' 2>&1); rc=$?
check "CLI on the PATH: zsh -i -c 'server-shell list' exits 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "list: starship installed, with origin and version" eval 'list_line starship | grep -Eq "^starship installed (present|apt|release) [0-9]"'
check "list: fzf not installed" eval '[ "$(list_line fzf)" = "fzf -" ]'
check "list: a line per selectable component" eval 'list_line fzf-tab | grep -q "^fzf-tab -"'
minimal_home=$h

out=$(ss list foo 2>&1); rc=$?
check "list foo: exit != 0" exited_nonzero
check "list foo: shows usage" out_has usage

h=$(mktemp -d)
out=$(HOME=$h sh "$SRC/bin/server-shell" list 2>&1); rc=$?
check "list without an install: exit 0" [ "$rc" -eq 0 ]
check "list without an install: starship not installed" eval '[ "$(list_line starship)" = "starship -" ]'
check "list without an install: changes nothing" empty_dir "$h"

# --- doctor -------------------------------------------------------------------------

h=$minimal_home
out=$(ss doctor 2>&1); rc=$?
check "doctor, healthy install: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
# root's login shell in the image is not zsh
check "doctor, login shell not zsh: a warning" out_has "warning: .*login shell"
check "doctor, clean clone: no warning about the clone" eval '! out_has "warning: .*clone"'
# what `mise use -g` does through the ~/.config/mise/config.toml link
C="$h/.local/share/server-shell"
printf 'go = "1"\n' >> "$C/profile/mise.toml"
out=$(ss doctor 2>&1); rc=$?
check "doctor, changed clone: exit 0" [ "$rc" -eq 0 ]
check "doctor, changed clone: warns, names the file and update" eval 'out_has "warning: .*clone.*update" && out_has "profile/mise.toml"'
check "doctor, changed clone: file left changed" grep -q '^go = ' "$C/profile/mise.toml"
git -C "$C" checkout -q -- profile/mise.toml
rm "$h/.config/starship.toml"
out=$(ss doctor 2>&1); rc=$?
check "doctor, starship.toml deleted: exit != 0" exited_nonzero
check "doctor, starship.toml deleted: names it" out_has "problem: .*$h/.config/starship.toml"
check "doctor: changes nothing" [ ! -e "$h/.config/starship.toml" ]

h=$(mktemp -d)
out=$(HOME=$h sh "$SRC/bin/server-shell" doctor 2>&1); rc=$?
check "doctor without an install: exit != 0" exited_nonzero
check "doctor without an install: says there is none" out_has "no install"
check "doctor without an install: changes nothing" empty_dir "$h"

# --- uninstall one component (root) ---------------------------------------------

h=$(seeded_home root)
mkdir -p "$h/.config"; printf 'mine\n' > "$h/.config/starship.toml"
printf '[user]\n\tname = Someone\n' > "$h/.gitconfig"
out=$(inst --profile server --with mtr 2>&1); rc=$?
check "server --with mtr: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
# jq: on the system before this install (the image put it there)
check "jq already there: origin present" sh -c 'printf "%s\n" "$1" | grep -qx "component	jq	present"' _ "$(state)"

before=$(state)
out=$(ss uninstall fzf 2>&1); rc=$?
check "uninstall fzf with fzf-tab installed: exit != 0" exited_nonzero
check "uninstall fzf with fzf-tab installed: names both" eval 'out_has "fzf-tab" && out_has "fzf\b"'
check "uninstall fzf with fzf-tab installed: state unchanged" [ "$(state)" = "$before" ]

for bad in zsh dust; do
  out=$(ss uninstall "$bad" 2>&1); rc=$?
  check "uninstall $bad: exit != 0" exited_nonzero
  check "uninstall $bad: state unchanged" [ "$(state)" = "$before" ]
done
out=$(ss uninstall zsh 2>&1)
check "uninstall zsh: lists the selectable components" out_has starship
out=$(ss uninstall dust 2>&1)
check "uninstall dust (not installed): says so" out_has "dust is not installed"

out=$(ss uninstall fzf-tab 2>&1); rc=$?
check "uninstall fzf-tab: exit 0" [ "$rc" -eq 0 ]
check "uninstall fzf-tab: out of the state" sh -c '! printf "%s\n" "$1" | grep -q "^component	fzf-tab"' _ "$(state)"
check "uninstall fzf-tab: out of the plugin bundle" sh -c '! grep -q fzf-tab "$1/.zsh_plugins_post.zsh"' _ "$h"
err=$(cd "$h" && HOME=$h zsh -i -c exit 2>&1 >/dev/null); rc=$?
check "uninstall fzf-tab: zsh starts with exit 0" [ "$rc" -eq 0 ]
check "uninstall fzf-tab: zsh starts with no stderr" [ -z "$err" ]

out=$(ss uninstall mtr 2>&1); rc=$?
check "uninstall mtr (apt): exit 0" [ "$rc" -eq 0 ]
check "uninstall mtr (apt): package still installed" dpkg -s mtr-tiny
check "uninstall mtr (apt): prints the apt-get remove command" out_has "apt-get remove.* mtr-tiny"

out=$(ss uninstall jq 2>&1); rc=$?
check "uninstall jq (present): exit 0" [ "$rc" -eq 0 ]
check "uninstall jq (present): jq still there" command -v jq
check "uninstall jq (present): out of the state" sh -c '! printf "%s\n" "$1" | grep -q "^component	jq	"' _ "$(state)"

out=$(ss uninstall starship 2>&1); rc=$?
check "uninstall starship: exit 0" [ "$rc" -eq 0 ]
check "uninstall starship: own starship.toml restored" eval '[ ! -L "$h/.config/starship.toml" ] && [ "$(cat "$h/.config/starship.toml")" = mine ]'

out=$(ss uninstall delta 2>&1); rc=$?
check "uninstall delta: exit 0" [ "$rc" -eq 0 ]
check "uninstall delta: no include.path left" sh -c '! HOME=$1 git config --global --get-all include.path' _ "$h"
check "uninstall delta: user entries kept" [ "$(HOME=$h git config user.name)" = Someone ]

rm "$h/.tmux.conf"; printf 'own tmux\n' > "$h/.tmux.conf"
out=$(ss uninstall tmux 2>&1); rc=$?
check "uninstall tmux, link replaced by the user: exit 0" [ "$rc" -eq 0 ]
check "uninstall tmux, link replaced by the user: file kept" [ "$(cat "$h/.tmux.conf")" = "own tmux" ]
check "uninstall tmux, link replaced by the user: warns it was not restored" out_has "not restored"

if [ -L "$h/.local/bin/fd" ]; then
  out=$(ss uninstall fd 2>&1)
  check "uninstall fd: the fd symlink is gone" eval '[ ! -e "$h/.local/bin/fd" ] && [ ! -L "$h/.local/bin/fd" ]'
fi

h=$(mktemp -d)
out=$(HOME=$h sh "$SRC/bin/server-shell" uninstall starship 2>&1); rc=$?
check "uninstall without an install: exit != 0" exited_nonzero
check "uninstall without an install: says there is none" out_has "no install"
check "uninstall without an install: changes nothing" empty_dir "$h"

# --- uninstall a release tool (nosudo, no fzf on the PATH) -----------------------

NOFZF=$(path_without fzf sudo starship)
h=$(seeded_home nosudo)
out=$(as_nosudo "$h" "SERVER_SHELL_REPO='$SRC' PATH='$NOFZF' sh '$SRC/tools/install.sh' --with fzf" 2>&1); rc=$?
check "nosudo --with fzf: fzf from the release" eval '[ "$rc" -eq 0 ] && [ -x "$h/.local/bin/fzf" ]'
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
out=$(as_nosudo "$h" "PATH='$NOFZF' sh '$h/.local/share/server-shell/bin/server-shell' uninstall fzf" 2>&1); rc=$?
check "uninstall fzf (release): exit 0" [ "$rc" -eq 0 ]
check "uninstall fzf (release): ~/.local/bin/fzf gone" [ ! -e "$h/.local/bin/fzf" ]
check "uninstall fzf (release): out of the state" sh -c '! grep -q "^component	fzf	" "$1"' _ "$h/.local/state/server-shell/state"

# --- uninstall a release as a tree (root, offline: a fake treetool) --------------

T=$(mktemp -d)
cp -R "$SRC/." "$T/repo"
tree_release "$T/rel" 1.0.0
tree_line "$T/rel" 1.0.0 >> "$T/repo/catalog.txt"
tcli() { HOME=$h sh "$T/repo/bin/server-shell" "$@"; }
tree_gone() { [ ! -e "$h/.local/bin/treebin" ] && [ ! -L "$h/.local/bin/treebin" ] && [ ! -e "$h/.local/lib/treetool" ]; }
h=$(seeded_home root)
out=$(tcli install --with treetool 2>&1); rc=$?
check "--with treetool: the tree and its link" eval '[ "$rc" -eq 0 ] && [ -L "$h/.local/bin/treebin" ] && [ -d "$h/.local/lib/treetool/share" ]'
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
out=$(tcli uninstall treetool 2>&1); rc=$?
check "uninstall treetool (tree): exit 0" [ "$rc" -eq 0 ]
check "uninstall treetool (tree): link and ~/.local/lib/treetool gone" tree_gone
check "uninstall treetool (tree): out of the state" sh -c '! grep -q "^component	treetool	" "$1"' _ "$h/.local/state/server-shell/state"
h=$(seeded_home root)
out=$(tcli install --with treetool 2>&1)
out=$(tcli uninstall 2>&1); rc=$?
check "uninstall all with a tree: exit 0, link and tree gone" eval '[ "$rc" -eq 0 ] && tree_gone'

# update with a new pin of the tree: an origin repo the test commits to
tree_release "$T/rel" 2.0.0
git clone -q "$SRC" "$T/origin"
tree_line "$T/rel" 1.0.0 >> "$T/origin/catalog.txt"
tcommit() { git -C "$T/origin" -c user.name=t -c user.email=t@t commit -qam "$1"; }
tcommit "treetool 1.0.0"
h=$(seeded_home root)
out=$(HOME=$h SERVER_SHELL_REPO=$T/origin sh "$T/origin/tools/install.sh" --with treetool 2>&1); rc=$?
check "tree from a clone: 1.0.0 installed" eval '[ "$rc" -eq 0 ] && [ "$("$h/.local/bin/treebin")" = "treebin 1.0.0" ]'
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
awk -v l="$(tree_line "$T/rel" 2.0.0)" -F'|' '$1 == "treetool" { print l; next } { print }' "$T/origin/catalog.txt" > "$T/cat"
cat "$T/cat" > "$T/origin/catalog.txt"
tcommit "treetool 2.0.0"
out=$(ss update 2>&1); rc=$?
check "update, tree pinned to 2.0.0: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "update, tree pinned to 2.0.0: the command reports 2.0.0" [ "$("$h/.local/bin/treebin")" = "treebin 2.0.0" ]
check "update, tree pinned to 2.0.0: only the new tree in ~/.local/lib/treetool" eval '[ ! -e "$h/.local/lib/treetool/share/only-1.0.0" ] && [ -e "$h/.local/lib/treetool/share/only-2.0.0" ] && [ "$(ls -A "$h/.local/lib")" = treetool ]'
check "update, tree pinned to 2.0.0: state has release 2.0.0" grep -qxF "$(printf 'component\ttreetool\trelease\t2.0.0')" "$h/.local/state/server-shell/state"
rm -rf "$T"

# --- uninstall everything (root) ------------------------------------------------

h=$(seeded_home root)
printf 'old zshrc\n' > "$h/.zshrc"
printf 'export FOO=1\n' > "$h/.env"
printf 'alias x=y\n' > "$h/.zshrc.local"
printf '[user]\n\tname = Someone\n' > "$h/.gitconfig"
user_files() { (cd "$h" && cksum .env .zshrc.local); }
before_user=$(user_files)
# date stub: every backup gets the same timestamp, so two backups of a file collide
fixed=$(mktemp -d); chmod 755 "$fixed"
printf '#!/bin/sh\necho 1700000000\n' > "$fixed/date"; chmod 755 "$fixed/date"
out=$(PATH="$fixed:$PATH" inst --with delta,mosh 2>&1); rc=$?
check "install for uninstall: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
# mosh: an apt package not installed by the image or the scenarios above
# a 2nd backup of ~/.zshrc in the same second: the link replaced by a file, installed again
rm "$h/.zshrc"; printf 'second zshrc\n' > "$h/.zshrc"
out=$(PATH="$fixed:$PATH" inst 2>&1)
second=$(awk -F'\t' -v d="$h/.zshrc" '$1 == "backup" && $2 == d { print $3 }' "$h/.local/state/server-shell/state" | sed -n 2p)
check "two backups of ~/.zshrc in the state" [ -n "$second" ]
check "same-second backups: both kept, different names" eval '[ "$(cat "$h/.zshrc-1700000000")" = "old zshrc" ] && [ "$(cat "$second")" = "second zshrc" ]'
# as if chsh had run, from /bin/sh
printf 'shell\t/bin/sh\n' >> "$h/.local/state/server-shell/state"
# a shell started once, so its cache exists
(cd "$h" && HOME=$h zsh -i -c exit >/dev/null 2>&1)

out=$(ss uninstall 2>&1); rc=$?
check "uninstall: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "uninstall: ~/.zshrc is the oldest backup" eval '[ ! -L "$h/.zshrc" ] && [ "$(cat "$h/.zshrc")" = "old zshrc" ]'
check "uninstall: the other backup stays and is listed" eval '[ -e "$second" ] && out_has "$second"'
check "uninstall: ~/.env and ~/.zshrc.local untouched" [ "$(user_files)" = "$before_user" ]
for f in .local/share/server-shell .local/state/server-shell .local/share/antidote .zsh_plugins.zsh \
  .zsh_plugins_post.zsh .local/bin/server-shell .config/starship.toml .cache/antidote .cache/server-shell; do
  check "uninstall: no ~/$f left" eval '[ ! -e "$h/$f" ] && [ ! -L "$h/$f" ]'
done
check "uninstall: user gitconfig kept, no include.path" eval '[ "$(HOME=$h git config user.name)" = Someone ] && ! HOME=$h git config --global --get-all include.path'
check "uninstall: mosh package still installed" dpkg -s mosh
check "uninstall: prints the apt-get remove command" out_has "apt-get remove.* mosh"
check "uninstall, no terminal: prints chsh back to the previous shell" out_has "chsh -s /bin/sh"

out=$(inst 2>&1); rc=$?
check "install again after uninstall: exit 0" [ "$rc" -eq 0 ]
err=$(cd "$h" && HOME=$h zsh -i -c exit 2>&1 >/dev/null); rc=$?
check "install again after uninstall: zsh starts with exit 0" [ "$rc" -eq 0 ]
check "install again after uninstall: zsh starts with no stderr" [ -z "$err" ]
out=$(ss uninstall 2>&1)
check "uninstall without a chsh: no chsh in the output" sh -c '! printf "%s" "$1" | grep -q chsh' _ "$out"

# chsh back at a terminal: answered y (changes root's shell, put back)
prev=$(getent passwd root | cut -d: -f7)
out=$(inst 2>&1)
printf 'shell\t/bin/sh\n' >> "$h/.local/state/server-shell/state"
f=$(mktemp); chmod 755 "$f"
printf 'cd %s && HOME=%s sh %s/.local/bin/server-shell uninstall\n' "$h" "$h" "$h" > "$f"
out=$(printf 'y\n' | script -qec "sh $f" /dev/null 2>&1); rc=$?
check "uninstall at a terminal: asks to put the shell back" out_has "/bin/sh your login shell again"
check "uninstall at a terminal, answer y: login shell is /bin/sh" [ "$(getent passwd root | cut -d: -f7)" = /bin/sh ]
usermod -s "$prev" root

# --- oh-my-zsh migration ------------------------------------------------------------

omz_home() {
  h=$(seeded_home root)
  mkdir -p "$h/.oh-my-zsh"; printf 'omz\n' > "$h/.oh-my-zsh/oh-my-zsh.sh"
  printf 'omz zshrc\n' > "$h/.zshrc"
}
omz_kept() { [ "$(cat "$h/.oh-my-zsh/oh-my-zsh.sh")" = omz ]; }

omz_home
out=$(inst 2>&1); rc=$?
check "oh-my-zsh, no terminal, no --yes: exit 0" [ "$rc" -eq 0 ]
check "oh-my-zsh, no terminal, no --yes: left as is" omz_kept
check "oh-my-zsh, no terminal, no --yes: a warning" out_has "oh-my-zsh"

omz_home
f=$(mktemp); chmod 755 "$f"
printf 'cd %s && HOME=%s SERVER_SHELL_REPO=%s sh %s/tools/install.sh --profile minimal\n' "$h" "$h" "$SRC" "$SRC" > "$f"
# n to oh-my-zsh, n to chsh, Enter (none) to the environment question
out=$(printf 'n\nn\n\n' | script -qec "sh $f" /dev/null 2>&1); rc=$?
check "oh-my-zsh, terminal, answer n: asked" out_has "oh-my-zsh.*\[y/N\]"
check "oh-my-zsh, terminal, answer n: left as is" omz_kept

omz_home
out=$(inst --yes 2>&1); rc=$?
check "oh-my-zsh --yes: exit 0" [ "$rc" -eq 0 ]
moved=; for d in "$h"/.oh-my-zsh-*; do [ -d "$d" ] && moved=$d; done
check "oh-my-zsh --yes: moved to ~/.oh-my-zsh-<timestamp>" eval '[ ! -e "$h/.oh-my-zsh" ] && [ "$(cat "$moved/oh-my-zsh.sh")" = omz ]'
check "oh-my-zsh --yes: backup in the state" grep -qxF "$(printf 'backup\t%s\t%s' "$h/.oh-my-zsh" "$moved")" "$h/.local/state/server-shell/state"
out=$(ss uninstall 2>&1); rc=$?
check "oh-my-zsh migrated, uninstall: exit 0" [ "$rc" -eq 0 ]
check "oh-my-zsh migrated, uninstall: ~/.oh-my-zsh back" omz_kept
check "oh-my-zsh migrated, uninstall: old ~/.zshrc back" [ "$(cat "$h/.zshrc")" = "omz zshrc" ]

# --- update ------------------------------------------------------------------------

# An origin repo the test can commit to, instead of the working tree
o=$(mktemp -d)/origin
git clone -q "$SRC" "$o"
commit_o() { git -C "$o" -c user.name=t -c user.email=t@t commit -qam "$1"; }
h=$(seeded_home root)
mkdir -p "$h/.oh-my-zsh"; printf 'omz\n' > "$h/.oh-my-zsh/oh-my-zsh.sh"
out=$(HOME=$h SERVER_SHELL_REPO=$o sh "$o/tools/install.sh" --profile server --without starship 2>&1); rc=$?
check "update setup, server without starship: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
# upstream: dust joins the server profile, and a marker file
awk -F'|' -v OFS='|' '$1 == "dust" { $3 = "server dev" } { print }' "$o/catalog.txt" > "$o/catalog.new"
mv "$o/catalog.new" "$o/catalog.txt"
printf 'marker\n' > "$o/UPDATE_MARKER"; git -C "$o" add UPDATE_MARKER
commit_o "dust in server"

f=$(mktemp); chmod 755 "$f"
printf 'cd %s && HOME=%s sh %s/.local/bin/server-shell update\n' "$h" "$h" "$h" > "$f"
out=$(printf 'y\ny\ny\n' | script -qec "sh $f" /dev/null 2>&1); rc=$?
check "update: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "update: the new commit is pulled" [ -e "$h/.local/share/server-shell/UPDATE_MARKER" ]
check "update: a tool new to the profile is not installed" sh -c '! grep -q "^component	dust" "$1"' _ "$h/.local/state/server-shell/state"
check "update: starship, left out at install, still not installed" sh -c '! grep -q "^component	starship" "$1"' _ "$h/.local/state/server-shell/state"
check "update in a terminal: no question" sh -c '! printf "%s" "$1" | grep -q "\[y/N\]"' _ "$out"
check "update in a terminal: ~/.oh-my-zsh left as is" [ "$(cat "$h/.oh-my-zsh/oh-my-zsh.sh")" = omz ]

# clone and origin diverged: pull fails, nothing changes
git -C "$h/.local/share/server-shell" -c user.name=t -c user.email=t@t commit -q --allow-empty -m local
printf 'x\n' >> "$o/UPDATE_MARKER"; commit_o upstream
before=$(state)
out=$(ss update 2>&1); rc=$?
check "update, diverged clone: exit != 0" exited_nonzero
check "update, diverged clone: names the clone" out_has "$h/.local/share/server-shell"
check "update, diverged clone: state unchanged" [ "$(state)" = "$before" ]

h=$(mktemp -d)
out=$(HOME=$h sh "$SRC/bin/server-shell" update 2>&1); rc=$?
check "update without an install: exit != 0" exited_nonzero
check "update without an install: says there is none" out_has "no install"
check "update without an install: changes nothing" empty_dir "$h"

[ "$FAILS" -eq 0 ] || { echo "$FAILS scenario(s) failed" >&2; exit 1; }
echo "OK: all lifecycle scenarios passed"
