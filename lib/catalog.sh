# shellcheck shell=sh
# Tool catalog (catalog.txt, one tool per line, fields split by "|"): reading an entry
# and unpacking its release. Sourced by bin/server-shell and tools/pin, never run.
# shellcheck disable=SC2034 # c_* fields are read by the sourcing scripts

CATALOG="$ROOT/catalog.txt"

# cat_load NAME: sets the c_* fields of NAME's entry; false when there is none
cat_load() {
  line=$(grep "^$1|" "$CATALOG" | head -n 1)
  [ -n "$line" ] || return 1
  IFS='|' read -r c_name c_cmd c_profiles c_apt c_min c_brew c_version c_url c_arches \
    c_bin c_sha_x86_64 c_sha_aarch64 c_desc <<EOT
$line
EOT
}

# Catalog tool names, in file order
cat_names() { grep -v '^#' "$CATALOG" | grep . | cut -d'|' -f1; }

# arch_name x86_64|aarch64: the project's own name for it (field 9: "x86_64-name,aarch64-name")
arch_name() { if [ "$1" = x86_64 ]; then echo "${c_arches%%,*}"; else echo "${c_arches#*,}"; fi; }

# subst TEMPLATE ARCH: {version} and {arch} filled in
subst() { printf '%s\n' "$1" | sed "s#{version}#$c_version#g; s#{arch}#$(arch_name "$2")#g"; }

# unpack FILE DIR: unpacks the downloaded release into DIR by the URL's suffix; a bare
# binary is copied to DIR/<cmd>. Returns 1 with SKIP_REASON when the unpacker is missing.
unpack() {
  case "$c_url" in
    *.tar.gz | *.tgz) tar -xzf "$1" -C "$2" ;;
    *.tbz | *.tar.bz2) need bzip2 && tar -xjf "$1" -C "$2" ;;
    *.tar.xz) need xz && tar -xJf "$1" -C "$2" ;;
    *.zip) need unzip && unzip -q "$1" -d "$2" ;;
    *) cp "$1" "$2/$c_cmd" ;;
  esac
}
need() { command -v "$1" >/dev/null 2>&1 || { SKIP_REASON="needs $1 to unpack the release"; return 1; }; }

# bin_name ARCH: the binary's path in the release (field 10 without a "tree:" mark, or <cmd>)
bin_name() { rn=${c_bin#tree:}; subst "${rn:-$c_cmd}" "$1"; }

# release_bin DIR ARCH: where unpack left the binary
release_bin() { echo "$1/$(bin_name "$2")"; }

# place_release DIR ARCH: the unpacked binary to ~/.local/bin. With the "tree:" mark the
# binary needs the files next to it: its release dir (two levels up) replaces
# ~/.local/lib/<name> and ~/.local/bin/<cmd> links to the binary in there.
place_release() {
  rb=$(release_bin "$1" "$2")
  [ -f "$rb" ] || return 1
  case "$c_bin" in
    tree:*) ;;
    *) install -m 0755 "$rb" "$HOME/.local/bin/$c_cmd"; return ;;
  esac
  td="$HOME/.local/lib/$c_name"
  mkdir -p "$HOME/.local/lib" && rm -rf "$td.new" && cp -R "$(dirname "$(dirname "$rb")")" "$td.new" &&
    rm -rf "$td" && mv "$td.new" "$td" && ln -sfn "$td/bin/$c_cmd" "$HOME/.local/bin/$c_cmd"
}

# version_ge A B: version A >= B, comparing dot-separated numbers
version_ge() {
  awk -v a="$1" -v b="$2" 'BEGIN { na = split(a, x, "."); nb = split(b, y, "."); n = na > nb ? na : nb
    for (i = 1; i <= n; i++) { if (x[i] + 0 > y[i] + 0) exit 0; if (x[i] + 0 < y[i] + 0) exit 1 }
    exit 0 }'
}

# cmd_version PATH: the first dotted number its --version prints
cmd_version() { "$1" --version 2>/dev/null | grep -o '[0-9][0-9]*\(\.[0-9][0-9]*\)\{1,\}' | head -n 1; }

