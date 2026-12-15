# server-shell

Setup de shell (zsh + antidote + starship) para servidores, containers e macOS. O objetivo é evoluí-lo para servir **diferentes servidores** (distros, users root/não-root, containers) com uma instalação de um só comando.

Fork de `beeman/server-shell`; o `origin` é `luispoliveira/server-shell`.

## Estrutura

- `tools/install.sh`: só o bootstrap, corre via `sh -c "$(curl -fsSL …/tools/install.sh)"`. Clona o repo (`SERVER_SHELL_REPO`) para `~/.local/share/server-shell`, ou faz `git pull --ff-only` se já existir, e corre `bin/server-shell install`, passando-lhe os argumentos (`curl … | sh -s -- --profile server`).
- `bin/server-shell`: CLI, ligado em `~/.local/bin/server-shell`. `install` com seleção de componentes (`--profile`, `--with`, `--without`, `--yes`, as env vars `SERVER_SHELL_*` equivalentes, ou o menu via `/dev/tty`); `update` (pull + `install --installed-only`, sem perguntas); `uninstall [nome]` (desfaz o que o estado regista); `list`; `doctor`. zsh e antidote são base (lista `BASE`), sempre instalados.
- `lib/common.sh`: funções partilhadas (`log`, `die`, deteção da distro, apt com/sem privilégios, ficheiro de estado, `link_file` com backup e `restore`, `sha256_of`). O estado tem linhas `component nome origem [versão]` (origem `present|apt|brew|release`; uma linha antiga sem origem conta como `present`), `link`, `backup`, `file`, `shell`, `gitconfig-include`, `package` (`package docker <pacote>`, um pacote apt que um componente instalou além do do catálogo) e `group` (`group docker <user>`): tudo o que o instalador cria tem de ficar lá, para o `uninstall` o desfazer.
- `catalog.txt`: catálogo de ferramentas, uma por linha, 13 campos separados por `|` (nome, comando, perfis, apt, versão mínima, brew, versão, URL com `{version}`/`{arch}`, nomes das arquiteturas, binário no arquivo, sha256 x86_64/aarch64, descrição). Cada linha é um componente selecionável; perfis vazios = opcional. O binário com a marca `tree:` (`tree:nvim-linux-{arch}/bin/nvim`, tem de acabar em `/bin/<comando>`) é uma release em árvore: a diretoria dois níveis acima vai inteira para `~/.local/lib/<nome>` e o `~/.local/bin/<comando>` é um symlink para lá.
- `lib/catalog.sh`: lê o catálogo e instala uma ferramenta (`install_tool`): já presente com versão ≥ mínima, brew, apt ≥ mínima, ou release com sha256 em `~/.local/bin` (em árvore, `~/.local/lib/<nome>`; o `uninstall` apaga-a). Quando não consegue devolve 1 com `SKIP_REASON` e o CLI lista-a em `skipped:` (exit 0).
- `tools/pin <nome> <versão>`: manutenção; descarrega as duas arquiteturas e imprime a linha do catálogo com os sha256, mantendo a marca `tree:` (nunca escreve no catálogo).
- `tools/apt-report`: manutenção; numa distro Debian/Ubuntu com privilégios, imprime uma tabela markdown com, por ferramenta do catálogo, o candidato do apt, a mínima, a versão fixada e a origem que o instalador escolheria (usa o `apt_ok` de `lib/catalog.sh`), e assinala os pacotes apt novos para ferramentas com `-`. Só lê (atualiza as listas do apt). O CI corre-o nas corridas mensais/manuais e põe-no no job summary.
- `components/`: peças que não são só um binário. `zsh.sh` e `antidote.sh` (base, com `install_*`); `fzf-tab.sh` e `history-substring-search.sh` (plugins, só metadados) declaram no topo `PROFILES="…"`, `DESCRIPTION="…"` e, se precisarem, `DEPENDS="…"` (uma linha cada, lidas com `sed` sem `source`). `starship.sh`, `tmux.sh`, `delta.sh`, `mise.sh`, `neovim.sh` e `docker.sh` só têm `configure_*`, corrido depois de a ferramenta do catálogo ficar instalada, e `unconfigure_*`, o seu inverso para o `uninstall`. O `docker.sh` instala o `docker-cli` quando o `docker.io` não traz o comando (Debian 13) e o compose v2 da distro quando falta e só acrescenta ao grupo `docker` com `y` num terminal; o `unconfigure_docker` só imprime (`apt-get remove`, `gpasswd -d`). No macOS o docker não tem brew: conta o Docker Desktop. Nomes com `-` usam `_` na função (`install_fzf_tab`).
- `profile/.zshrc`: config zsh (plugins via bundle estático, locale, PATH, `~/.env`, aliases `us-*`, `instructor`, `rename-master`, `~/.zshrc.local` no fim). O `~/.zshrc` é um symlink para este ficheiro no clone.
- `profile/zsh_plugins.txt`: plugins carregados antes do `compinit` (completions, `lib/` e os plugins `git`/`docker` do oh-my-zsh, sem o framework). O instalador gera dela o `~/.zsh_plugins.zsh`.
- `profile/zsh_plugins_post.txt`: plugins carregados depois do `compinit`, por esta ordem (fzf-tab, autosuggestions, syntax-highlighting, history-substring-search). Uma linha `# component:X` só entra no `~/.zsh_plugins_post.zsh` se o componente X estiver instalado.
- `profile/tmux.conf` (ligado em `~/.tmux.conf`, clipboard por OSC52) e `profile/delta.gitconfig` (incluído por `include.path` no `~/.gitconfig`, a única linha que o instalador escreve lá).
- `profile/mise.toml`: versões dos runtimes do mise (Node 26, Python 3.15), ligado em `~/.config/mise/config.toml`; o `configure_mise` instala antes o `libatomic1` em Debian/Ubuntu quando falta (pacote extra `package mise libatomic1`, de que o Node 26 precisa; sem privilégios só avisa), corre `mise install` e uma falha só avisa. O uninstall não apaga `~/.local/share/mise`.
- `profile/nvim/init.lua`: config mínima do Neovim (só opções, sem plugins; clipboard OSC52 com `SSH_TTY`). A `~/.config/nvim` inteira é um symlink para `profile/nvim` (um `init.vim` anterior vai com ela para o backup).
- `profile/starship.toml`: prompt `[user@host] dir (branch *) $`, só ASCII. Ligado em `~/.config/starship.toml`.
- `Dockerfile`: imagem de teste (`ARG BASE`, por defeito `debian:13-slim`). O stage `base` não tem zsh e transforma a working tree num repo git em `/src`; o stage `nosudo` tem zsh, `unzip` e `bzip2` instalados pelo "admin"; o stage final instala o perfil `server` como root.
- `tests/macos.sh`: instalação completa + 2.ª corrida no macOS, numa HOME descartável; corre num Mac ou no job `macos` do CI, nunca em Docker.
- `tests/bootstrap.sh`, `tests/profile.sh`, `tests/idempotence.sh`, `tests/selection.sh`, `tests/catalog.sh`, `tests/lifecycle.sh`, `tests/mise.sh`, `tests/neovim.sh`, `tests/docker.sh`: cenários do instalador, comportamento do shell instalado, instalação completa do perfil `server` + 2.ª corrida idempotente (origens no estado, nada reinstalado), seleção (flags, env vars, menu num pty via `script`), catálogo (pin, formato, origem de cada ferramenta, versão fixada, saltados, tmux/delta), ciclo de vida (`list`, `doctor`, `uninstall`, migração do oh-my-zsh, `update`) mise (release, config, runtimes, falha, ativação, uninstall; precisa de rede) neovim (origem por distro, release em árvore, config, opções, OSC52, backup, uninstall; precisa de rede) e docker (pacotes da distro, compose v2, grupo com pergunta, uninstall, 2.ª corrida; precisa de rede, só o cliente, sem `dockerd`). Helpers partilhados em `tests/helpers.sh`.
- `.github/workflows/ci.yml`: shellcheck e matriz Debian 13 / Ubuntu 24.04 / Ubuntu 26.04 em cada push e PR. Também corre no dia 1 de cada mês (`schedule`) e à mão (`workflow_dispatch`), com o `debian:testing` a mais (não bloqueante) e o `tools/apt-report` no job summary.
- `package.json`: só tem scripts `docker:*`, sem dependências.

