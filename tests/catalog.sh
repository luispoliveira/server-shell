#!/bin/sh
# shellcheck disable=SC2016 # checks go to eval in single quotes on purpose (expanded there)
# Tool catalog (spec: tool-catalog): tools/pin, catalog format, install sources,
# skipped components, tmux/delta config. Runs as root in the "nosudo" image (zsh, nothing
# installed yet, so no tool is already on the PATH):
#   docker run --rm --entrypoint sh server-shell:nosudo /src/tests/catalog.sh
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"
TMP=$(mktemp -d)
chmod 755 "$TMP"
trap 'rm -rf "$TMP"' EXIT

# Copy of the repo (a git repo, like the clone the bootstrap makes) to edit freely
repo_copy() {
  d=$(mktemp -d "$TMP/repo.XXXXXX")
  cp -R "$SRC/." "$d"
  chmod -R a+rX "$d"
  echo "$d"
}

# --- tools/pin (offline: releases are file:// URLs) ---
R=$(repo_copy)
mkdir -p "$TMP/rel/fake-1.2.3"
printf '#!/bin/sh\necho fake 1.2.3\n' > "$TMP/rel/fake-1.2.3/fakebin"
tar -czf "$TMP/rel/fake-1.2.3-amd64.tar.gz" -C "$TMP/rel" fake-1.2.3
printf 'other\n' > "$TMP/rel/other"
tar -czf "$TMP/rel/fake-1.2.3-arm64.tar.gz" -C "$TMP/rel" other
cp "$TMP/rel/fake-1.2.3-amd64.tar.gz" "$TMP/rel/good-1.2.3-arm64.tar.gz"
cp "$TMP/rel/fake-1.2.3-amd64.tar.gz" "$TMP/rel/good-1.2.3-amd64.tar.gz"
url="file://$TMP/rel/{name}-{version}-{arch}.tar.gz"
cat > "$R/catalog.txt" <<EOF
# test catalog
good|good||-||-|1.0.0|$(echo "$url" | sed 's/{name}/good/')|amd64,arm64|fake-{version}/fakebin|$(printf '0%.0s' $(seq 64))|$(printf '0%.0s' $(seq 64))|good tool
bad|bad||-||-|1.0.0|$(echo "$url" | sed 's/{name}/fake/')|amd64,arm64|fake-{version}/fakebin|||bad tool
treegood|tg||-||-|1.0.0|$(echo "$url" | sed 's/{name}/treegood/')|amd64,arm64|tree:tg-{version}/bin/tg|||tree tool
treebad|tg||-||-|1.0.0|$(echo "$url" | sed 's/{name}/treebad/')|amd64,arm64|tree:tg-{version}/bin/tg|||tree tool
EOF
mkdir -p "$TMP/rel/tg-1.2.3/bin" "$TMP/rel/tg-1.2.3/share"
printf '#!/bin/sh\necho tg\n' > "$TMP/rel/tg-1.2.3/bin/tg"
tar -czf "$TMP/rel/treegood-1.2.3-amd64.tar.gz" -C "$TMP/rel" tg-1.2.3
cp "$TMP/rel/treegood-1.2.3-amd64.tar.gz" "$TMP/rel/treegood-1.2.3-arm64.tar.gz"
cp "$TMP/rel/treegood-1.2.3-amd64.tar.gz" "$TMP/rel/treebad-1.2.3-amd64.tar.gz"
cp "$TMP/rel/fake-1.2.3-arm64.tar.gz" "$TMP/rel/treebad-1.2.3-arm64.tar.gz"
before=$(cksum < "$R/catalog.txt")
out=$(sh "$R/tools/pin" good 1.2.3 2>&1); rc=$?
sha_x=$(sha256sum "$TMP/rel/good-1.2.3-amd64.tar.gz" | cut -d' ' -f1)
want="good|good||-||-|1.2.3|file://$TMP/rel/good-{version}-{arch}.tar.gz|amd64,arm64|fake-{version}/fakebin|$sha_x|$sha_x|good tool"
pin_ok() { [ "$rc" -eq 0 ] && [ "$(printf '%s\n' "$out" | tail -n 1)" = "$want" ]; }
check "pin: prints the entry with the new version and both sha256" pin_ok
check "pin: catalog unchanged" [ "$(cksum < "$R/catalog.txt")" = "$before" ]
out=$(sh "$R/tools/pin" nosuch 1.0 2>&1); rc=$?
check "pin: unknown tool fails" exited_nonzero
out=$(sh "$R/tools/pin" bad 1.2.3 2>&1); rc=$?
check "pin: binary missing in one arch fails and names it" eval 'exited_nonzero && out_has aarch64'
out=$(sh "$R/tools/pin" treegood 1.2.3 2>&1); rc=$?
sha_t=$(sha256sum "$TMP/rel/treegood-1.2.3-amd64.tar.gz" | cut -d' ' -f1)
want="treegood|tg||-||-|1.2.3|file://$TMP/rel/treegood-{version}-{arch}.tar.gz|amd64,arm64|tree:tg-{version}/bin/tg|$sha_t|$sha_t|tree tool"
check "pin tree: prints the tree: mark, the new version and both sha256" pin_ok
out=$(sh "$R/tools/pin" treebad 1.2.3 2>&1); rc=$?
check "pin tree: binary missing in one arch fails and names it" eval 'exited_nonzero && out_has aarch64'
check "pin tree: the message names the binary without the tree: mark" eval 'out_has "tg-1.2.3/bin/tg is not in" && ! out_has "tree:"'

