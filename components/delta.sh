# shellcheck shell=sh
# delta: installed from the catalog (catalog.txt); this makes it git's pager by adding,
# once, an include.path to profile/delta.gitconfig in ~/.gitconfig. Nothing else there
# is touched; the state keeps the line so uninstall (phase 3) can take it out.

configure_delta() {
  inc="$ROOT/profile/delta.gitconfig"
  git config --global --get-all include.path 2>/dev/null | grep -qxF "$inc" ||
    git config --global --add include.path "$inc"
  state_add "$(printf 'gitconfig-include\t%s' "$inc")"
}