## Regras

- O instalador (`tools/`, `bin/`, `lib/`, `components/`) é **POSIX `sh`** (corre antes de haver zsh): nada de bashisms. Os ficheiros em `profile/` são zsh.
- Tem de ser **idempotente**: correr duas vezes não pode duplicar plugins nem criar backups novos, nem perder a config do utilizador (faz backup antes de substituir um ficheiro).
- Deve funcionar sem `sudo`/root e em imagens mínimas Debian/Ubuntu (`-slim`); o Alpine está fora de âmbito. Sem privilégios não chama o apt: se faltar o `zsh`, falha e pede a um administrador para o instalar.
- No macOS usa só o Homebrew (nunca `sudo`, nunca como root) e o `/bin/zsh` do sistema. Sem brew falha e aponta para https://brew.sh: o instalador nunca instala o Homebrew. O SO decide-se num só sítio (`OS_ID` do `detect_os`); os componentes ramificam com `[ "$OS_ID" = macos ]`.
- Nunca corre scripts remotos (`curl | sh`): versões fixadas (`ANTIDOTE_VERSION` no componente; versão + sha256 de cada ferramenta no `catalog.txt`, atualizados com `tools/pin`).
- Um componente que não se instala (sem privilégios e sem release, download ou checksum falhados) é saltado e listado no fim, nunca aborta o resto; só a base (zsh, antidote) e erros do próprio instalador usam `die`.
- A origem do código é a variável `SERVER_SHELL_REPO` em `tools/install.sh` (por defeito o fork no GitHub). Não espalhes URLs do repo por outros sítios. As mudanças só chegam aos servidores depois do push para `master`.
- Nunca pôr segredos no repo: valores específicos de cada servidor vão para `~/.env` e mudanças locais ao shell para `~/.zshrc.local` (ambos carregados pelo `.zshrc`, nenhum no git).
- O prompt tem de continuar legível em terminais sem cores e sem fontes com emoji.