# --- tools/apt-report (apt lists from the network; real packages present in every distro) ---
R=$(repo_copy)
cat > "$R/catalog.txt" <<'EOF'
# test catalog
aptok|aptok||bash||-|1.0.0||||||apt, no minimum
aptold|aptold||bash|999|-|1.0.0||||||apt below the minimum
nopkg|nopkg||server-shell-no-such-pkg||-|1.0.0||||||no apt package
bash|bash||-||-|1.0.0||||||not in the catalog, but apt has it
EOF
before=$(cksum < "$R/catalog.txt")
dpkg_before=$(dpkg -l)
out=$(sh "$R/tools/apt-report" 2>&1); rc=$?
# row TOOL: the table row of TOOL
row() { printf '%s\n' "$out" | grep "^| $1 |"; }
check "apt-report: exit 0" [ "$rc" -eq 0 ]
# shellcheck source=/dev/null
check "apt-report: title has the distro" out_has "$(. /etc/os-release && echo "$PRETTY_NAME")"
check "apt-report: apt without a minimum is origin apt" eval 'row aptok | grep -q "| apt |"'
check "apt-report: apt row shows the candidate" eval 'row aptok | grep -q "^| aptok | bash | [0-9]"'
check "apt-report: apt below the minimum is release, apt < min" eval 'row aptold | grep -q "| release | apt < min"'
check "apt-report: missing package is release, no apt package" eval 'row nopkg | grep -q "| release | no apt package"'
check "apt-report: no package in the catalog is release, not in catalog" eval 'row bash | grep -q "| release | not in catalog"'
check "apt-report: flags the apt package with its candidate for review" eval 'row bash | grep -q "apt has bash [0-9][^ ]*: review"'
check "apt-report: catalog unchanged" [ "$(cksum < "$R/catalog.txt")" = "$before" ]
check "apt-report: installed packages unchanged" [ "$(dpkg -l)" = "$dpkg_before" ]
# without root or sudo apt is never an option: the report would be false, so it refuses
hn=$(nosudo_home)
out=$(as_nosudo "$hn" "sh $R/tools/apt-report" 2>&1); rc=$?
check "apt-report without privileges: fails" [ "$rc" -ne 0 ]
check "apt-report without privileges: says it needs root or sudo" out_has "needs root or sudo"

