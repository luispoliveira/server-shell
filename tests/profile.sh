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
check "prompt outside a repo: [root@host] /v/log \$ " [ "$(printf '%s' "$p" | strip)" = "[root@$host] /v/log \$ " ]
check "prompt: only ASCII (outside a repo)" only_ascii "$p"
check "prompt as root: user in bold red" sh -c 'printf "%s" "$1" | grep -qF "${2}[1;31mroot"' _ "$p" "$ESC"
check "prompt at /: dir is /" [ "$(cd / && prompt | strip)" = "[root@$host] / \$ " ]
check "prompt at home: dir is ~" [ "$(cd && prompt | strip)" = "[root@$host] ~ \$ " ]
mkdir -p "$HOME/workspace/app"
check "prompt under home: ~/w/app" [ "$(cd "$HOME/workspace/app" && prompt | strip)" = "[root@$host] ~/w/app \$ " ]
rm -rf "$HOME/workspace"

# fixed path, so the fish-style dir in the expected text does not depend on mktemp
repo=/srv/app
rm -rf "$repo"
git init -q -b main "$repo"
git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
p=$(cd "$repo" && prompt)
check "prompt in a clean repo: /s/app (main) before \$" [ "$(printf '%s' "$p" | strip)" = "[root@$host] /s/app (main) \$ " ]
check "prompt: only ASCII (clean repo)" only_ascii "$p"
touch "$repo/new-file"
p=$(cd "$repo" && prompt)
check "prompt in a repo with changes: (main *) before \$" [ "$(printf '%s' "$p" | strip)" = "[root@$host] /s/app (main *) \$ " ]
check "prompt: only ASCII (repo with changes)" only_ascii "$p"

# git inside the parentheses: ahead/behind the upstream, an operation in progress
gc() { d=$1; shift; git -C "$d" -c user.name=t -c user.email=t@t "$@"; }
prompt_has() { (cd "$1" && prompt) | strip | grep -qF -- "$2"; }
rm -rf /srv/up /srv/clone /srv/merge
git init -q -b main /srv/up
gc /srv/up commit -q --allow-empty -m init
git clone -q /srv/up /srv/clone
check "git up to date: only the branch" prompt_has /srv/clone "/s/clone (main) \$ "
gc /srv/clone commit -q --allow-empty -m a
gc /srv/clone commit -q --allow-empty -m b
check "git 2 to push: (main +2)" prompt_has /srv/clone "(main +2)"
gc /srv/up commit -q --allow-empty -m c
git -C /srv/clone fetch -q
check "git diverged: (main +2 -1)" prompt_has /srv/clone "(main +2 -1)"
check "prompt: only ASCII (diverged)" only_ascii "$(cd /srv/clone && prompt)"
gc /srv/clone reset -q --hard origin/main~1
check "git 1 to pull: (main -1)" prompt_has /srv/clone "(main -1)"
git init -q -b main /srv/merge
echo a > /srv/merge/f; gc /srv/merge add f; gc /srv/merge commit -q -m a
gc /srv/merge checkout -q -b feature
echo b > /srv/merge/f; gc /srv/merge commit -q -am b
gc /srv/merge checkout -q main
echo c > /srv/merge/f; gc /srv/merge commit -q -am c
gc /srv/merge checkout -q feature
gc /srv/merge merge -q main >/dev/null 2>&1
check "git merge with conflicts: (feature * MERGING)" prompt_has /srv/merge "(feature * MERGING)"
check "prompt: only ASCII (merging)" only_ascii "$(cd /srv/merge && prompt)"
gc /srv/merge merge --abort
gc /srv/merge rebase -q main >/dev/null 2>&1
check "git rebase with conflicts: (HEAD * REBASING 1/1)" prompt_has /srv/merge "(HEAD * REBASING 1/1)"
check "prompt: only ASCII (rebasing)" only_ascii "$(cd /srv/merge && prompt)"

# environment label: SERVER_SHELL_ENV in ~/.env, through the .zshrc (zsh -i)
# env_prompt VALUE: prompt in /var/log with SERVER_SHELL_ENV=VALUE in ~/.env (none: no line)
env_prompt() {
  [ "$1" = none ] || printf 'SERVER_SHELL_ENV=%s\n' "$1" > "$HOME/.env"
  # STARSHIP_SHELL empty: plain colour codes, without zsh's %{ %} wrapping
  (cd /var/log && zsh -i -c 'STARSHIP_SHELL= starship prompt' 2>/dev/null)
  rm -f "$HOME/.env"
}
p=$(env_prompt prod)
check "env prod: [root@host PROD] /v/log \$ " [ "$(printf '%s' "$p" | strip)" = "[root@$host PROD] /v/log \$ " ]
check "env prod: PROD in bold red" sh -c 'printf "%s" "$1" | grep -qF "${2}[1;31mPROD"' _ "$p" "$ESC"
check "env prod: only ASCII" only_ascii "$p"
p=$(env_prompt Production)
check "env Production: PRODUCTION in bold red" sh -c 'printf "%s" "$1" | grep -qF "${2}[1;31mPRODUCTION"' _ "$p" "$ESC"
p=$(env_prompt staging)
check "env staging: STAGING] in the prompt" sh -c 'printf "%s" "$1" | grep -qF "STAGING]"' _ "$(printf '%s' "$p" | strip)"
check "env staging: STAGING in yellow" sh -c 'printf "%s" "$1" | grep -qF "${2}[33mSTAGING"' _ "$p" "$ESC"
check "env staging: only ASCII" only_ascii "$p"
check "env empty: no label" [ "$(env_prompt '' | strip)" = "[root@$host] /v/log \$ " ]
check "env unset: no label" [ "$(env_prompt none | strip)" = "[root@$host] /v/log \$ " ]

p=$(cd /var/log && prompt --status=1)
check "prompt after a failed command: \$ in red" sh -c 'printf "%s" "$1" | grep -qF "${2}[31m\$"' _ "$p" "$ESC"
check "prompt: only ASCII (failed command)" only_ascii "$p"

# feedback of the last command, before the $: exit code, duration >= 5s, jobs
p=$(cd /var/log && prompt --status=130)
check "exit 130: prompt ends in /v/log [130] \$ " [ "$(printf '%s' "$p" | strip)" = "[root@$host] /v/log [130] \$ " ]
check "exit 130: [130] in red" sh -c 'printf "%s" "$1" | grep -qF "${2}[31m[130]"' _ "$p" "$ESC"
p=$(cd /var/log && prompt --cmd-duration=6000)
check "6s command: took 6s before \$" [ "$(printf '%s' "$p" | strip)" = "[root@$host] /v/log took 6s \$ " ]
check "3s command, exit 0, no jobs: no feedback" [ "$(cd /var/log && prompt --status=0 --cmd-duration=3000 --jobs=0 | strip)" = "[root@$host] /v/log \$ " ]
check "1 job: %1 before \$" [ "$(cd /var/log && prompt --jobs=1 | strip)" = "[root@$host] /v/log %1 \$ " ]
p=$(cd /var/log && prompt --status=130 --cmd-duration=65000 --jobs=2)
check "all feedback: [130] took 1m5s %2, in that order" [ "$(printf '%s' "$p" | strip)" = "[root@$host] /v/log [130] took 1m5s %2 \$ " ]
check "prompt: only ASCII (feedback)" only_ascii "$p"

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
