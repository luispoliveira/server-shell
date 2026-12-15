# shellcheck shell=sh
# starship: installed from the catalog (catalog.txt); this links its config.

configure_starship() {
  link_file "$HOME/.config/starship.toml" "$ROOT/profile/starship.toml"
}

unconfigure_starship() { restore "$HOME/.config/starship.toml"; }
