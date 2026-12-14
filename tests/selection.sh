#!/bin/sh
# shellcheck disable=SC2016 # zsh/sh code goes to sh -c in single quotes on purpose (args via "$1")
# Component selection: profiles, flags, env vars, menu (spec: component-selection).
# Runs as root inside the test image, each scenario with its own throwaway HOME:
#   docker run --rm --entrypoint sh <img> /src/tests/selection.sh
# The menu needs a terminal: those scenarios run under script(1), which gives a pty.
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"

CLI="$SRC/bin/server-shell"
NOSTAR=$(path_without starship sudo)

state_has() { grep -qxF "$(printf 'component\t%s' "$1")" "$h/.local/state/server-shell/state"; }
state_lacks() { ! state_has "$1"; }
no_dup_state() { [ -z "$(sort "$h/.local/state/server-shell/state" | uniq -d)" ]; }
not_installed() { [ ! -e "$h/.zshrc" ] && [ ! -e "$h/.local/state/server-shell/state" ]; }

# HOME with the image's antidote clone, so installs do not hit the network for it
seeded_home() {
  d=$(mktemp -d)
  mkdir -p "$d/.local/share"
  cp -R /root/.local/share/antidote "$d/.local/share/"
  [ -d /root/.cache/antidote ] && mkdir -p "$d/.cache" && cp -R /root/.cache/antidote "$d/.cache/"
  chown -R "$1" "$d"
  echo "$d"
}

# tty_run USER HOME INPUT CMD: CMD (HOME set, nosudo without starship/sudo) in a pty fed INPUT
tty_run() {
  f=$(mktemp); chmod 755 "$f"
  if [ "$1" = root ]; then
    printf 'cd %s && HOME=%s %s\n' "$2" "$2" "$4" > "$f"
  else
    printf 'cd %s && HOME=%s PATH=%s %s\n' "$2" "$2" "$NOSTAR" "$4" > "$f"
  fi
  printf '%b' "$3" | su "$1" -s /bin/sh -c "script -qec 'sh $f' /dev/null"
}

# --- validation: fails before touching anything -------------------------------

h=$(mktemp -d)
out=$(HOME=$h sh "$CLI" install --without zsh 2>&1); rc=$?
check "--without zsh: exit != 0" exited_nonzero
check "--without zsh: lists the selectable components" out_has starship
check "--without zsh: changes nothing" empty_dir "$h"

out=$(HOME=$h sh "$CLI" install --profile full 2>&1); rc=$?
check "--profile full: exit != 0" exited_nonzero
check "--profile full: lists the profiles" sh -c 'printf "%s" "$1" | grep -q minimal && printf "%s" "$1" | grep -q server && printf "%s" "$1" | grep -q dev' _ "$out"
check "--profile full: changes nothing" empty_dir "$h"

for p in "minimal server" ""; do
  out=$(HOME=$h sh "$CLI" install --profile "$p" 2>&1); rc=$?
  check "--profile '$p': exit != 0" exited_nonzero
  check "--profile '$p': says unknown profile" out_has "unknown profile"
  check "--profile '$p': changes nothing" empty_dir "$h"
done

out=$(HOME=$h sh "$CLI" install --with foo 2>&1); rc=$?
check "--with foo: exit != 0" exited_nonzero
check "--with foo: names foo" out_has foo
check "--with foo: lists the selectable components" out_has starship
check "--with foo: changes nothing" empty_dir "$h"

out=$(HOME=$h sh "$CLI" install --with starship --without starship 2>&1); rc=$?
check "same name in --with and --without: exit != 0" exited_nonzero
check "same name in --with and --without: names it" out_has starship
check "same name in --with and --without: changes nothing" empty_dir "$h"

out=$(HOME=$h sh "$CLI" install --foo 2>&1); rc=$?
check "--foo: exit != 0" exited_nonzero
check "--foo: shows usage" out_has usage
check "--foo: changes nothing" empty_dir "$h"

out=$(HOME=$h sh "$CLI" install --profile 2>&1); rc=$?
check "--profile without a value: shows usage" out_has usage
check "--profile without a value: exit != 0" exited_nonzero

# --- state and profiles (root: starship from the image build) ------------------

h=$(seeded_home root)
out=$(HOME=$h sh "$CLI" install 2>&1); rc=$?
check "no terminal, no options: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "no terminal, no options: no menu" sh -c '! printf "%s" "$1" | grep -qi profile' _ "$out"
for c in zsh antidote starship; do
  check "minimal: state records component $c" state_has "$c"
done
HOME=$h sh "$CLI" install >/dev/null 2>&1
check "2nd run: no duplicate state lines" no_dup_state

out=$(HOME=$h sh "$CLI" install --without starship 2>&1); rc=$?
check "installed, then --without starship: exit 0" [ "$rc" -eq 0 ]
check "installed, then --without starship: starship.toml link kept" [ "$(readlink "$h/.config/starship.toml")" = "$SRC/profile/starship.toml" ]
check "installed, then --without starship: still in the state" state_has starship
installed_home=$h

