# shellcheck shell=sh
# mise: installed from the catalog (catalog.txt); this links profile/mise.toml as its
# global config and installs those runtimes. A runtimes failure only warns: mise stays
# installed and the next install or update tries again.

# The mise install_tool left: the release in ~/.local/bin first, then the PATH (brew, present)
mise_cmd() { if [ -x "$HOME/.local/bin/mise" ]; then echo "$HOME/.local/bin/mise"; else command -v mise; fi; }

configure_mise() {
  link_file "$HOME/.config/mise/config.toml" "$ROOT/profile/mise.toml"
  # from /, so no project config of the current directory joins in; never asks
  if ! (cd / && MISE_YES=1 "$(mise_cmd)" install </dev/null); then
    log "warning: the mise runtimes (profile/mise.toml) did not install; server-shell update tries again"
  fi
}

# The runtimes stay (they can hold the user's global npm/pip packages): only named
unconfigure_mise() {
  restore "$HOME/.config/mise/config.toml"
  log "mise runtimes left in ~/.local/share/mise; remove that directory to free the space"
}
