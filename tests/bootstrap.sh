#!/bin/sh
# Installer scenarios that are not the happy path (spec: shell-installer).
# Runs as root inside the test image, each scenario with its own throwaway HOME:
#   docker run --rm --entrypoint sh <img> /src/tests/bootstrap.sh
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"

# --- bootstrap -------------------------------------------------------------

h=$(mktemp -d); t=$(mktemp)
sed '$d' "$SRC/tools/install.sh" > "$t"
HOME=$h SERVER_SHELL_REPO=$SRC sh "$t" >/dev/null 2>&1
check "truncated download changes nothing" empty_dir "$h"

h=$(mktemp -d)
out=$(HOME=$h SERVER_SHELL_REPO=$SRC PATH=$(path_without git) sh "$SRC/tools/install.sh" 2>&1); rc=$?
check "missing git: exit != 0" exited_nonzero
check "missing git: message names git" out_has git
check "missing git: changes nothing" empty_dir "$h"

# Clone whose history diverged from its origin: pull --ff-only must fail
h=$(mktemp -d); o=$(mktemp -d)/origin
git clone -q "$SRC" "$o"
git clone -q "$o" "$h/.local/share/server-shell"
git -C "$o" -c user.name=t -c user.email=t@t commit -q --allow-empty -m upstream
git -C "$h/.local/share/server-shell" -c user.name=t -c user.email=t@t commit -q --allow-empty -m local
out=$(HOME=$h SERVER_SHELL_REPO=$o sh "$SRC/tools/install.sh" 2>&1); rc=$?
check "diverged clone: exit != 0" exited_nonzero
check "diverged clone: message has the clone path" out_has "$h/.local/share/server-shell"
check "diverged clone: install did not run" [ ! -e "$h/.zshrc" ]

# --- CLI -------------------------------------------------------------------

h=$(mktemp -d)
out=$(HOME=$h sh "$SRC/bin/server-shell" foo 2>&1); rc=$?
check "unknown subcommand: exit != 0" exited_nonzero
check "unknown subcommand: shows usage" out_has usage
check "unknown subcommand: changes nothing" empty_dir "$h"

out=$(HOME=$h sh "$SRC/bin/server-shell" 2>&1); rc=$?
check "no subcommand: exit != 0" exited_nonzero
check "no subcommand: shows usage" out_has usage

# macOS, faked with a uname that says Darwin (no brew anywhere in the image)
darwin=$(mktemp -d); chmod 755 "$darwin"
printf '#!/bin/sh\necho Darwin\n' > "$darwin/uname"; chmod 755 "$darwin/uname"

h=$(mktemp -d)
out=$(HOME=$h PATH="$darwin:$PATH" sh "$SRC/bin/server-shell" install 2>&1); rc=$?
check "macOS as root: exit != 0" exited_nonzero
check "macOS as root: asks for a non-root user" out_has "as root"
check "macOS as root: changes nothing" empty_dir "$h"

h=$(nosudo_home)
out=$(as_nosudo "$h" "PATH='$darwin:$PATH' sh '$SRC/bin/server-shell' install" 2>&1); rc=$?
check "macOS without Homebrew: exit != 0" exited_nonzero
check "macOS without Homebrew: message names Homebrew" out_has homebrew
check "macOS without Homebrew: changes nothing" empty_dir "$h"

# Unsupported distro: a fake /etc/os-release, put back right after
cp /etc/os-release /tmp/os-release.bak
rm -f /etc/os-release; printf 'ID=alpine\n' > /etc/os-release
h=$(mktemp -d)
out=$(HOME=$h sh "$SRC/bin/server-shell" install 2>&1); rc=$?
rm -f /etc/os-release; cp /tmp/os-release.bak /etc/os-release
check "alpine: exit != 0" exited_nonzero
check "alpine: message names alpine" out_has alpine
check "alpine: changes nothing" empty_dir "$h"

