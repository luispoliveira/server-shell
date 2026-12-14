# shellcheck shell=sh
# starship: Homebrew on macOS; apt when the package exists and we have privileges,
# otherwise the pinned GitHub release, checked against its sha256, in ~/.local/bin.
# Never a remote script.

# Read by bin/server-shell without sourcing (one per line, this exact form)
# shellcheck disable=SC2034
PROFILES="minimal server dev"
# shellcheck disable=SC2034
DESCRIPTION="prompt [user@host] dir (branch *)"

STARSHIP_VERSION=1.28.0
STARSHIP_SHA256_x86_64=fbb1a6b10f148b0cc7a174601430d0f29b80df2a115f2ab2cfc3b1c744df0e04
STARSHIP_SHA256_aarch64=d29296faadd11db877086492dca0a3e8bb042ddaf9c3501323102a35ea20a499

install_starship() {
  if command -v starship >/dev/null 2>&1 || [ -x "$HOME/.local/bin/starship" ]; then
    return 0
  fi
  if [ "$OS_ID" = macos ]; then
    log "installing starship (brew)"
    brew_install starship
    return 0
  fi
  if pkg_available starship; then
    log "installing starship (apt)"
    pkg_install starship
    return 0
  fi

  case "$(uname -m)" in
    x86_64 | amd64) arch=x86_64 sha=$STARSHIP_SHA256_x86_64 ;;
    aarch64 | arm64) arch=aarch64 sha=$STARSHIP_SHA256_aarch64 ;;
    *) die "no starship release for $(uname -m)" ;;
  esac
  log "installing starship $STARSHIP_VERSION in ~/.local/bin"
  tmp=$(mktemp -d)
  tarball="$tmp/starship.tar.gz"
  curl -fsSL -o "$tarball" \
    "https://github.com/starship/starship/releases/download/v$STARSHIP_VERSION/starship-$arch-unknown-linux-musl.tar.gz"
  if ! printf '%s  %s\n' "$sha" "$tarball" | sha256sum -c --status -; then
    rm -rf "$tmp"
    die "starship download does not match the pinned sha256; nothing installed"
  fi
  tar -xzf "$tarball" -C "$tmp" starship
  mkdir -p "$HOME/.local/bin"
  install -m 0755 "$tmp/starship" "$HOME/.local/bin/starship"
  rm -rf "$tmp"
}
