# shellcheck shell=sh
# tmux: installed from the catalog (catalog.txt); this links its config.

configure_tmux() {
  link_file "$HOME/.tmux.conf" "$ROOT/profile/tmux.conf"
}

unconfigure_tmux() { restore "$HOME/.tmux.conf"; }
