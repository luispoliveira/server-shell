# shellcheck shell=sh
# shellcheck disable=SC2154 # out and rc are set by the sourcing test before each check
# Helpers shared by tests/bootstrap.sh and tests/selection.sh (sourced, never run).

FAILS=0

ok() { echo "ok   - $1"; }
nok() { echo "FAIL - $1"; FAILS=$((FAILS + 1)); }
check() {
  name=$1; shift
  if "$@"; then ok "$name"; else nok "$name"; fi
}
out_has() { printf '%s\n' "$out" | grep -qi -- "$1"; }
exited_nonzero() { [ "$rc" -ne 0 ]; }

# Dir with a symlink to every command in the system PATH except the ones given
path_without() {
  d=$(mktemp -d); chmod 755 "$d"
  for dir in /usr/local/sbin /usr/local/bin /usr/sbin /usr/bin /sbin /bin; do
    [ -d "$dir" ] || continue
    for f in "$dir"/*; do
      [ -e "$f" ] || continue
      n=${f##*/}
      [ -e "$d/$n" ] && continue
      skip=0
      for x in "$@"; do [ "$n" = "$x" ] && skip=1; done
      [ "$skip" = 1 ] || ln -s "$f" "$d/$n"
    done
  done
  echo "$d"
}

empty_dir() { [ -z "$(ls -A "$1")" ]; }

# Throwaway HOME owned by the unprivileged user "nosudo"
nosudo_home() { d=$(mktemp -d); chown nosudo "$d"; echo "$d"; }
# as_nosudo HOME CMD: runs CMD as nosudo with that HOME
as_nosudo() { su nosudo -s /bin/sh -c "cd '$1' && HOME='$1' $2"; }

# Fingerprint of an install (links, state, bundle, backups): must not change on a 2nd run
snapshot() {
  readlink "$HOME/.zshrc" "$HOME/.config/starship.toml"
  cksum < "$HOME/.local/state/server-shell/state"
  cksum < "$HOME/.zsh_plugins.zsh"
  for f in "$HOME"/.zshrc-* "$HOME"/.config/starship.toml-*; do [ -e "$f" ] && echo "backup $f"; done
}
