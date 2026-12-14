# Proposal

## Why

O instalador atual tem vários problemas:
- corre `curl | sh` do oh-my-zsh;
- descarrega ficheiros soltos com `REPO_RAW`;
- não verifica dependências;
- acaba com o exit do último `curl`;
- não sabe o que instalou.

Por isso não dá para o tornar modular nem para fazer update/uninstall. Esta change fecha o resto da Fase 1 do `docs/ROADMAP.md`: um bootstrap que clona o repo, um CLI com `install`, os componentes zsh/antidote/starship, a correção do locale e o `~/.zshrc.local`. Em cima disso constroem-se as Fases 2 (escolha) e 3 (ciclo de vida).

## What Changes

- **BREAKING:** o `tools/install.sh` passa a ser um bootstrap POSIX:
  - `set -eu`, com tudo dentro de `main()`, chamado na última linha;
  - verifica `git`/`curl` e falha com uma mensagem clara;
  - clona o repo para `~/.local/share/server-shell`, ou faz `git pull --ff-only` se o clone já existir;
  - chama `bin/server-shell install`.
- **BREAKING:** o `REPO_RAW` sai. A origem passa a ser `SERVER_SHELL_REPO` (URL git ou caminho local; por defeito o fork no GitHub), definida num só sítio.
- Novo `bin/server-shell`, só com o subcomando `install`. A Fase 3 acrescenta `update`, `uninstall`, `list` e `doctor`.
- Novo `lib/common.sh` com:
  - deteção de SO e versão (Debian/Ubuntu; o macOS falha com a mensagem "chega na Fase 2");
  - privilégios: root direto, `sudo` se existir, senão sem pacotes do sistema;
  - log;
  - backup e symlink;
  - ficheiro de estado em `~/.local/state/server-shell/`.
- Novos componentes em `components/` (`zsh`, `antidote`, `starship`):
  - **zsh:** apt quando há privilégios; sem zsh e sem privilégios, falha com uma mensagem clara. Faz `chsh` só com TTY e depois de perguntar.
  - **antidote:** git clone numa versão fixada, e gera o bundle estático na instalação.
  - **starship:** apt quando o pacote existe e há privilégios. Senão, usa a release do GitHub numa versão fixada, com sha256 verificado, em `~/.local/bin`.
- **BREAKING:** o oh-my-zsh deixa de ser instalado e carregado como framework. O `lib/` e os plugins `git` e `docker` do omz continuam a ser carregados pelo antidote, para manter o histórico, a completion e os aliases. Junta-se `zsh-autosuggestions`, `zsh-syntax-highlighting` e `zsh-completions`. Um `~/.oh-my-zsh` que já exista fica intocado (a migração é na Fase 3).
- **BREAKING:** o prompt passa a vir do starship (`profile/starship.toml`), só em ASCII: `[user@host] dir (git) $`, com o user a vermelho e bold quando é root. O `#` de root e o 🐳 saem. O `profile/luispoliveira.zsh-theme` é removido.
- O `~/.zshrc` passa a ser um symlink para o `profile/.zshrc` do clone, com backup do ficheiro anterior. Também se cria `~/.config/starship.toml` como symlink.
- Locale: `en_US.UTF-8` se existir em `locale -a`, senão `C.UTF-8`.
- O `~/.zshrc.local` é carregado no fim, se existir. O instalador nunca o escreve, tal como o `~/.env`.
- Testes e CI:
  - o `Dockerfile` deixa de pré-instalar o zsh e instala a partir de um repo git criado com a working tree;
  - o `tests/idempotence.sh` passa a verificar a nova instalação e a ausência de backups novos;
  - o CI liga o check de stderr no arranque do zsh;
  - o CI testa também a instalação como utilizador sem `sudo`.

## Capabilities

### New Capabilities
- `shell-installer`: o que o instalador faz numa máquina. Inclui o bootstrap, as dependências, a deteção de SO, os privilégios, os componentes zsh/antidote/starship, os backups, o estado, o `chsh` e o comportamento numa 2.ª corrida.
- `shell-profile`: o comportamento do shell instalado. Inclui os plugins, o prompt, o locale, os overrides locais (`~/.env`, `~/.zshrc.local`) e os aliases e funções que se mantêm (`us-*`, `instructor`, `rename-master`).

### Modified Capabilities
- `install-validation`: os critérios de "instalação bem-sucedida" e de idempotência deixam de se referir ao oh-my-zsh. Liga-se o check de stderr, deixa de haver tolerância a backups extra, e entra a instalação sem `sudo`.

## Decisões

| # | Questão | Decisão |
|---|---------|---------|
| 1 | Âmbito do SO | Só Debian/Ubuntu. O macOS é detetado e falha com uma mensagem clara até à Fase 2. |
| 2 | Plugins do omz | `lib/`, `git` e `docker` do omz carregados pelo antidote, sem o framework. |
| 3 | Prompt | Só ASCII, com `$` sempre e o user a vermelho e bold quando é root. Sem 🐳. |
| 4 | Entrypoint | `bin/server-shell install`, chamado pelo bootstrap. |
| 5 | `chsh` | Só com TTY e depois de perguntar. Sem TTY, salta e imprime o comando a correr à mão. |
| 6 | starship sem apt ou sem privilégios | Release do GitHub numa versão fixada, com sha256 verificado, em `~/.local/bin`. Nunca o script `curl \| sh`. |
| 7 | stderr no arranque do zsh | Passa a ser critério de falha no CI. |
| 8 | `~/.oh-my-zsh` existente | Fica intocado. A migração é na Fase 3. |
| 9 | Estado | `~/.local/state/server-shell/` guarda só os backups e os symlinks criados. |
| 10 | Sem zsh e sem privilégios | Falha com uma mensagem clara. |
| 11 | Locale | `en_US.UTF-8` se existir em `locale -a`, senão `C.UTF-8`. |
| 12 | antidote | `git clone` numa versão fixada, e não o pacote apt (as versões variam entre 1.9.4 e 1.10.0 nas 3 distros). |

## Open Questions

Nenhuma. Tudo o que esta change especifica está decidido acima.

## Pré-requisitos

- A change `test-harness` tem de estar **arquivada** antes desta. O delta de `install-validation` altera requisitos que só existem na spec principal depois desse arquivo, e o arquivo depende do CI verde depois do push.

## Impact

- **Ficheiros:**
  - novos: `bin/server-shell`, `lib/common.sh`, `components/{zsh,antidote,starship}.sh`, `profile/starship.toml`, `profile/zsh_plugins.txt` e `.dockerignore`;
  - reescritos: `tools/install.sh`, `profile/.zshrc`, `Dockerfile` e `tests/idempotence.sh`;
  - alterados: `.github/workflows/ci.yml`, `CLAUDE.md` (estrutura, `SERVER_SHELL_REPO` em vez de `REPO_RAW`, validação) e `docs/ROADMAP.md` (itens da Fase 1, segundo a regra do `CLAUDE.md`);
  - removido: `profile/luispoliveira.zsh-theme`.
- **Servidores já instalados:** a próxima execução do instalador troca o `~/.zshrc` por um symlink (com backup) e deixa de carregar o omz. Os aliases do omz `git`/`docker` mantêm-se. O prompt muda.
- **Dependências externas:** GitHub (repo, antidote, plugins e release do starship). Os pacotes apt `zsh` e `starship` só se usam quando há privilégios.
