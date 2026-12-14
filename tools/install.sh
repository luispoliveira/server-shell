#!/bin/sh
# server-shell bootstrap: clones the repo and runs its installer.
#   sh -c "$(curl -fsSL https://raw.githubusercontent.com/luispoliveira/server-shell/master/tools/install.sh)"
#   curl -fsSL …/tools/install.sh | sh -s -- --profile server --yes   (args go to "server-shell install")
# All work happens in main(), called on the last line, so a truncated download runs nothing.
set -eu

# Where the code comes from; override with a git URL or a local repo path to test a branch or a checkout
SERVER_SHELL_REPO="${SERVER_SHELL_REPO:-https://github.com/luispoliveira/server-shell.git}"

die() {
  printf 'server-shell: %s\n' "$*" >&2
  exit 1
}

main() {
  for cmd in git curl; do
    command -v "$cmd" >/dev/null 2>&1 || die "$cmd is required; install it and run again"
  done

  dir="$HOME/.local/share/server-shell"
  if [ -d "$dir/.git" ]; then
    git -C "$dir" pull --ff-only --quiet ||
      die "could not update $dir (local changes or diverged history); fix or remove it and run again"
  else
    mkdir -p "$(dirname "$dir")"
    git clone --quiet "$SERVER_SHELL_REPO" "$dir"
  fi

  exec sh "$dir/bin/server-shell" install "$@"
}

main "$@"