# --- catalog.txt format (offline) ---
C="$SRC/catalog.txt"
lines() { grep -v '^#' "$C" | grep .; }
bad_fields=$(lines | awk -F'|' 'NF != 13 { print $1 }')
check "format: every entry has 13 fields${bad_fields:+ (bad: $bad_fields)}" [ -z "$bad_fields" ]
bad_sha=$(lines | awk -F'|' '
  $8 == "" { if ($11 != "" || $12 != "") print $1; next }
  $11 !~ /^[0-9a-f]{64}$/ || $12 !~ /^[0-9a-f]{64}$/ { print $1 }')
check "format: sha256 are 64 hex (empty only without a release)${bad_sha:+ (bad: $bad_sha)}" [ -z "$bad_sha" ]
bad_prof=$(lines | awk -F'|' '{ n = split($3, p, " "); for (i = 1; i <= n; i++) if (p[i] !~ /^(minimal|server|dev)$/) print $1 }')
check "format: profiles are minimal, server or dev${bad_prof:+ (bad: $bad_prof)}" [ -z "$bad_prof" ]
bad_url=$(lines | awk -F'|' '$8 != "" && $8 !~ /\{version\}/ { print $1 }')
check "format: release URLs contain {version}${bad_url:+ (bad: $bad_url)}" [ -z "$bad_url" ]
# a tree: bin needs a release and must end in /bin/<command>
bad_tree() { awk -F'|' '$10 ~ /^tree:/ && ($8 == "" || substr($10, length($10) - length($2) - 4) != "/bin/" $2) { print $1 }'; }
bad_t=$(lines | bad_tree)
check "format: tree: only with a release and .../bin/<command>${bad_t:+ (bad: $bad_t)}" [ -z "$bad_t" ]
check "format: the tree: check flags a bad entry" [ "$(printf 'x|x|||||1|u{version}|a,b|tree:x/x||||\ny|y|||||1||a,b|tree:y/bin/y||||\nz|z|||||1|u|a,b|tree:z/bin/z||||\n' | bad_tree | tr '\n' ' ')" = "x y " ]
dups=$(lines | cut -d'|' -f1 | sort | uniq -d)
for f in "$SRC"/components/*.sh; do
  grep -q '^PROFILES=' "$f" || continue
  n=${f##*/}; n=${n%.sh}
  lines | cut -d'|' -f1 | grep -qxF "$n" && dups="$dups $n"
done
check "format: no duplicate names, none also in components/${dups:+ (dup: $dups)}" [ -z "$dups" ]
in_profile() { lines | awk -F'|' -v p="$1" '(" " $3 " ") ~ (" " p " ") { print $1 }' | sort | tr '\n' ' '; }
want_server="bat btop delta eza fd fzf jq lazydocker lnav ncdu ripgrep starship tmux zoxide "
check "format: minimal profile is starship" [ "$(in_profile minimal)" = "starship " ]
check "format: server profile tools" [ "$(in_profile server)" = "$want_server" ]
check "format: dev profile is server plus lazygit, mise, neovim and docker" [ "$(in_profile dev)" = "$(echo "${want_server}lazygit mise neovim docker" | tr ' ' '\n' | sort | tr '\n' ' ')" ]

# --- install_tool (needs the network; nosudo cases first, before root apt installs) ---
cat > "$TMP/drv.sh" <<'EOF'
# drv.sh REPO NAME: runs install_tool alone, prints "installed" or "skipped: <reason>"
ROOT=$1
. "$ROOT/lib/common.sh"
. "$ROOT/lib/catalog.sh"
detect_os
if install_tool "$2"; then echo installed; else echo "skipped: $SKIP_REASON"; fi
EOF
# apt stubs that leave a mark when called
mkdir -p "$TMP/aptstub"
for c in apt-get apt-cache; do
  printf '#!/bin/sh\ntouch "$HOME/apt-called"\nexit 1\n' > "$TMP/aptstub/$c"
  chmod 755 "$TMP/aptstub/$c"
