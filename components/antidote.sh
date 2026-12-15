# shellcheck shell=sh
# shellcheck disable=SC2034 # ORIGIN is read by bin/server-shell
# antidote: plugin manager, pinned. The installer builds the static bundle so zsh
# never clones anything at startup.

ANTIDOTE_VERSION=v2.4.0

install_antidote() {
  dir="$HOME/.local/share/antidote"
  if [ ! -d "$dir" ]; then
    log "installing antidote $ANTIDOTE_VERSION"
    git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$ANTIDOTE_VERSION" https://github.com/mattmc3/antidote.git "$dir"
  fi
  ORIGIN=release
  state_add "$(printf 'file\t%s' "$dir")"

  antidote_bundle "$ROOT/profile/zsh_plugins.txt" "$HOME/.zsh_plugins.zsh"
  # where antidote cloned the plugins (~/.cache/antidote; ~/Library/Caches/antidote on
  # macOS), and the cache the .zshrc uses: both server-shell's, for uninstall
  ahome=$(zsh -c 'source "$1/antidote.zsh" && antidote home' _ "$dir")
  [ -z "$ahome" ] || state_add "$(printf 'file\t%s' "$ahome")"
  state_add "$(printf 'file\t%s' "${XDG_CACHE_HOME:-$HOME/.cache}/server-shell")"
}

# antidote_bundle LIST BUNDLE: builds the static BUNDLE from the plugin LIST
antidote_bundle() {
  # shallow: no background fetch left running after the install
  # its progress goes to stderr: kept quiet, shown only if the bundle fails
  err=$(mktemp)
  if ! zsh -c 'zstyle ":antidote:bundle:*" shallow yes
    source "$1/antidote.zsh" && antidote bundle <"$2" >"$3"' \
    _ "$HOME/.local/share/antidote" "$1" "$2.tmp" 2>"$err"; then
    cat "$err" >&2; rm -f "$err" "$2.tmp"
    die "could not build the plugin bundle $2 (see above)"
  fi
  rm -f "$err"
  mv "$2.tmp" "$2"
  state_add "$(printf 'file\t%s' "$2")"
}
