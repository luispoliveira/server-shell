#!/bin/sh
# shellcheck disable=SC2016 # zsh code goes to zsh -c in single quotes on purpose
# Behaviour of the installed shell (spec: shell-profile). Runs as root inside the
# test image, after the install of the "server" profile done by the image build:
#   docker run --rm --entrypoint sh <img> /src/tests/profile.sh
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"
# zi CMD: runs CMD in an interactive zsh, stdout only
zi() { zsh -i -c "$1" 2>/dev/null; }

# --- plugins and startup ----------------------------------------------------

check "git aliases from oh-my-zsh: gst is git status" [ "$(zi 'alias gst')" = "gst='git status'" ]
check "no oh-my-zsh framework: ZSH does not point to ~/.oh-my-zsh" [ "$(zi 'print -r -- ${ZSH:-}')" != "$HOME/.oh-my-zsh" ]
omz_not_sourced() { ! zsh -i -x -c exit 2>&1 | grep -q 'oh-my-zsh\.sh'; }
check "no oh-my-zsh framework: oh-my-zsh.sh not sourced" omz_not_sourced

err=$(zsh -i -c exit 2>&1 >/dev/null); rc=$?
check "clean startup: exit 0" [ "$rc" -eq 0 ]
check "clean startup: empty stderr" [ -z "$err" ]
[ -z "$err" ] || printf '%s\n' "$err"

check "history: HISTFILE set and SAVEHIST > 0" [ "$(zi '[[ -n $HISTFILE ]] && (( SAVEHIST > 0 )) && echo yes')" = yes ]
check "history: shared between sessions" [ "$(zi '[[ -o sharehistory && -o incappendhistory ]] && echo yes')" = yes ]

# --- plugins after compinit and tools (server profile) ------------------------

check "server: history-substring-search widget" [ "$(zi 'print ${+widgets[history-substring-search-up]}')" = 1 ]
check "server: fzf-tab on Tab" sh -c 'zsh -i -c "bindkey \"^I\"" 2>/dev/null | grep -q fzf-tab-complete'
# a function, or an alias in older zoxide (0.9.3 in Ubuntu 24.04)
check "server: z from zoxide" [ "$(zi 'whence -w z')" != "z: none" ]
check "server: ll uses eza" sh -c 'zsh -i -c "alias ll" 2>/dev/null | grep -q eza'
fzf_zsh_ok() { v=$(zi 'fzf --version' | grep -o '^[0-9.]*'); [ -n "$v" ] && dpkg --compare-versions "$v" ge 0.48; }
check "server: fzf in the interactive zsh is >= 0.48 (fzf --zsh)" fzf_zsh_ok
check "server: Ctrl-R is the fzf history widget" sh -c 'zsh -i -c "bindkey \"^R\"" 2>/dev/null | grep -q fzf-history-widget'
no_swap() { ! zi 'alias ls cat' | grep -q 'eza\|bat'; }
check "server: ls and cat not swapped for eza or bat" no_swap

# minimal profile in its own HOME, tools hidden from the PATH
h=$(seeded_home root)
HOME=$h sh "$SRC/bin/server-shell" install >/dev/null 2>&1
NOTOOLS=$(path_without fzf zoxide atuin eza mise)
zm() { HOME=$h PATH="$h/.local/bin:$NOTOOLS" zsh -i -c "$1" 2>/dev/null; }
check "minimal: no history-substring-search" [ "$(zm 'print ${+widgets[history-substring-search-up]}')" = 0 ]
check "minimal: no fzf-tab" sh -c '! HOME=$1 PATH=$2 zsh -i -c "bindkey \"^I\"" 2>/dev/null | grep -q fzf-tab' _ "$h" "$h/.local/bin:$NOTOOLS"
check "minimal: gst still git status" [ "$(zm 'alias gst')" = "gst='git status'" ]
check "tools absent: no z" [ "$(zm 'whence -w z')" = "z: none" ]
check "tools absent: no mise hook" [ "$(zm 'whence -w _mise_hook')" = "_mise_hook: none" ]
check "tools absent: ll does not use eza" sh -c '! HOME=$1 PATH=$2 zsh -i -c "alias ll" 2>/dev/null | grep -q eza' _ "$h" "$h/.local/bin:$NOTOOLS"
err=$(HOME=$h PATH="$h/.local/bin:$NOTOOLS" zsh -i -c exit 2>&1 >/dev/null)
check "minimal, tools absent: empty stderr" [ -z "$err" ]
[ -z "$err" ] || printf '%s\n' "$err"

# --- prompt (starship) -------------------------------------------------------

ESC=$(printf '\033')
# prompt [ARGS]: starship prompt as the shell would show it, colour codes kept
prompt() { PATH="$HOME/.local/bin:$PATH" starship prompt "$@" 2>/dev/null; }
strip() { sed "s/${ESC}\[[0-9;]*m//g"; }
only_ascii() { [ -z "$(printf '%s' "$1" | strip | LC_ALL=C tr -d ' -~')" ]; }
host=$(hostname)

