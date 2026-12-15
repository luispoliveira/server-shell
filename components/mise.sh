# shellcheck shell=sh
# mise: installed from the catalog (catalog.txt); this links profile/mise.toml as its
# global config and installs those runtimes. A runtimes failure only warns: mise stays
# installed and the next install or update tries again.

# The mise install_tool left: the release in ~/.local/bin first, then the PATH (brew, present)
mise_cmd() { if [ -x "$HOME/.local/bin/mise" ]; then echo "$HOME/.local/bin/mise"; else command -v mise; fi; }

configure_mise() {
  link_file "$HOME/.config/mise/config.toml" "$ROOT/profile/mise.toml"
  # Node 26's prebuilt binary needs libatomic1, missing on slim images
  if [ "$OS_ID" != macos ] && ! dpkg -s libatomic1 >/dev/null 2>&1; then
    if pkg_available libatomic1; then
      log "installing libatomic1 (apt)"
      if pkg_install libatomic1; then
        state_add "$(printf 'package\tmise\tlibatomic1')"
      else
        log "warning: apt-get install libatomic1 failed"
      fi
    else
      log "warning: Node needs libatomic1 and it cannot be installed here; ask an administrator to run: sudo apt-get install libatomic1"
    fi
  fi
  # from /, so no project config of the current directory joins in; never asks
  if ! (cd / && MISE_YES=1 "$(mise_cmd)" install </dev/null); then
    log "warning: the mise runtimes (profile/mise.toml) did not install; server-shell update tries again"
  fi
}

# The runtimes stay (they can hold the user's global npm/pip packages): only named
unconfigure_mise() {
  restore "$HOME/.config/mise/config.toml"
  # libatomic1, when this installed it, joins the apt remove line (only printed)
  pkgs_apt="$pkgs_apt$(awk -F'\t' '$1 == "package" && $2 == "mise" { printf " %s", $3 }' "$STATE_FILE")"
  state_drop package mise
  log "mise runtimes left in ~/.local/share/mise; remove that directory to free the space"
}
