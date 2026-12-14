# shellcheck shell=sh
# antidote: plugin manager, pinned. The installer builds the static bundle so zsh
# never clones anything at startup.

ANTIDOTE_VERSION=v2.4.0

install_antidote() {
  dir="$HOME/.local/share/antidote"
  if [ ! -d "$dir" ]; then
    log "installing antidote $ANTIDOTE_VERSION"
    git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$ANTIDOTE_VERSION" https://github.com/mattmc3/antidote.git "$dir"
  fi

  # shallow: no background fetch left running after the install
  # its progress goes to stderr: kept quiet, shown only if the bundle fails
  err=$(mktemp)
  if ! zsh -c 'zstyle ":antidote:bundle:*" shallow yes
    source "$1/antidote.zsh" && antidote bundle <"$2" >"$3"' \
    _ "$dir" "$ROOT/profile/zsh_plugins.txt" "$HOME/.zsh_plugins.zsh.tmp" 2>"$err"; then
    cat "$err" >&2; rm -f "$err" "$HOME/.zsh_plugins.zsh.tmp"
    die "could not build the plugin bundle (see above)"
  fi
  rm -f "$err"
  mv "$HOME/.zsh_plugins.zsh.tmp" "$HOME/.zsh_plugins.zsh"
}