# macOS zsh: the system /bin/zsh is the one proposed, even with another zsh first on the
# PATH (here /usr/bin/zsh; on a Mac, Homebrew's, which is not in /etc/shells)
out=$(sh -c '. "$1/lib/common.sh"; . "$1/components/zsh.sh"; OS_ID=macos
  login_shell() { echo /bin/bash; }; SERVER_SHELL_YES=1 install_zsh' _ "$SRC" 2>&1); rc=$?
check "macOS zsh: exit 0" [ "$rc" -eq 0 ]
check "macOS zsh: proposes chsh -s /bin/zsh" out_has "chsh -s /bin/zsh"

# --- full install twice over a HOME with user files ------------------------

h=$(mktemp -d)
printf 'old zshrc\n' > "$h/.zshrc"
mkdir -p "$h/.oh-my-zsh"; printf 'omz\n' > "$h/.oh-my-zsh/oh-my-zsh.sh"
printf 'export FOO=1\n' > "$h/.env"
printf 'alias x=y\n' > "$h/.zshrc.local"
user_files() { (cd "$h" && cksum .oh-my-zsh/oh-my-zsh.sh .env .zshrc.local && ls -A .oh-my-zsh); }
before_user=$(user_files)
clone="$h/.local/share/server-shell"
state="$h/.local/state/server-shell/state"

out1=$(HOME=$h SERVER_SHELL_REPO=$SRC sh "$SRC/tools/install.sh" 2>&1); rc1=$?
check "install: exit 0" [ "$rc1" -eq 0 ]
[ "$rc1" -eq 0 ] || printf '%s\n' "$out1"
check ".zshrc existing: now a symlink to the clone" [ "$(readlink "$h/.zshrc")" = "$clone/profile/.zshrc" ]
bak=; for f in "$h"/.zshrc-*; do [ -e "$f" ] && bak=$f && break; done
backup_has_old() { [ -n "$bak" ] && [ "$(cat "$bak")" = "old zshrc" ]; }
check ".zshrc existing: old content kept in a backup" backup_has_old
check "starship.toml: symlink to the clone" [ "$(readlink "$h/.config/starship.toml")" = "$clone/profile/starship.toml" ]
check "state: records the backup" grep -qxF "$(printf 'backup\t%s\t%s' "$h/.zshrc" "$bak")" "$state"
check "state: records the .zshrc link" grep -qxF "$(printf 'link\t%s\t%s' "$h/.zshrc" "$clone/profile/.zshrc")" "$state"

snap() { (cd "$h" && ls -d .zshrc-* .config/starship.toml-* 2>/dev/null; readlink .zshrc .config/starship.toml; cksum < "$state"); }
before=$(snap)
# A file the bootstrap would lose if it removed and re-cloned the clone
touch "$h/.local/share/server-shell/.git/ss-test-marker"
out2=$(HOME=$h SERVER_SHELL_REPO=$SRC sh "$SRC/tools/install.sh" 2>&1); rc2=$?
check "reinstall: exit 0" [ "$rc2" -eq 0 ]
[ "$rc2" -eq 0 ] || printf '%s\n' "$out2"
check "reinstall / symlink already right: no new backup, same links and state" [ "$(snap)" = "$before" ]
check "existing clone: pulled, not cloned again" [ -e "$h/.local/share/server-shell/.git/ss-test-marker" ]
check "user files untouched (~/.oh-my-zsh, ~/.env, ~/.zshrc.local)" [ "$(user_files)" = "$before_user" ]

# No terminal (docker run without -t): chsh is skipped and the command printed
out=$out1
check "no TTY: prints the chsh command" out_has "chsh -s"

# --- zsh component ----------------------------------------------------------

nozsh=$(path_without zsh sudo)
nh=$(nosudo_home)
out=$(as_nosudo "$nh" "PATH='$nozsh' sh '$SRC/bin/server-shell' install" 2>&1); rc=$?
check "zsh missing without privileges: exit != 0" exited_nonzero
check "zsh missing without privileges: says an administrator must install zsh" out_has administrator
check "zsh missing without privileges: nothing linked" [ ! -e "$nh/.zshrc" ]

# apt-get stub that records any call
stub=$(mktemp -d); chmod 755 "$stub"
printf '#!/bin/sh\necho "$@" >> %s/calls\nexit 1\n' "$stub" > "$stub/apt-get"; chmod 755 "$stub/apt-get"
chmod 777 "$stub"
nh=$(nosudo_home)
# A server without starship: hide the one the image build installed as root
out=$(as_nosudo "$nh" "SERVER_SHELL_REPO='$SRC' PATH='$stub:$(path_without sudo starship)' sh '$SRC/tools/install.sh'" 2>&1); rc=$?
check "user without sudo: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "user without sudo: no apt-get call" [ ! -e "$stub/calls" ]
check "user without sudo: starship in ~/.local/bin" [ -x "$nh/.local/bin/starship" ]

# curl | sh -s -- <args>: the script comes on stdin and the args reach the install
nh=$(nosudo_home)
out=$(as_nosudo "$nh" "SERVER_SHELL_REPO='$SRC' PATH='$(path_without sudo starship)' sh -s -- --without starship < '$SRC/tools/install.sh'" 2>&1); rc=$?
check "sh -s -- --without starship: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "sh -s -- --without starship: install ran" [ -L "$nh/.zshrc" ]
check "sh -s -- --without starship: no starship installed" [ ! -e "$nh/.local/bin/starship" ]

# --- starship component ------------------------------------------------------

# Wrong sha256 in a copy of the catalog: starship is skipped, the rest still installs
nostar=$(path_without starship sudo)
nh=$(nosudo_home)
bad=$(mktemp -d)
cp -R "$SRC/." "$bad"
z=$(printf '0%.0s' $(seq 64))
awk -F'|' -v OFS='|' -v z="$z" '$1 == "starship" { $11 = z; $12 = z } { print }' "$SRC/catalog.txt" > "$bad/catalog.txt"
chmod -R a+rX "$bad"
out=$(as_nosudo "$nh" "PATH='$nostar' sh '$bad/bin/server-shell' install" 2>&1); rc=$?
check "starship wrong checksum: exit 0" [ "$rc" -eq 0 ]
check "starship wrong checksum: skipped, says the sha256 does not match" out_has "starship: .*sha256"
check "starship wrong checksum: no binary installed" [ ! -e "$nh/.local/bin/starship" ]
check "starship wrong checksum: starship.toml not linked" [ ! -e "$nh/.config/starship.toml" ]

# Root install from the image build: apt where the package exists, else the release
# shellcheck source=/dev/null
. /etc/os-release
VERSION_ID=${VERSION_ID:-testing} # debian:testing has none, and set -u would abort
if [ "$ID:$VERSION_ID" = ubuntu:24.04 ]; then
  check "Ubuntu 24.04 as root: starship from the release in ~/.local/bin" [ -x /root/.local/bin/starship ]
  check "Ubuntu 24.04 as root: no starship apt package" sh -c '! dpkg -s starship >/dev/null 2>&1'
else
  check "$ID $VERSION_ID as root: starship from apt" sh -c 'dpkg -s starship >/dev/null 2>&1'
fi

# Login shell already zsh: no question, no chsh hint (changes root's shell, so it runs last)
usermod -s "$(command -v zsh)" root
out=$(HOME=$h SERVER_SHELL_REPO=$SRC sh "$SRC/tools/install.sh" 2>&1)
check "already zsh: no chsh" sh -c "! printf '%s\n' \"\$1\" | grep -q chsh" _ "$out"

[ "$FAILS" -eq 0 ] || { echo "$FAILS scenario(s) failed" >&2; exit 1; }
echo "OK: all bootstrap scenarios passed"
