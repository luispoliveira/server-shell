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
# The image installs the "server" profile as root: hide starship and tmux from nosudo
NOSTAR=$(path_without starship sudo tmux)
NOCURL=$(path_without starship sudo curl fzf)

# Menu order, as the CLI lists it: catalog tools plus components that declare PROFILES
menu_names() {
  { grep -v '^#' "$SRC/catalog.txt" | grep . | cut -d'|' -f1
    grep -l '^PROFILES=' "$SRC"/components/*.sh | sed 's#.*/##; s#\.sh$##'; } | LC_ALL=C sort
}
num_of() { menu_names | grep -nxF "$1" | cut -d: -f1; }
STAR=$(num_of starship)
LAST=$(menu_names | wc -l)
BAD=$((LAST + 1))

state_has() { awk -F'\t' -v n="$1" '$1 == "component" && $2 == n { f = 1 } END { exit !f }' "$h/.local/state/server-shell/state"; }
state_lacks() { ! state_has "$1"; }
no_dup_state() { [ -z "$(sort "$h/.local/state/server-shell/state" | uniq -d)" ]; }
not_installed() { [ ! -e "$h/.zshrc" ] && [ ! -e "$h/.local/state/server-shell/state" ]; }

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

h=$(mktemp -d)
out=$(HOME=$h sh "$CLI" install --profile server --without fzf 2>&1); rc=$?
check "--without fzf with fzf-tab selected: exit != 0" exited_nonzero
check "--without fzf with fzf-tab selected: names both" eval 'out_has "fzf-tab" && out_has "fzf\b"'
check "--without fzf with fzf-tab selected: changes nothing" empty_dir "$h"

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

h=$(seeded_home root)
out=$(HOME=$h sh "$CLI" install --with jq 2>&1); rc=$?
check "--with jq (catalog tool): exit 0" [ "$rc" -eq 0 ]
check "--with jq (catalog tool): in the state" state_has jq

h=$(seeded_home root)
out=$(HOME=$h sh "$CLI" install --with fzf-tab 2>&1); rc=$?
check "--with fzf-tab: exit 0" [ "$rc" -eq 0 ]
fzf_first() {
  f=$(awk -F'\t' '$1 == "component" && $2 == "fzf" { print NR }' "$h/.local/state/server-shell/state")
  t=$(awk -F'\t' '$1 == "component" && $2 == "fzf-tab" { print NR }' "$h/.local/state/server-shell/state")
  [ -n "$f" ] && [ -n "$t" ] && [ "$f" -lt "$t" ]
}
check "--with fzf-tab: fzf installed before fzf-tab" fzf_first

h=$(seeded_home root)
out=$(HOME=$h sh "$CLI" install --profile server --with dust 2>&1); rc=$?
check "--profile server --with dust (optional): exit 0" [ "$rc" -eq 0 ]
check "--profile server --with dust (optional): dust in the state" state_has dust

h=$(seeded_home root)
out=$(HOME=$h sh "$CLI" install --profile dev 2>&1); rc=$?
check "--profile dev: exit 0" [ "$rc" -eq 0 ]
check "--profile dev: lazygit in the state" state_has lazygit
check "--profile dev: optional atuin not installed" state_lacks atuin

# --- skipped components (nosudo) ------------------------------------------------

h=$(seeded_home nosudo)
out=$(as_nosudo "$h" "PATH='$NOSTAR' sh '$CLI' install --with tmux" 2>&1); rc=$?
check "nosudo --with tmux: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "nosudo --with tmux: listed as skipped" eval 'printf "%s\n" "$out" | grep -A20 "skipped:" | grep -q tmux'
check "nosudo --with tmux: not in the state" state_lacks tmux

h=$(seeded_home nosudo)
out=$(as_nosudo "$h" "PATH='$NOCURL' sh '$CLI' install --with fzf-tab" 2>&1); rc=$?
check "no curl, --with fzf-tab: exit 0" [ "$rc" -eq 0 ]
check "no curl, --with fzf-tab: fzf-tab skipped, needs fzf" out_has "fzf-tab: needs fzf"
check "no curl, --with fzf-tab: neither in the state" eval 'state_lacks fzf && state_lacks fzf-tab'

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

# Default profile only on the 1st install: a later run without --profile adds nothing
# from a profile (the same HOME, installed above with --without starship)
out=$(as_nosudo "$h" "PATH='$NOSTAR' sh '$CLI' install" 2>&1); rc=$?
check "installed --without starship, rerun without options: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "installed --without starship, rerun without options: still no starship" eval 'state_lacks starship && [ ! -e "$h/.local/bin/starship" ]'
out=$(as_nosudo "$h" "PATH='$NOSTAR' sh '$CLI' install --with dust" 2>&1); rc=$?
check "installed --without starship, then --with dust: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "installed --without starship, then --with dust: dust installed" state_has dust
check "installed --without starship, then --with dust: still no starship" state_lacks starship
out=$(as_nosudo "$h" "PATH='$NOSTAR' sh '$CLI' install --profile ''" 2>&1); rc=$?
check "installed, then --profile '': still an unknown profile" eval 'exited_nonzero && out_has "unknown profile"'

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
out=$(tty_run nosudo "$h" "\\n$STAR\\n\\nn\\n" "sh $CLI install" 2>&1); rc=$?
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
out=$(tty_run nosudo "$h" "\\n$BAD 99999999999999999999\\n" "sh $CLI install" 2>&1); rc=$?
check "menu, number after the last: warning" out_has "invalid number: $BAD"
check "menu, number after the last: list shown again unchanged" [ "$(printf '%s' "$out" | grep -c "$STAR) \\[x\\] starship")" -eq 2 ]
check "menu: catalog tools listed" out_has ripgrep
check "menu, huge number: only the warning, no shell error" sh -c '! printf "%s" "$1" | grep -qi "out of range\|illegal number\|integer"' _ "$out"
check "menu, number after the last then end of input: nothing installed" not_installed

