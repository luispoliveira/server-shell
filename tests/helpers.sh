# shellcheck shell=sh
# shellcheck disable=SC2154 # out and rc are set by the sourcing test before each check
# Helpers shared by the tests (sourced, never run).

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

# HOME with the image's antidote clone, so installs do not hit the network for it
# seeded_home OWNER
seeded_home() {
  d=$(mktemp -d)
  mkdir -p "$d/.local/share"
  [ -d /root/.local/share/antidote ] && cp -R /root/.local/share/antidote "$d/.local/share/"
  [ -d /root/.cache/antidote ] && mkdir -p "$d/.cache" && cp -R /root/.cache/antidote "$d/.cache/"
  chown -R "$1" "$d"
  echo "$d"
}

# Throwaway HOME owned by the unprivileged user "nosudo"
nosudo_home() { d=$(mktemp -d); chown nosudo "$d"; echo "$d"; }
# as_nosudo HOME CMD: runs CMD as nosudo with that HOME
as_nosudo() { su nosudo -s /bin/sh -c "cd '$1' && HOME='$1' $2"; }

# Fingerprint of an install (links, state, bundles, ~/.gitconfig, backups): must not
# change on a 2nd run
snapshot() {
  readlink "$HOME/.zshrc" "$HOME/.config/starship.toml" "$HOME/.tmux.conf"
  for f in "$HOME/.local/state/server-shell/state" "$HOME/.zsh_plugins.zsh" \
    "$HOME/.zsh_plugins_post.zsh" "$HOME/.gitconfig"; do
    [ -e "$f" ] && echo "$f $(cksum < "$f")"
  done
  for f in "$HOME"/.zshrc-* "$HOME"/.config/starship.toml-* "$HOME"/.tmux.conf-*; do
    [ -e "$f" ] && echo "backup $f"
  done
  return 0
}

# Commands of the catalog tools in the "server" profile
server_cmds() { grep -v '^#' "$1/catalog.txt" | awk -F'|' '(" " $3 " ") ~ / server / { print $2 }'; }

# tree_release DIR VERSION: DIR/treetool-VERSION-any.tar.gz, a release as a tree
# (tt-VERSION/{bin,share}) whose bin/treebin only runs with the share/ next to it
tree_release() {
  mkdir -p "$1/tt-$2/bin" "$1/tt-$2/share"
  # shellcheck disable=SC2016 # the script expands these when it runs
  printf '#!/bin/sh\nd=$(dirname "$(readlink -f "$0")")\necho "treebin $(cat "$d/../share/ver")"\n' > "$1/tt-$2/bin/treebin"
  chmod 755 "$1/tt-$2/bin/treebin"
  echo "$2" > "$1/tt-$2/share/ver"
  : > "$1/tt-$2/share/only-$2"
  tar -czf "$1/treetool-$2-any.tar.gz" -C "$1" "tt-$2"
  chmod -R a+rX "$1"
}
# tree_line DIR VERSION [SHA]: the catalog line of treetool, pinned to VERSION
tree_line() {
  sha=${3:-$(sha256sum "$1/treetool-$2-any.tar.gz" | cut -d' ' -f1)}
  printf 'treetool|treebin||-||-|%s|file://%s/treetool-{version}-{arch}.tar.gz|any,any|tree:tt-{version}/bin/treebin|%s|%s|test tree tool\n' \
    "$2" "$1" "$sha" "$sha"
}