## Validação

Corre antes de dares uma mudança por concluída:

```sh
for f in tools/install.sh tools/pin tools/apt-report bin/server-shell lib/*.sh components/*.sh tests/*.sh; do sh -n "$f" || exit 1; done   # sintaxe POSIX
shellcheck -s sh -x tools/install.sh tools/pin tools/apt-report bin/server-shell lib/*.sh components/*.sh tests/*.sh   # bloqueante no CI (0.9.0, ver koalaman/shellcheck:v0.9.0)
zsh -n profile/.zshrc                                   # sintaxe zsh
docker build . -t server-shell:test                     # BASE=debian:13-slim por defeito; --build-arg BASE=ubuntu:24.04 (ou 26.04)
docker build --target nosudo . -t server-shell:nosudo   # mesma BASE, para a instalação sem sudo
docker run --rm --entrypoint sh server-shell:test -c '. /etc/os-release; echo $ID:$VERSION_ID'   # distro certa (ex. debian:13)
docker run --rm --entrypoint sh server-shell:test /src/tests/idempotence.sh                     # instalação completa + 2.ª corrida, como root
docker run --rm --user nosudo --entrypoint sh server-shell:nosudo /src/tests/idempotence.sh     # o mesmo, sem sudo
docker run --rm --entrypoint sh server-shell:test /src/tests/bootstrap.sh                       # cenários do instalador
docker run --rm --entrypoint sh server-shell:test /src/tests/profile.sh                         # plugins, prompt, locale, overrides
docker run --rm --entrypoint sh server-shell:test /src/tests/selection.sh                       # perfis, flags, env vars, menu
docker run --rm --entrypoint sh server-shell:nosudo /src/tests/catalog.sh                       # catálogo, como root numa imagem sem instalação
docker run --rm --entrypoint sh server-shell:nosudo /src/tools/apt-report                       # relatório do apt da distro (rede), como no job mensal
docker run --name withmise --entrypoint sh server-shell:nosudo -c 'SERVER_SHELL_REPO=/src sh /src/tools/install.sh --with mise' && docker commit withmise server-shell:mise && docker rm withmise   # imagem com o mise, para o passo seguinte
docker run --rm --network none --entrypoint sh server-shell:mise -c 'err=$(zsh -i -c exit 2>&1 >/dev/null) && test -z "$err"'   # arranque offline com o mise
docker run --rm --entrypoint sh server-shell:nosudo /src/tests/mise.sh                          # mise, Node e Python (rede), como root numa imagem sem instalação; nosudo via su
docker run --rm --entrypoint sh server-shell:nosudo /src/tests/neovim.sh                        # neovim (rede): origem por distro, árvore, config, como root numa imagem sem instalação; nosudo via su
docker run --name withnvim --entrypoint sh server-shell:nosudo -c 'SERVER_SHELL_REPO=/src sh /src/tools/install.sh --with neovim' && docker commit withnvim server-shell:neovim && docker rm withnvim   # imagem com o neovim
docker run --rm --network none --entrypoint sh server-shell:neovim -c 'cd && err=$(zsh -i -c "nvim --headless +qa" 2>&1 >/dev/null) && test -z "$err"'   # nvim arranca offline sem stderr
docker run --rm --entrypoint sh server-shell:nosudo /src/tests/docker.sh                        # docker (rede): docker.io, compose v2, grupo, uninstall; como root numa imagem sem instalação, utilizadores com sudo via su
docker run --rm --entrypoint sh server-shell:test /src/tests/lifecycle.sh                       # update, uninstall, list, doctor, migração (casos nosudo via su)
docker run --rm --network none --entrypoint sh server-shell:test -c 'err=$(zsh -i -c exit 2>&1 >/dev/null) && test -z "$err"'   # arranque offline e sem stderr
docker run --rm -it server-shell:test                   # shell interativo para inspecionar
sh tests/macos.sh                                       # só num Mac com Homebrew: HOME descartável, faz brew install das ferramentas do perfil server, depois update, uninstall e reinstalação
```

