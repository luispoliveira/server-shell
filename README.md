# server-shell

One command to set up a nice zsh on servers and containers: zsh, [antidote](https://github.com/mattmc3/antidote) plugins (oh-my-zsh `git`/`docker` aliases, autosuggestions, syntax highlighting, completions) and a plain-ASCII [starship](https://starship.rs) prompt:

```
[user@host] dir (branch *) $
```

## Supported systems

- Debian 13 and Ubuntu 24.04 / 26.04 (minimal `-slim` images included), tested in CI.
- Not yet: macOS (planned), Alpine (out of scope).

The installer needs `git` and `curl`. It works as root, with `sudo`, or without either (see below).

## Install

```sh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/luispoliveira/server-shell/master/tools/install.sh)"
```

Then open a new shell (or run `zsh`).

What it does:

1. Clones this repo into `~/.local/share/server-shell` (or updates it with `git pull --ff-only`).
2. Installs `zsh` with apt if it is missing.
3. Installs antidote (pinned version) and builds the plugin bundle `~/.zsh_plugins.zsh`, so zsh never downloads anything at startup.
4. Installs starship: with apt where the package exists, otherwise the pinned GitHub release, checked against its sha256, in `~/.local/bin`.
5. Links `~/.zshrc` and `~/.config/starship.toml` to the files in the clone. An existing file is moved to a backup first (`~/.zshrc-<timestamp>`), and every backup and link is recorded in `~/.local/state/server-shell/state`.
6. If your login shell is not zsh and you are at a terminal, asks whether to run `chsh`. Without a terminal (CI, `docker build`, cloud-init) it only prints the `chsh -s …` command.

### On a server

- **As root, or as a user with `sudo`:** run the command above. zsh comes from apt (sudo may ask for your password).
- **As a user without `sudo`:** an administrator has to install zsh first (`apt-get install zsh`). Then run the command above: everything else goes into your home directory.
- **In a Dockerfile:** `RUN sh -c "$(curl -fsSL …/tools/install.sh)"`, then `ENTRYPOINT ["/bin/zsh"]` or `SHELL`. No questions are asked when there is no terminal.

### On your computer

Only Debian/Ubuntu for now; on macOS the installer stops with a message until macOS support lands. To try it on a Mac, use Docker:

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

## Install from a fork, branch or checkout

`SERVER_SHELL_REPO` sets where the code is cloned from (a git URL or a local repo path):

```sh
SERVER_SHELL_REPO=https://github.com/you/server-shell.git sh -c "$(curl -fsSL …/tools/install.sh)"
SERVER_SHELL_REPO=$HOME/src/server-shell sh ~/src/server-shell/tools/install.sh
```

## Uninstall

There is no `uninstall` command yet. By hand:

```sh
rm ~/.zshrc ~/.config/starship.toml ~/.zsh_plugins.zsh
mv ~/.zshrc-<timestamp> ~/.zshrc        # restore your old config, if a backup exists
rm -rf ~/.local/share/server-shell ~/.local/share/antidote ~/.cache/antidote \
       ~/.cache/server-shell ~/.local/state/server-shell
rm -f ~/.local/bin/starship              # only if it came from the release
chsh -s /bin/bash                        # if you switched your login shell
```

## MIT License