done
# nos PATH-PREFIX REPO NAME: drv.sh as nosudo in $h
nos() { as_nosudo "$h" "PATH=$1:\$PATH sh $TMP/drv.sh $2 $3"; }
fzf_ge_048() { v=$("$1" --version | grep -o '^[0-9.]*'); dpkg --compare-versions "$v" ge 0.48; }

h=$(nosudo_home)
out=$(nos "$TMP/aptstub" "$SRC" fzf 2>&1; nos "$TMP/aptstub" "$SRC" ripgrep 2>&1)
check "nosudo: fzf and ripgrep from the release in ~/.local/bin" eval '[ -x "$h/.local/bin/fzf" ] && [ -x "$h/.local/bin/rg" ]'
check "nosudo: no apt command runs" [ ! -e "$h/apt-called" ]

printf '#!/bin/sh\necho "0.44.1 (old)"\n' > /usr/bin/fzf
chmod 755 /usr/bin/fzf
old=$(cksum < /usr/bin/fzf)
h=$(nosudo_home)
out=$(nos /nonexistent "$SRC" fzf 2>&1)
check "old fzf 0.44 in /usr/bin: release >= 0.48 in ~/.local/bin" eval '[ -x "$h/.local/bin/fzf" ] && fzf_ge_048 "$h/.local/bin/fzf"'
check "old fzf 0.44 in /usr/bin: left untouched" [ "$(cksum < /usr/bin/fzf)" = "$old" ]
rm -f /usr/bin/fzf

# Pinned version moves (offline, a fake tool whose --version never says its real version,
# like the sd 1.1.0 release that says 1.0.0): a release-origin install follows the pin
# recorded in the state; other origins are left alone (no package manager call either)
for v in 1.2.3 1.3.0 1.4.0; do
  mkdir -p "$TMP/vrel/v-$v"
  printf '#!/bin/sh\necho "verbin 0.0.1 (%s)"\n' "$v" > "$TMP/vrel/v-$v/verbin"
  chmod 755 "$TMP/vrel/v-$v/verbin"
  tar -czf "$TMP/vrel/verbin-$v-any.tar.gz" -C "$TMP/vrel" "v-$v"
done
chmod -R a+rX "$TMP/vrel"
R=$(repo_copy)
pin_verbin() {
  sha=$(sha256sum "$TMP/vrel/verbin-$1-any.tar.gz" | cut -d' ' -f1)
  printf 'verbin|verbin||verbin||-|%s|file://%s/vrel/verbin-{version}-{arch}.tar.gz|any,any|v-{version}/verbin|%s|%s|test tool\n' \
    "$1" "$TMP" "$sha" "$sha" > "$R/catalog.txt"
}
vst() { awk -F'\t' '$1 == "component" && $2 == "verbin" { print $3 " " $4 }' "$h/.local/state/server-shell/state"; }
set_origin() {
  awk -F'\t' -v OFS='\t' -v o="$1" '$1 == "component" && $2 == "verbin" { print $1, $2, o; next } { print }' \
    "$h/.local/state/server-shell/state" > "$TMP/st" && cat "$TMP/st" > "$h/.local/state/server-shell/state"
}
verbin_is() { case "$("$h/.local/bin/verbin")" in *"($1)") return 0 ;; esac; return 1; }
vcli() { as_nosudo "$h" "PATH=$TMP/aptstub:\$PATH sh $R/bin/server-shell install $*"; }
h=$(seeded_home nosudo)
pin_verbin 1.2.3; out=$(vcli --with verbin 2>&1)
check "fake release 1.2.3: installed, state has release 1.2.3" eval 'verbin_is 1.2.3 && [ "$(vst)" = "release 1.2.3" ]'
check "entry without tree: a plain file, nothing in ~/.local/lib" eval '[ -f "$h/.local/bin/verbin" ] && [ ! -L "$h/.local/bin/verbin" ] && [ ! -e "$h/.local/lib" ]'
pin_verbin 1.3.0; out=$(vcli 2>&1)
check "pin moves to 1.3.0: reinstalled, state has 1.3.0" eval 'verbin_is 1.3.0 && [ "$(vst)" = "release 1.3.0" ]'
out=$(vcli 2>&1)
check "pin unchanged, --version differs: not downloaded again" sh -c '! printf "%s" "$1" | grep -q "installing verbin"' _ "$out"
set_origin apt; pin_verbin 1.4.0; out=$(vcli 2>&1)
check "origin apt, pin moves: binary left as is" verbin_is 1.3.0
check "origin apt, pin moves: no package manager call" [ ! -e "$h/apt-called" ]
set_origin present; out=$(vcli 2>&1)
check "origin present, pin moves: binary left as is" verbin_is 1.3.0