# Profile 3 (dev): lazygit ticked, optional dust not; then end of input
h=$(seeded_home nosudo)
out=$(tty_run nosudo "$h" '3\n' "sh $CLI install" 2>&1); rc=$?
check "menu, dev: lazygit ticked" out_has "$(num_of lazygit)) \[x\] lazygit"
check "menu, dev: optional dust not ticked" out_has "$(num_of dust)) \[ \] dust"
h=$(seeded_home nosudo)
out=$(tty_run nosudo "$h" '2\n' "sh $CLI install" 2>&1); rc=$?
check "menu, server: lazygit not ticked" out_has "$(num_of lazygit)) \[ \] lazygit"
check "menu, server: fzf-tab ticked" out_has "$(num_of fzf-tab)) \[x\] fzf-tab"

h=$(seeded_home nosudo)
out=$(tty_run nosudo "$h" '' "sh $CLI install" 2>&1); rc=$?
check "menu, no input at all: exit != 0" exited_nonzero
check "menu, no input at all: nothing installed" not_installed

# starship already installed in this HOME: shown as installed and cannot be unticked
h=$installed_home
out=$(tty_run root "$h" "\\n$STAR\\n\\nn\\n" "sh $CLI install" 2>&1); rc=$?
check "menu, installed component: marked installed" out_has "(installed)"
check "menu, installed component: points to uninstall" out_has uninstall
check "menu, installed component: still in the state" state_has starship
check "menu, installed component: link kept" [ "$(readlink "$h/.config/starship.toml")" = "$SRC/profile/starship.toml" ]

# chsh accepted: the state keeps the previous login shell (changes root's shell, put back)
prev=$(getent passwd root | cut -d: -f7)
h=$(seeded_home root)
out=$(tty_run root "$h" 'y\n' "sh $CLI install --profile minimal" 2>&1); rc=$?
check "chsh accepted: exit 0" [ "$rc" -eq 0 ]
check "chsh accepted: state records the previous shell" grep -qxF "$(printf 'shell\t%s' "$prev")" "$h/.local/state/server-shell/state"
usermod -s "$prev" root

[ "$FAILS" -eq 0 ] || { echo "$FAILS scenario(s) failed" >&2; exit 1; }
echo "OK: all selection scenarios passed"
