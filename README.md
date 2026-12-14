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
   - otherwise the GitHub release, at a pinned version and checked against a sha256 kept in this repo (`catalog.txt`), in `~/.local/bin`.

   A tool already on your `PATH` at a good enough version is left alone. A tool that cannot be installed (no root and no release, download failed) is skipped and listed at the end; the rest still installs.
5. Links `~/.zshrc` to the file in the clone, and `~/.config/starship.toml` and `~/.tmux.conf` when starship and tmux are installed. An existing file is moved to a backup first (`~/.zshrc-<timestamp>`), and every backup, link and installed component is recorded in `~/.local/state/server-shell/state`.
6. With delta, adds one line to `~/.gitconfig`: an `include.path` to `profile/delta.gitconfig` in the clone, which makes delta git's pager. Nothing else in `~/.gitconfig` is touched, and a second run adds nothing.
7. If your login shell is not zsh and you are at a terminal, asks whether to run `chsh`. Without a terminal (CI, `docker build`, cloud-init) or with `--yes`, it only prints the `chsh -s …` command.

### Choose what to install

zsh, antidote and the `.zshrc` are always installed. On top of that you pick a profile and add or remove components:

| Profile | Components |
|---------|------------|
| `minimal` (default) | starship |
| `server` | minimal + fzf, ripgrep (`rg`), fd, bat, eza, zoxide (`z`), btop, jq, delta, ncdu, lnav, lazydocker, tmux, and the zsh plugins fzf-tab and zsh-history-substring-search |
| `dev` | server + lazygit |

Optional, in no profile (tick them in the menu or use `--with`): atuin, gh, mosh, dust, duf, yazi, yq, sd, tealdeer (`tldr`), xh, doggo, mtr, hyperfine, dive, trash-cli, and lazygit outside `dev`. A component that needs another one brings it along (fzf-tab needs fzf).

In the shell, each tool is wired only when it is installed: Ctrl-R and Ctrl-T with fzf, `z` with zoxide, `ll`, `la` and `lt` with eza, Ctrl-R with atuin, Up/Down search the history for what you typed. `ls`, `cat`, `find`, `grep` and `cd` are never replaced.

- **At a terminal, with no options:** a menu asks for the profile, then shows the components as a numbered list. Type numbers to tick or untick them, and press Enter to install.
- **With options** (Dockerfile, cloud-init, scripts): no menu. Pass them after `sh -s --`:

```sh
curl -fsSL https://raw.githubusercontent.com/luispoliveira/server-shell/master/tools/install.sh | sh -s -- --profile server --yes
curl -fsSL …/tools/install.sh | sh -s -- --without starship
```

| Option | Env var | Meaning |
|--------|---------|---------|
| `--profile minimal\|server\|dev` | `SERVER_SHELL_PROFILE` | Start from this profile (default `minimal`). |
| `--with a,b` | `SERVER_SHELL_WITH` | Add these components. |
| `--without a,b` | `SERVER_SHELL_WITHOUT` | Leave these components out. |
| `--yes` | `SERVER_SHELL_YES=1` | Ask nothing; `chsh` is skipped and its command printed. |

A flag wins over its env var. With no terminal and no options, the `minimal` profile is installed.

A run only adds: a component that is already installed stays installed even if you leave it out (removing comes with `server-shell uninstall`, planned).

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

Run the install command again. It pulls the latest `master`, rebuilds the plugin bundle and leaves everything else as it is (a second run creates no backups).

## Customize

Never edit `~/.zshrc`: it is a link into the clone and is replaced on update.

- `~/.zshrc.local`: your own aliases and settings, loaded last, so it can override anything.
- `~/.env`: per-server values and secrets, loaded at startup. Never commit it.
- `INSTRUCTOR=1`: start with a bare `$ ` prompt and no autosuggestions (or run `instructor`).
- `~/.tmux.conf.local`: your own tmux settings, loaded after `profile/tmux.conf`.
- `~/.gitconfig`: settings written after the delta `include.path` win over `profile/delta.gitconfig`.

## Pin a new tool version

For maintainers: `tools/pin <tool> <version>` downloads the release for x86_64 and aarch64, checks the binary is in both, and prints the `catalog.txt` line with the new sha256. Paste it over the old line; the script never edits the catalog.

```sh
tools/pin fzf 0.77.0
```

## Install from a fork, branch or checkout

`SERVER_SHELL_REPO` sets where the code is cloned from (a git URL or a local repo path):

```sh
SERVER_SHELL_REPO=https://github.com/you/server-shell.git sh -c "$(curl -fsSL …/tools/install.sh)"
SERVER_SHELL_REPO=$HOME/src/server-shell sh ~/src/server-shell/tools/install.sh
```

## Uninstall

There is no `uninstall` command yet. By hand:

```sh
rm ~/.zshrc ~/.config/starship.toml ~/.tmux.conf ~/.zsh_plugins.zsh ~/.zsh_plugins_post.zsh
mv ~/.zshrc-<timestamp> ~/.zshrc        # restore your old config, if a backup exists
git config --global --unset include.path "$HOME/.local/share/server-shell/profile/delta.gitconfig"
rm -rf ~/.local/share/server-shell ~/.local/share/antidote ~/.cache/antidote \
       ~/.cache/server-shell ~/.local/state/server-shell
rm -f ~/.local/bin/starship ~/.local/bin/fzf …  # tools that came from a release
brew uninstall starship fzf …            # macOS, the ones you do not use elsewhere
chsh -s /bin/bash                        # if you switched your login shell
```

## MIT License