p=$(cd /var/log && prompt)
check "prompt outside a repo: [root@host] log \$ " [ "$(printf '%s' "$p" | strip)" = "[root@$host] log \$ " ]
check "prompt: only ASCII (outside a repo)" only_ascii "$p"
check "prompt as root: user in bold red" sh -c 'printf "%s" "$1" | grep -qF "${2}[1;31mroot"' _ "$p" "$ESC"

repo=$(mktemp -d)/app
git init -q -b main "$repo"
git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
p=$(cd "$repo" && prompt)
check "prompt in a clean repo: (main) before \$" [ "$(printf '%s' "$p" | strip)" = "[root@$host] app (main) \$ " ]
check "prompt: only ASCII (clean repo)" only_ascii "$p"
touch "$repo/new-file"
p=$(cd "$repo" && prompt)
check "prompt in a repo with changes: (main *) before \$" [ "$(printf '%s' "$p" | strip)" = "[root@$host] app (main *) \$ " ]
check "prompt: only ASCII (repo with changes)" only_ascii "$p"

p=$(cd /var/log && prompt --status=1)
check "prompt after a failed command: \$ in red" sh -c 'printf "%s" "$1" | grep -qF "${2}[31m\$"' _ "$p" "$ESC"
check "prompt: only ASCII (failed command)" only_ascii "$p"

# --- PATH, overrides, personal functions -------------------------------------

path_first() { case "$(zi 'print -r -- $PATH')" in "$HOME/.local/bin:$HOME/bin:$HOME/.yarn/bin:"*) return 0 ;; esac; return 1; }
check "PATH: ~/.local/bin, ~/bin and ~/.yarn/bin first" path_first
check "PATH: zsh finds starship" [ -n "$(zi 'command -v starship')" ]

no_local_files_clean() { [ ! -e "$HOME/.env" ] && [ ! -e "$HOME/.zshrc.local" ] && [ -z "$(zsh -i -c exit 2>&1 >/dev/null)" ]; }
check "no ~/.env or ~/.zshrc.local: clean startup" no_local_files_clean
printf "alias gst='git status -sb'\n" > "$HOME/.zshrc.local"
check "local overrides: .zshrc.local loaded last, overrides gst" [ "$(zi 'alias gst')" = "gst='git status -sb'" ]
rm -f "$HOME/.zshrc.local"

check "personal aliases: us-main, us-master, us-develop" [ "$(zi 'alias us-main us-master us-develop' | wc -l)" -eq 3 ]
check "personal functions: instructor, rename-master" [ "$(zi 'print ${+functions[instructor]}${+functions[rename-master]}')" = 11 ]
instructor_on() {
  [ "$(INSTRUCTOR=1 zsh -i -c 'print -r -- "${(e)PS1}|${+_ZSH_AUTOSUGGEST_DISABLED}"' 2>/dev/null)" = '$ |1' ]
}
check "INSTRUCTOR=1: prompt is \$ and autosuggestions off" instructor_on

# --- Homebrew outside the PATH (a stub at the Apple Silicon path) ----------------

mkdir -p /opt/homebrew/bin
cat > /opt/homebrew/bin/brew <<'EOF'
#!/bin/sh
[ "$1" = shellenv ] && echo 'export SS_BREW_SHELLENV=1; export PATH="/opt/homebrew/bin:$PATH"'
EOF
chmod 755 /opt/homebrew/bin/brew
check "Homebrew outside the PATH: brew shellenv loaded" [ "$(zi 'print -r -- ${SS_BREW_SHELLENV:-}')" = 1 ]
local_before_brew() {
  zi 'print -r -- $PATH' | tr : '\n' | grep -nxE "$HOME/.local/bin|/opt/homebrew/bin" | head -1 | grep -q '\.local/bin'
}
check "Homebrew outside the PATH: ~/.local/bin before /opt/homebrew/bin" local_before_brew
brew_err=$(zsh -i -c exit 2>&1 >/dev/null)
check "Homebrew outside the PATH: empty stderr" [ -z "$brew_err" ]
rm -rf /opt/homebrew

# --- locale (last: installs the locales package) ------------------------------

check "locale: C.UTF-8 when en_US.UTF-8 is not generated" [ "$(zi 'print -r -- $LANG $LC_ALL')" = "C.UTF-8 C.UTF-8" ]
apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends locales >/dev/null 2>&1 &&
  localedef -i en_US -f UTF-8 en_US.UTF-8
check "locale: en_US.UTF-8 when generated" [ "$(zi 'print -r -- $LANG $LC_ALL')" = "en_US.UTF-8 en_US.UTF-8" ]

[ "$FAILS" -eq 0 ] || { echo "$FAILS scenario(s) failed" >&2; exit 1; }
echo "OK: all profile scenarios passed"