# The command is there (~/.local/bin first, then the PATH) at a version >= the minimum
tool_present() {
  for p in "$HOME/.local/bin/$c_cmd" "$(command -v "$c_cmd" 2>/dev/null || true)"; do
    if [ -z "$p" ] || [ ! -x "$p" ]; then continue; fi
    [ -z "$c_min" ] && return 0
    v=$(cmd_version "$p")
    [ -n "$v" ] && version_ge "$v" "$c_min" && return 0
  done
  return 1
}

# Installed from the release, at a version other than the pinned one; the version comes
# from the state, since some releases report another one (sd 1.1.0 says 1.0.0)
release_outdated() {
  installed "$1" && [ "$(component_origin "$1")" = release ] && [ "$(component_version "$1")" != "$c_version" ]
}

# apt can install it, at a version >= the minimum
apt_ok() {
  [ "$c_apt" != - ] && pkg_available "$c_apt" || return 1
  [ -z "$c_min" ] && return 0
  dpkg --compare-versions "$(apt-cache policy "$c_apt" | sed -n 's/^ *Candidate: //p')" ge "$c_min"
}

# Debian ships fd and bat as fdfind and batcat: link the usual names in ~/.local/bin
debian_name() {
  case "$c_cmd" in fd) alt=fdfind ;; bat) alt=batcat ;; *) return 0 ;; esac
  if ! command -v "$c_cmd" >/dev/null 2>&1 && command -v "$alt" >/dev/null 2>&1; then
    mkdir -p "$HOME/.local/bin" && ln -sf "$(command -v "$alt")" "$HOME/.local/bin/$c_cmd"
    state_add "$(printf 'file\t%s' "$HOME/.local/bin/$c_cmd")"
  fi
}

# install_tool NAME: Homebrew on macOS; apt with privileges at a version >= the minimum;
# otherwise the pinned release, checked against its sha256, in ~/.local/bin. Sets ORIGIN
# (present|brew|apt|release) and VERSION (the pinned one, for a release); returns 1 with SKIP_REASON when it cannot. Runs inside
# "if" (no set -e): every step is checked.
install_tool() {
  SKIP_REASON=
  cat_load "$1" || die "unknown tool: $1"
  ORIGIN=present VERSION=
  # a pinned version that moved goes straight to the release
  if release_outdated "$1"; then
    :
  elif tool_present; then
    return 0
  elif [ "$OS_ID" = macos ]; then
    if [ "$c_brew" = - ]; then
      # ponytail: the one tool whose macOS source is an app, not a formula
      if [ "$1" = docker ]; then SKIP_REASON="not found; install Docker Desktop"; else SKIP_REASON="not in Homebrew"; fi
      return 1
    fi
    log "installing $1 (brew)"
    brew_install "$c_brew" || { SKIP_REASON="brew install $c_brew failed"; return 1; }
    ORIGIN=brew
    return 0
  elif apt_ok; then
    log "installing $1 (apt)"
    pkg_install "$c_apt" || { SKIP_REASON="apt-get install $c_apt failed"; return 1; }
    debian_name
    ORIGIN=apt
    return 0
  fi
  [ -n "$c_url" ] || { SKIP_REASON="no package without root or sudo, and no release"; return 1; }
  case "$(uname -m)" in
    x86_64 | amd64) a=x86_64 ;;
    aarch64 | arm64) a=aarch64 ;;
    *) SKIP_REASON="no release for $(uname -m)"; return 1 ;;
  esac
  url=$(subst "$c_url" "$a")
  if [ "$a" = x86_64 ]; then sha=$c_sha_x86_64; else sha=$c_sha_aarch64; fi
  log "installing $1 $c_version in ~/.local/bin"
  tmp=$(mktemp -d)
  if ! curl -fsSL -o "$tmp/dl" "$url"; then
    SKIP_REASON="download failed: $url"
  elif [ "$(sha256_of "$tmp/dl")" != "$sha" ]; then
    SKIP_REASON="download does not match the pinned sha256"
  elif ! mkdir "$tmp/x" || ! unpack "$tmp/dl" "$tmp/x"; then
    SKIP_REASON=${SKIP_REASON:-"could not unpack $url"}
  elif ! mkdir -p "$HOME/.local/bin" || ! place_release "$tmp/x" "$a"; then
    SKIP_REASON="$(bin_name "$a") is not in the release"
  fi
  rm -rf "$tmp"
  ORIGIN=release VERSION=$c_version
  [ -z "$SKIP_REASON" ]
}
