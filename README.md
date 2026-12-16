# server-shell

One command to set up a nice zsh on servers, containers and your Mac: zsh, [antidote](https://github.com/mattmc3/antidote) plugins (oh-my-zsh `git`/`docker` aliases, autosuggestions, syntax highlighting, completions), a plain-ASCII [starship](https://starship.rs) prompt and, if you want them, modern CLI tools (fzf, ripgrep, fd, bat, eza, zoxide, tmux, delta, …):

```
[user@host] dir (branch *) $
```

## Supported systems

- Debian 13 and Ubuntu 24.04 / 26.04 (minimal `-slim` images included), tested in CI.
- macOS with [Homebrew](https://brew.sh) (Apple Silicon and Intel), tested in CI on the latest macOS.
- Not supported: Alpine and other distros.

The installer needs `git` and `curl`. It works as root, with `sudo`, or without either (see below).

## Install

```sh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/luispoliveira/server-shell/master/tools/install.sh)"
```

Then open a new shell (or run `zsh`).

What it does:

1. Clones this repo into `~/.local/share/server-shell` (or updates it with `git pull --ff-only`).
2. Installs `zsh` with apt if it is missing (on macOS it uses the system `/bin/zsh`).
3. Installs antidote (pinned version) and builds the plugin bundle `~/.zsh_plugins.zsh`, so zsh never downloads anything at startup.
4. Installs the components you chose (see [Choose what to install](#choose-what-to-install)). Each tool comes from:
   - Homebrew on macOS;
   - apt on Debian/Ubuntu, with root or `sudo`, when the package exists and is new enough;
   - otherwise the GitHub release, at a pinned version and checked against a sha256 kept in this repo (`catalog.txt`), in `~/.local/bin`. A release that needs the files next to its binary (Neovim) is kept whole in `~/.local/lib/<name>`, with the command in `~/.local/bin` linked to it.

   A tool already on your `PATH` at a good enough version is left alone. A tool that cannot be installed (no root and no release, download failed) is skipped and listed at the end; the rest still installs.
5. Links `~/.zshrc` to the file in the clone, `~/.local/bin/server-shell` to the CLI in the clone (for `update`, `uninstall`, `list` and `doctor`), and `~/.config/starship.toml`, `~/.tmux.conf`, `~/.config/mise/config.toml` and the `~/.config/nvim` directory when starship, tmux, mise and neovim are installed. An existing file is moved to a backup first (`~/.zshrc-<timestamp>`). Every backup, link, generated file and installed component (with where it came from: already there, apt, Homebrew or a release) is recorded in `~/.local/state/server-shell/state`, which is what `uninstall` undoes.
6. With delta, adds one line to `~/.gitconfig`: an `include.path` to `profile/delta.gitconfig` in the clone, which makes delta git's pager. Nothing else in `~/.gitconfig` is touched, and a second run adds nothing.
7. If your login shell is not zsh and you are at a terminal, asks whether to run `chsh`. Without a terminal (CI, `docker build`, cloud-init) or with `--yes`, it only prints the `chsh -s …` command.
8. If `~/.oh-my-zsh` is there (from an old version of this installer), it is no longer used: at a terminal it asks whether to move it to `~/.oh-my-zsh-<timestamp>`, and with `--yes` it moves it without asking. Without a terminal and without `--yes` it is left as is, with a warning. `uninstall` puts it back.

### Choose what to install

zsh, antidote and the `.zshrc` are always installed. On top of that you pick a profile and add or remove components:

| Profile | Components |
|---------|------------|
| `minimal` (default) | starship |
| `server` | minimal + fzf, ripgrep (`rg`), fd, bat, eza, zoxide (`z`), btop, jq, delta, ncdu, lnav, lazydocker, tmux, and the zsh plugins fzf-tab and zsh-history-substring-search |
| `dev` | server + lazygit, mise (with Node 26 and Python 3.15), neovim, docker |

Optional, in no profile (tick them in the menu or use `--with`): atuin, gh, mosh, dust, duf, yazi, yq, sd, tealdeer (`tldr`), xh, doggo, mtr, hyperfine, dive, trash-cli, and lazygit outside `dev`. A component that needs another one brings it along (fzf-tab needs fzf).

In the shell, each tool is wired only when it is installed: Ctrl-R and Ctrl-T with fzf, `z` with zoxide, `ll`, `la` and `lt` with eza, Ctrl-R with atuin, the mise runtimes on the `PATH` with mise, Up/Down search the history for what you typed. `ls`, `cat`, `find`, `grep` and `cd` are never replaced.

- **At a terminal, with no options:** a menu asks for the profile, then shows the components as a numbered list. Type numbers to tick or untick them, and press Enter to install.
- **With options** (Dockerfile, cloud-init, scripts): no menu. Pass them after `sh -s --`:

```sh
curl -fsSL https://raw.githubusercontent.com/luispoliveira/server-shell/master/tools/install.sh | sh -s -- --profile server --yes
curl -fsSL …/tools/install.sh | sh -s -- --without starship
```

| Option | Env var | Meaning |
|--------|---------|---------|
| `--profile minimal\|server\|dev` | `SERVER_SHELL_PROFILE` | Start from this profile (default: `minimal` on the first install, none after). |
| `--with a,b` | `SERVER_SHELL_WITH` | Add these components. |
| `--without a,b` | `SERVER_SHELL_WITHOUT` | Leave these components out. |
| `--env name` | `SERVER_SHELL_ENV` | Write `SERVER_SHELL_ENV=name` to `~/.env` (the line is replaced or added): the environment shown in the prompt. Letters, digits, `.`, `_` and `-`. |
| `--yes` | `SERVER_SHELL_YES=1` | Ask nothing; `chsh` is skipped and its command printed, and the environment question is not asked. |

At a terminal, when `~/.env` has no `SERVER_SHELL_ENV` and neither `--env` nor the env var is given, the install ends by asking the server's environment: none (Enter), `prod`, `staging`, `dev` or another name. `update` never asks, and `uninstall` never touches `~/.env`.

A flag wins over its env var. With no terminal and no options, the first install applies the `minimal` profile; on a machine already installed, a run without `--profile` adds nothing from a profile (only what `--with` names), so running the install command again never brings back a component you left out.

A run only adds: a component that is already installed stays installed even if you leave it out. Remove it with `server-shell uninstall <name>`.

### On a server

- **As root, or as a user with `sudo`:** run the command above. zsh comes from apt (sudo may ask for your password).
- **As a user without `sudo`:** an administrator has to install zsh first (`apt-get install zsh`). Then run the command above: everything else goes into your home directory. Tools with no static release (tmux, mosh, mtr, trash-cli) are skipped, and so are releases packed as `.zip` or `.tbz` when `unzip` or `bzip2` is missing.
- **In a Dockerfile:** `RUN SERVER_SHELL_PROFILE=server sh -c "$(curl -fsSL …/tools/install.sh)"`, then `ENTRYPOINT ["/bin/zsh"]` or `SHELL`. No questions are asked when there is no terminal.

### On your Mac

You need [Homebrew](https://brew.sh); the installer stops and points you there if it is missing (it never installs Homebrew itself). Run the install command above as your own user, not with `sudo`: Homebrew refuses root, and so does the installer. zsh is the system one (`/bin/zsh`, already the default login shell), and every tool comes from `brew install` (starship, fzf, …). If Homebrew is not on your `PATH` in new shells, the `.zshrc` loads `brew shellenv` from `/opt/homebrew` or `/usr/local` for you.

To try it without touching your own shell, use Docker:

```sh
git clone https://github.com/luispoliveira/server-shell.git && cd server-shell
docker build -t server-shell .
docker run --rm -it server-shell
```

## Update

```sh
server-shell update
```

It pulls the latest `master` into the clone and reapplies what is installed, asking nothing: it rebuilds the plugin bundles, and reinstalls a tool that came from a release when its pinned version changed. It never adds tools (a tool a profile gained is installed with `server-shell install --with <name>`), never upgrades apt or Homebrew packages (that is `apt upgrade`/`brew upgrade`), never runs `chsh` and never moves `~/.oh-my-zsh`. If the clone has local changes, it stops and changes nothing.

Running the install command again also works: it pulls and adds what you name, and creates no backups.

## Check an install

```sh
server-shell list     # every component: installed or -, where it came from, version
server-shell doctor   # broken links, missing tools, locale; exits 1 on a problem; warns about local changes in the clone
```

## Customize

Never edit `~/.zshrc`: it is a link into the clone and is replaced on update.

- `~/.zshrc.local`: your own aliases and settings, loaded last, so it can override anything.
- `~/.env`: per-server values and secrets, loaded at startup. Never commit it.
- The prompt is `[user@host] /v/log (branch *) $`, plain ASCII: the directory fish-style (parent directories cut to one letter), the git branch with ` *` for uncommitted changes. Only when they apply: `+2 -1` commits ahead/behind the upstream and `MERGING` or `REBASING 2/5` inside the parentheses, then `[130]` after a failed command, `took 12s` after one that ran 5 seconds or more and `%1` with background jobs.
- `SERVER_SHELL_ENV=prod` in `~/.env`: the server's environment, shown upper-case after the host (`[deploy@web01 PROD] /v/log $`). `prod` or `production` in bold red, any other name (`staging`, `dev`, `client-x`) in yellow. The installer can write it for you (see `--env`); a change shows in a new shell (`exec zsh`).
- `INSTRUCTOR=1`: start with a bare `$ ` prompt and no autosuggestions (or run `instructor`).
- `~/.tmux.conf.local`: your own tmux settings, loaded after `profile/tmux.conf`.
- `~/.gitconfig`: settings written after the delta `include.path` win over `profile/delta.gitconfig`.

### Runtimes (mise)

With mise (`dev` profile, or `--with mise`), the runtime versions come from `profile/mise.toml` in the clone, linked as `~/.config/mise/config.toml`: Node 26 and Python 3.15, each at its latest patch. mise itself comes from Homebrew on macOS and from its pinned GitHub release in `~/.local/bin` on Debian/Ubuntu (never apt). The install runs `mise install`; if that fails (no network, for example) it only warns, and `server-shell update` tries again. On Debian/Ubuntu, Node 26 needs the `libatomic1` package, which minimal `-slim` images lack: with root or `sudo` the installer installs it (and `uninstall mise` prints the `apt-get remove` line for it, without removing it); without them it warns and an administrator has to run `sudo apt-get install libatomic1`.

When `profile/mise.toml` moves to a new version, the next `server-shell update` installs it and makes it the active one. The previous versions stay in `~/.local/share/mise` but are no longer active, and global npm/pip packages installed with them do not carry over: install them again.

A project pins its own versions with `mise use node@22` in its directory. Do not run `mise use -g`: it writes into the clone through the link, and `update` then stops (`server-shell doctor` warns about it; `git -C ~/.local/share/server-shell checkout -- profile/mise.toml` undoes it).

### Editor (Neovim)

With neovim (`dev` profile, or `--with neovim`), you get Neovim 0.11 or newer: from Homebrew on macOS, from apt where it is new enough and you have root or `sudo` (Ubuntu 26.04), otherwise from its pinned GitHub release in `~/.local/lib/neovim` (Debian 13, Ubuntu 24.04, no `sudo`), with `~/.local/bin/nvim` linked to it.

`~/.config/nvim` becomes a link to `profile/nvim` in the clone: an `init.lua` with options only, no plugins and nothing downloaded. It turns on line numbers, indenting with 4 spaces, case-insensitive search unless the pattern has a capital, persistent undo and the mouse, and over SSH it copies through the terminal (OSC52). An existing `~/.config/nvim` (with an `init.vim` too) is moved to a backup (`~/.config/nvim-<timestamp>`); `server-shell uninstall neovim` puts it back. To keep your own config, install with `--without neovim`. `EDITOR`, `VISUAL` and `vi`/`vim` aliases are not set: add them to `~/.zshrc.local`.

### Docker

With docker (`dev` profile, or `--with docker`) on Debian/Ubuntu you get the distro's own packages, never Docker's apt repository or keys: `docker.io` (Docker 26.1 on Debian 13, 29.1 on Ubuntu 24.04/26.04; on Debian 13 also `docker-cli`, since its `docker.io` is the daemon only) and, when `docker compose version` does not work yet, the compose v2 plugin (`docker-compose-v2` on Ubuntu, `docker-compose` on Debian 13; never the old python `docker-compose` v1 of Ubuntu 24.04). It needs root or `sudo`; without them, and with no `docker` already there, it is skipped. A `docker` an administrator installed is used as is. The installer never starts, stops or configures `dockerd`: the package does that.

Running `docker` without `sudo` needs the `docker` group, and its members can get root on the machine without a password. So, for a user who is not root and not in the group, the installer asks at a terminal (`[y/N]`); after `y`, log out and back in for it to take effect. Without a terminal, or with `--yes`, it never adds you: it prints the warning and `sudo usermod -aG docker <user>`.

On macOS the installer installs nothing: use [Docker Desktop](https://docs.docker.com/desktop/), which brings the CLI and compose. With its `docker` on the PATH, docker counts as already there; without it, docker is skipped with "install Docker Desktop".

## Pin a new tool version

For maintainers: `tools/pin <tool> <version>` downloads the release for x86_64 and aarch64, checks the binary is in both, and prints the `catalog.txt` line with the new sha256 (keeping the `tree:` mark of a release kept whole, like Neovim). Paste it over the old line; the script never edits the catalog.

```sh
tools/pin fzf 0.77.0
```

## Check what apt offers

For maintainers: `tools/apt-report` prints, for the Debian/Ubuntu it runs on, a markdown table of every catalog tool: its apt package, the apt candidate, the minimum and pinned versions, and the source the installer would pick there with root or `sudo` (apt or the release). It also flags a tool the catalog never takes from apt (`-`) when apt now has a package with that name, to review by hand. It only refreshes the apt lists: it never edits the catalog or installs anything. Run it in a test image:

```sh
docker build --target nosudo . -t server-shell:nosudo
docker run --rm --entrypoint sh server-shell:nosudo /src/tools/apt-report
```

CI runs it once a month (and on a manual run) against the latest images, including `debian:testing`, and puts each table in the job summary. GitHub turns off scheduled workflows after 60 days without activity in the repository and emails about it: turn the workflow back on in the Actions tab.

## Install from a fork, branch or checkout

`SERVER_SHELL_REPO` sets where the code is cloned from (a git URL or a local repo path):

```sh
SERVER_SHELL_REPO=https://github.com/you/server-shell.git sh -c "$(curl -fsSL …/tools/install.sh)"
SERVER_SHELL_REPO=$HOME/src/server-shell sh ~/src/server-shell/tools/install.sh
```

## Uninstall

```sh
server-shell uninstall fzf   # one component
server-shell uninstall       # everything
```

It removes only what the installer made: binaries it put in `~/.local/bin` (and a release kept whole in `~/.local/lib/<name>`), its links, the plugin bundles and caches, the antidote clone, and the delta `include.path` in `~/.gitconfig`. apt and Homebrew packages stay installed (you may use them elsewhere); the command that removes them is printed. A tool that was already there before is left alone.

- **neovim:** your own `~/.config/nvim` comes back from its backup; `~/.local/share/nvim` and `~/.local/state/nvim` (undo history, shada) are kept.
- **docker:** `docker.io`, `docker-cli` and the compose package stay installed, with their `apt-get remove` command printed; if the installer added you to the `docker` group, it prints `sudo gpasswd -d <user> docker` instead of running it. Docker Desktop is never touched.
- **mise:** the runtimes in `~/.local/share/mise` (with any global npm or pip packages) are kept; the path is printed so you can delete it.
- **One component:** refused while another installed component needs it (uninstall fzf-tab before fzf). zsh and antidote are not removable on their own.
- **Everything:** each file the installer replaced gets its oldest backup back (your original `~/.zshrc`, `~/.config/starship.toml`, `~/.tmux.conf`, `~/.config/nvim`, `~/.oh-my-zsh`); newer backups stay where they are and are listed. A link you replaced with your own file is left as is. If the installer changed your login shell, it asks at a terminal whether to change it back (otherwise it prints the `chsh -s …` command). Last, it deletes the clone and `~/.local/state/server-shell`. `~/.env` and `~/.zshrc.local` are never touched.

## MIT License