h=$(seeded_home root)
out=$(HOME=$h sh "$CLI" install --profile server 2>&1); rc=$?
check "--profile server: exit 0" [ "$rc" -eq 0 ]
check "--profile server: starship in the state" state_has starship

# --- excluding starship (nosudo, no starship on the PATH) ----------------------

h=$(seeded_home nosudo)
mkdir -p "$h/.config"; printf 'mine\n' > "$h/.config/starship.toml"; chown -R nosudo "$h/.config"
out=$(as_nosudo "$h" "PATH='$NOSTAR' sh '$CLI' install --without starship" 2>&1); rc=$?
check "--without starship: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "--without starship: no starship binary" [ ! -e "$h/.local/bin/starship" ]
check "--without starship: no component line" state_lacks starship
check "--without starship: base components recorded" state_has zsh
own_toml() { [ ! -L "$h/.config/starship.toml" ] && [ "$(cat "$h/.config/starship.toml")" = mine ]; }
check "--without starship: own starship.toml untouched" own_toml
check "--without starship: no starship.toml backup" sh -c '! ls "$1"/.config/starship.toml-* >/dev/null 2>&1' _ "$h"

h=$(seeded_home nosudo)
out=$(as_nosudo "$h" "SERVER_SHELL_WITHOUT=starship PATH='$NOSTAR' sh '$CLI' install" 2>&1); rc=$?
check "SERVER_SHELL_WITHOUT=starship: exit 0" [ "$rc" -eq 0 ]
check "SERVER_SHELL_WITHOUT=starship: no starship binary" [ ! -e "$h/.local/bin/starship" ]

h=$(seeded_home nosudo)
out=$(as_nosudo "$h" "SERVER_SHELL_WITHOUT=starship PATH='$NOSTAR' sh '$CLI' install --without ''" 2>&1); rc=$?
check "flag beats env var: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "flag beats env var: starship installed" [ -x "$h/.local/bin/starship" ]

# --- terminal ---------------------------------------------------------------------

# root's login shell is not zsh in the image: --yes skips chsh and prints it
h=$(seeded_home root)
out=$(tty_run root "$h" '' "sh $CLI install --yes" 2>&1); rc=$?
check "--yes in a terminal: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "--yes in a terminal: no menu" sh -c '! printf "%s" "$1" | grep -qi profile' _ "$out"
check "--yes in a terminal: no chsh question" sh -c '! printf "%s" "$1" | grep -q "\[y/N\]"' _ "$out"
check "--yes in a terminal: prints the chsh command" out_has "chsh -s"
check "--yes in a terminal: minimal applied" state_has starship

h=$(seeded_home root)
out=$(tty_run root "$h" 'n\n' "sh $CLI install --profile server" 2>&1); rc=$?
check "terminal with --profile: no menu" sh -c '! printf "%s" "$1" | grep -qi profile' _ "$out"

# Enter (minimal), toggle 1 (starship) off, Enter; then "n" to the chsh question
h=$(seeded_home nosudo)
out=$(tty_run nosudo "$h" '\n1\n\nn\n' "sh $CLI install" 2>&1); rc=$?
check "menu, starship off: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "menu, starship off: no starship binary" [ ! -e "$h/.local/bin/starship" ]
check "menu, starship off: no component line" state_lacks starship
check "menu, starship off: base installed" state_has antidote

h=$(seeded_home nosudo)
out=$(tty_run nosudo "$h" '9\n' "sh $CLI install" 2>&1); rc=$?
check "menu, profile 9: question asked again" [ "$(printf '%s' "$out" | grep -oi 'profile' | wc -l)" -ge 2 ]
check "menu, then end of input: exit != 0" exited_nonzero
check "menu, then end of input: nothing installed" not_installed

h=$(seeded_home nosudo)
out=$(tty_run nosudo "$h" '\n7 99999999999999999999\n' "sh $CLI install" 2>&1); rc=$?
check "menu, number 7: warning" out_has "invalid number: 7"
check "menu, number 7: list shown again unchanged" [ "$(printf '%s' "$out" | grep -c '1) \[x\] starship')" -eq 2 ]
check "menu, huge number: only the warning, no shell error" sh -c '! printf "%s" "$1" | grep -qi "out of range\|illegal number\|integer"' _ "$out"
check "menu, number 7 then end of input: nothing installed" not_installed

h=$(seeded_home nosudo)
out=$(tty_run nosudo "$h" '' "sh $CLI install" 2>&1); rc=$?
check "menu, no input at all: exit != 0" exited_nonzero
check "menu, no input at all: nothing installed" not_installed

# starship already installed in this HOME: shown as installed and cannot be unticked
h=$installed_home
out=$(tty_run root "$h" '\n1\n\nn\n' "sh $CLI install" 2>&1); rc=$?
check "menu, installed component: marked installed" out_has "(installed)"
check "menu, installed component: points to uninstall" out_has uninstall
check "menu, installed component: still in the state" state_has starship
check "menu, installed component: link kept" [ "$(readlink "$h/.config/starship.toml")" = "$SRC/profile/starship.toml" ]

[ "$FAILS" -eq 0 ] || { echo "$FAILS scenario(s) failed" >&2; exit 1; }
echo "OK: all selection scenarios passed"