O `Dockerfile` faz commit da working tree (alterações por commitar incluídas) num repo em `/src` e instala com `SERVER_SHELL_REPO=/src`, por isso testa a working tree e não o que está no GitHub. O CI (`.github/workflows/ci.yml`) corre estes mesmos comandos nas três distros, e o `tests/macos.sh` num runner `macos-latest`. Desde nov. 2026 o GitHub tem poucos Macs arm64 e um job sem runner em 15 min é cancelado: volta a correr só esse job (`gh run rerun <run> --job <job>`) e corre o `tests/macos.sh` num Mac. Não uses `macos-15-intel`: o Homebrew já não publica bottles para Intel (Tier 3) e compila tudo.

## Git

Os commits seguem Conventional Commits em inglês (`feat:`, `fix:`, …), como no histórico. Branch principal: `master`.

## README

O `README.md` é o manual de quem instala (em inglês). Mantém-no atualizado no mesmo commit de qualquer mudança que altere o que o utilizador faz ou vê: o comando de instalação, os sistemas suportados, os requisitos (root, `sudo`, sem `sudo`), o que o instalador cria e onde, como atualizar, personalizar (`~/.zshrc.local`, `~/.env`) ou desinstalar, e as variáveis de ambiente (`SERVER_SHELL_REPO`, …). Quando uma fase do roadmap acrescenta comandos ou flags (ex. `update`, `--profile`, macOS), o README passa a documentá-los nessa change.

## Roadmap

O plano está em `docs/ROADMAP.md`. Quando uma change fica implementada (todas as tasks feitas), atualiza o roadmap no mesmo commit ou no seguinte:
- marca com `[x]` os itens da fase que a change cumpriu e acrescenta `` _(change `<nome>`)_ ``;
- se a implementação divergiu do texto do item (ex. outro ficheiro, outra abordagem), reescreve o item para descrever o que foi feito e porquê, numa linha;
- itens só parcialmente cumpridos ficam `[ ]`, com o que falta.

## OpenSpec Explore & Propose

When running OpenSpec explore or propose mode (the `openspec-explore` and `openspec-propose` skills), ask every clarifying question through the **`AskUserQuestion`** tool — never as plain text in the reply. Keep the skill's one-focused-question default; group related questions only when they unlock the same decision (max 4 per call), offer 2–4 concrete options each, and put the recommended option first with `(Recommended)`. Open-ended discussion and findings stay in normal text; only the questions go through the tool.

## OpenSpec Apply

When running OpenSpec apply mode (the `openspec-apply-change` skill, "openspec apply"), before implementing the first task ask through the **`AskUserQuestion`** tool whether to launch multiple agents or not. Ask once per apply run, not once per task. Base the options on `tasks.md`:
- **Single session**: implement every task sequentially in this session. Recommended when the tasks share files or depend on each other, or when there are only a few tasks.
- **Multiple agents in parallel**: one subagent per independent task group. Tasks that touch the same files or depend on each other stay in the same agent. Each agent keeps the SDD order (tests first) and the BLOCKED rule. Recommended only when there are 2+ groups that are truly independent. Name the groups in the option description.

After the agents finish, review their changes together, run build / lint / type-check / tests on the whole working tree, and only then mark the tasks done in `tasks.md`.