# Release as a tree (offline, tree_release in helpers.sh)
zeros=$(printf '0%.0s' $(seq 64))
for v in 1.0.0 2.0.0; do tree_release "$TMP/trel" "$v"; done
# pin_tree VERSION [SHA]: the catalog has only treetool, pinned to VERSION
pin_tree() { tree_line "$TMP/trel" "$@" > "$R/catalog.txt"; }
tst() { awk -F'\t' '$1 == "component" && $2 == "treetool" { print $3 " " $4 }' "$h/.local/state/server-shell/state"; }
tree_is() {
  [ "$(readlink "$h/.local/bin/treebin")" = "$h/.local/lib/treetool/bin/treebin" ] &&
    [ "$(as_nosudo "$h" "$h/.local/bin/treebin")" = "treebin $1" ]
}
tree_fp() { ls -lR "$h/.local/lib" "$h/.local/bin" 2>&1; }
R=$(repo_copy)
h=$(seeded_home nosudo)
pin_tree 1.0.0; out=$(vcli --with treetool 2>&1)
check "tree 1.0.0: tree in ~/.local/lib/treetool, ~/.local/bin/treebin links into it" tree_is 1.0.0
check "tree 1.0.0: state has release 1.0.0" [ "$(tst)" = "release 1.0.0" ]
pin_tree 2.0.0; out=$(vcli 2>&1)
check "tree pin moves to 2.0.0: tree replaced, state has 2.0.0" eval 'tree_is 2.0.0 && [ "$(tst)" = "release 2.0.0" ]'
check "tree pin moves to 2.0.0: no file of 1.0.0 left, no leftover dir" eval '[ ! -e "$h/.local/lib/treetool/share/only-1.0.0" ] && [ "$(ls -A "$h/.local/lib")" = treetool ]'
before=$(tree_fp)
pin_tree 1.0.0 "$zeros"; out=$(vcli 2>&1)
check "tree, wrong sha256: skipped, ~/.local/lib and ~/.local/bin unchanged" eval 'out_has "treetool: .*sha256" && [ "$(tree_fp)" = "$before" ]'
h=$(nosudo_home)
out=$(nos /nonexistent "$R" treetool 2>&1)
check "tree, wrong sha256, fresh: skipped, nothing created" eval 'out_has "skipped: .*sha256" && [ ! -e "$h/.local/lib/treetool" ] && [ ! -e "$h/.local/bin/treebin" ]'

R=$(repo_copy)
awk -F'|' -v OFS='|' -v z="$zeros" '$1 == "ripgrep" { $11 = z; $12 = z } { print }' "$SRC/catalog.txt" > "$R/catalog.txt"
h=$(nosudo_home)
out=$(nos /nonexistent "$R" ripgrep 2>&1)
check "wrong sha256: skipped, no binary" eval 'out_has "skipped: .*sha256" && [ ! -e "$h/.local/bin/rg" ]'

