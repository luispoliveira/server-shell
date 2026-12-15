# Tasks

## 1. mise no catálogo

- [x] 1.1 Testes em `tests/mise.sh` (novo, com `tests/helpers.sh`):
  - como root, `install --with mise` deixa o `~/.local/bin/mise`;
  - o estado regista `component mise release <versão do catálogo>`;
  - `/etc/apt/sources.list.d` fica igual;
  - como `nosudo` (via `su`), o mise também fica em `~/.local/bin` e nenhum `apt-get` corre;
  - o teste de formato do catálogo (`tests/catalog.sh`) aceita a linha nova.

  Confirmar que falham: o mise ainda não está no catálogo.
- [x] 1.2 Linha do mise no `catalog.txt` (D1): `apt=-`, `brew=mise`, perfil `dev`, URL raw `mise-v{version}-linux-{arch}` e arquiteturas `x64,arm64`. A versão e os sha256 vêm do `tools/pin mise <última versão>`. Verificar que os testes de 1.1 passam em `server-shell:nosudo`.

## 2. Config e runtimes

- [x] 2.1 Testes em `tests/mise.sh`:
  - `~/.config/mise/config.toml` é um symlink para `profile/mise.toml`;
  - com um config anterior, este fica num backup registado no estado;
  - uma 2.ª corrida não cria backups novos;
  - no zsh interativo, `node --version` começa por `v24.` e `python --version` indica `3.14.`;
  - com um `mise` falso no `PATH` cujo `install` falha, o exit é 0, há um aviso e o estado mantém o mise;
  - depois de uma falha, `update` volta a correr `mise install` (o mise falso regista cada chamada num ficheiro).

  Confirmar que falham.
- [x] 2.2 `profile/mise.toml` com `node = "24"` e `python = "3.14"`, e `components/mise.sh` com `configure_mise` (D2, D3): `link_file` da config e `mise install` pelo caminho que o `install_tool` deixou; uma falha só avisa. Verificar com os testes de 2.1 nas três distros.
- [x] 2.3 Se o Python não instalar numa das distros, porque não há binário pré-compilado (ver Risks), ajustar as settings em `profile/mise.toml` e voltar a correr os testes de 2.1.

## 3. Ativação no zsh

- [x] 3.1 Testes de ativação:
  - em `tests/mise.sh`, que já tem o mise com os runtimes: `command -v node` aponta para dentro de `~/.local/share/mise`, `node --version` é 24, o arranque tem o stderr vazio, e o arranque "sem rede" (proxy inalcançável, porque o container de teste precisa de rede para o resto) termina com exit 0 e o stderr vazio;
  - em `tests/profile.sh`: sem o mise no `PATH`, não há hook do mise e o arranque continua com o stderr vazio.

  Confirmar que falham.
- [x] 3.2 Linha `(( $+commands[mise] )) && eval "$(mise activate zsh)"` no bloco de integração do `profile/.zshrc` (D4). Verificar com `zsh -n profile/.zshrc` e com os testes de 3.1.

## 4. Uninstall

- [x] 4.1 Testes em `tests/mise.sh`:
  - `uninstall mise` apaga `~/.local/bin/mise` e o symlink da config;
  - `~/.local/share/mise` continua a existir;
  - o output inclui `~/.local/share/mise`;
  - com um config anterior, este volta a ser o original.

  Confirmar que falham.
- [x] 4.2 `unconfigure_mise` em `components/mise.sh` (D5): `restore` do config e `log` do caminho dos runtimes. Verificar com os testes de 4.1.

## 5. macOS, CI e docs

- [x] 5.1 `tests/macos.sh`: `--with mise` instala o mise pelo brew, deixa o `node --version` em `v24.` no zsh interativo e o uninstall preserva `~/.local/share/mise`. Verificar num Mac ou no job `macos`.
- [x] 5.2 `.github/workflows/ci.yml`: passo `docker run --rm --entrypoint sh server-shell:nosudo /src/tests/mise.sh` na matriz. Verificar que o workflow corre verde. _(Run 49536172219: os jobs das três distros e os passos do mise ficaram verdes. O job `macos` não arrancou por falta de runners do GitHub, e o `tests/macos.sh` passou localmente.)_
- [x] 5.3 Docs:
  - `README.md`: o mise no perfil `dev`, o `profile/mise.toml`, como mudar versões (`~/.config/mise/config.toml` é um symlink; versões próprias com `mise use` num projeto) e o uninstall que deixa `~/.local/share/mise`;
  - `CLAUDE.md`: estrutura (`components/mise.sh`, `profile/mise.toml`, `tests/mise.sh`) e o comando de validação novo;
  - `docs/ROADMAP.md`: o item do mise marcado `[x]` com `_(change `dev-runtimes`)_`, o item do PHP removido da Fase 4 e o PHP posto em "Fora de âmbito" (decisão do utilizador), e as linhas PHP/mise da tabela de perfis atualizadas (mise pela release, não pelo repo apt).

  Verificar com a validação completa do `CLAUDE.md` (sintaxe, shellcheck 0.9.0, build e testes nas três distros).

## 6. Correções da verificação

- [x] 6.1 Testes:
  - em `tests/mise.sh`, a instalação como root passa a ser `--profile dev`, e o estado tem os componentes do `server`, o lazygit e o mise (a não ser os saltados);
  - depois de apagar `~/.local/share/mise/installs`, `server-shell update` com rede volta a deixar o `node --version` em `v24.`;
  - em `tests/lifecycle.sh`, com um ficheiro do clone alterado, `doctor` avisa e nomeia o ficheiro, e o exit é 0.

  Confirmar que o caso do `doctor` falha.
- [x] 6.2 Aviso do clone alterado em `cmd_doctor` (`bin/server-shell`). Verificar com os testes de 6.1.
- [x] 6.3 CI: um passo que instala o mise na imagem `nosudo`, faz `docker commit` e corre `zsh -i -c exit` com `--network none` e o stderr vazio. O mesmo comando vai para a validação do `CLAUDE.md`, e o `doctor` para o README. Verificar o passo localmente.

## Workflow follow-up

- Antes de arquivar: se a change `docker` ou `neovim` já tiver sido arquivada, juntar ao requisito "Perfis" deste delta o componente que ela acrescentou ao `dev`, para o archive não o apagar.
- Arquivar a change depois da revisão.