h=$(nosudo_home)
out=$(as_nosudo "$h" "PATH=$(path_without unzip) sh $TMP/drv.sh $SRC lnav" 2>&1)
check "no unzip: lnav skipped with that reason" eval 'out_has "skipped: .*unzip" && [ ! -e "$h/.local/bin/lnav" ]'

h=$(nosudo_home)
out=$(nos /nonexistent "$SRC" tmux 2>&1)
check "nosudo: tmux (no release) skipped" out_has 'skipped: .*no release'

export HOME="$TMP/roothome"
mkdir -p "$HOME"
out=$(for t in ripgrep fd bat; do sh "$TMP/drv.sh" "$SRC" "$t"; done 2>&1)
check "root: ripgrep, fd and bat from apt" eval 'dpkg -s ripgrep fd-find bat >/dev/null 2>&1 && [ ! -e "$HOME/.local/bin/rg" ]'
check "root: fd and bat commands work" eval 'PATH="$HOME/.local/bin:$PATH" fd --version >/dev/null && PATH="$HOME/.local/bin:$PATH" bat --version >/dev/null'
out=$(sh "$TMP/drv.sh" "$SRC" fzf 2>&1)
check "root: fzf >= 0.48 first in the PATH" eval 'fzf_ge_048 "$(PATH="$HOME/.local/bin:$PATH" command -v fzf)"'
out=$(sh "$TMP/drv.sh" "$SRC" yq 2>&1)
check "root: yq from the release, never the apt package" eval '[ -x "$HOME/.local/bin/yq" ] && ! dpkg -s yq >/dev/null 2>&1'

# --- tmux and delta config (CLI, root) ---
CLI="$SRC/bin/server-shell"
h=$(seeded_home root)
printf 'mine\n' > "$h/.tmux.conf"
out=$(HOME=$h sh "$CLI" install --with tmux 2>&1); rc=$?
check "--with tmux: exit 0" [ "$rc" -eq 0 ]
check "--with tmux: ~/.tmux.conf is the symlink" [ "$(readlink "$h/.tmux.conf")" = "$SRC/profile/tmux.conf" ]
check "--with tmux: own tmux.conf kept in a backup" eval '[ "$(cat "$h"/.tmux.conf-*)" = mine ]'
check "no delta: ~/.gitconfig not created" [ ! -e "$h/.gitconfig" ]
check "profile/tmux.conf loads, clipboard over OSC52 on" eval '[ "$(HOME=$h tmux -L sstest -f "$SRC/profile/tmux.conf" start-server \; show -gv set-clipboard \; kill-server 2>&1)" = on ]'

h=$(seeded_home root)
printf '[user]\n\tname = Someone\n[alias]\n\tst = status\n' > "$h/.gitconfig"
out=$(HOME=$h sh "$CLI" install --with delta 2>&1); rc=$?
check "--with delta: exit 0" [ "$rc" -eq 0 ]
check "--with delta: user entries kept" eval '[ "$(HOME=$h git config user.name)" = Someone ] && [ "$(HOME=$h git config alias.st)" = status ]'
check "--with delta: one include.path to delta.gitconfig" [ "$(HOME=$h git config --global --get-all include.path | grep -cxF "$SRC/profile/delta.gitconfig")" -eq 1 ]
check "--with delta: core.pager is delta" [ "$(HOME=$h git config core.pager)" = delta ]
check "--with delta: state records the include" grep -qxF "$(printf 'gitconfig-include\t%s' "$SRC/profile/delta.gitconfig")" "$h/.local/state/server-shell/state"
before=$(cksum < "$h/.gitconfig")
HOME=$h sh "$CLI" install >/dev/null 2>&1
check "--with delta, 2nd run: ~/.gitconfig unchanged" [ "$(cksum < "$h/.gitconfig")" = "$before" ]

if [ "$FAILS" -eq 0 ]; then echo "OK: catalog"; else echo "FAILED: $FAILS"; exit 1; fi
