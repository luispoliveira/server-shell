# Design

## Context

- O instalador atual (`tools/install.sh`, 20 linhas) não tem `set -e`. O exit dele é o do último `curl`.
- O `profile/.zshrc` carrega o oh-my-zsh inteiro. O `lib/` do omz é que define o histórico (`HISTFILE`, `HISTSIZE`, `SAVEHIST`), os keybindings, a completion (respeita `CASE_SENSITIVE`) e `git_prompt_info`. Sem ele, o zsh não guarda histórico.
- O apt foi verificado nas 3 distros da matriz:

  | Pacote | Debian 13 | Ubuntu 24.04 | Ubuntu 26.04 |
  |---|---|---|---|
  | `starship` | 1.22.1 | — | 1.22.1 |
  | `zsh-antidote` | 1.9.7 | 1.9.4 | 1.10.0 |
  | `zsh-completions` | — | — | — |

- Segundo a documentação do antidote, o `ohmyzsh/ohmyzsh path:lib` e o `path:plugins/<x>` carregam partes do omz sem o framework, e o `antidote bundle` gera o ficheiro estático.
- O harness da `test-harness` (o `Dockerfile` com `ARG BASE`, o `tests/idempotence.sh` e o CI) já existe, e esta change adapta-o.
- O motivo e as decisões de âmbito estão no proposal.md. O comportamento está nas specs `shell-installer`, `shell-profile` e `install-validation`.

## Goals / Non-Goals

**Goals:**
- O mínimo de estrutura que as Fases 2 e 3 precisam: o bootstrap, o CLI, a lib e um ficheiro por componente.
- Um arranque do zsh sem rede e sem carregar o framework do omz.

**Non-Goals:**
- Resolver dependências entre componentes (`DEPENDS=`): com 3 componentes chega uma ordem fixa no `bin/server-shell`. Entra na Fase 2, com a escolha.
- `uninstall`/`is_installed` por componente: entram na Fase 3, com o ciclo de vida.
- Fixar versões dos plugins do antidote: ficam no default branch. Isto é revisto no `update` da Fase 3.
- Caminhos brew/macOS.

## Decisions

### 1. Fluxo

```
curl | sh ---> tools/install.sh (bootstrap, POSIX, main() na ultima linha)
                 | verifica git/curl
                 | clone SERVER_SHELL_REPO -> ~/.local/share/server-shell   (ou git pull --ff-only)
                 v
               ~/.local/share/server-shell/bin/server-shell install
                 | . lib/common.sh         (log/die, detect_os, priv, pkg_*, link_file, state_add)
                 | detect_os -> debian|ubuntu, senao die
                 | . components/zsh.sh       ; install_zsh        (apt; chsh so com TTY)
                 | . components/antidote.sh  ; install_antidote   (clone fixado + antidote bundle)
                 | . components/starship.sh  ; install_starship   (apt ou release+sha256)
                 v
               link_file ~/.zshrc               -> profile/.zshrc
               link_file ~/.config/starship.toml -> profile/starship.toml
```

O bootstrap só sabe clonar e delegar. O `update` da Fase 3 reduz-se a "pull e voltar a correr o install".
- **Alternativa:** o bootstrap faz `source` da lib diretamente. Fica rejeitada, porque a Fase 3 teria de mexer no bootstrap (decisão 4 do proposal).

### 2. Os componentes são ficheiros de funções, carregados com `.`

Cada `components/<nome>.sh` só define `install_<nome>()` e as constantes do componente (por exemplo, `STARSHIP_VERSION` e os sha256 por arquitetura). Não executa nada ao ser carregado. Isto permite aos testes carregar o ficheiro, redefinir uma constante (como o sha256, para o cenário "Checksum errado") e chamar a função, sem env vars só para testes.

### 3. Privilégios e pacotes (`lib/common.sh`)

- `priv`: root, `sudo` se existir, senão vazio. O `pkg_install` só corre quando `priv` não é vazio.
- `pkg_available <pkg>`: o `Candidate:` do `apt-cache policy` não é `(none)`.
- `pkg_install`: `DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends`, com um `apt-get update` antes da 1.ª instalação da corrida.
- `detect_os`: com `uname -s` = `Darwin`, falha com a mensagem da Fase 2. Senão lê o `ID` do `/etc/os-release` e aceita `debian` e `ubuntu`.

### 4. antidote: clone fixado, bundle gerado na instalação, `.zshrc` sem antidote

- Clone `--depth 1 --branch <tag fixada>` para `~/.local/share/antidote`. Se já existir, não se mexe.
- O `install_antidote` corre `zsh -c '. antidote.zsh; antidote bundle < profile/zsh_plugins.txt > ~/.zsh_plugins.zsh'`. Os clones dos plugins acontecem aqui e não no arranque.
- O `profile/.zshrc` faz `source ~/.zsh_plugins.zsh` e não carrega o antidote. Assim o arranque não usa rede, e se o ficheiro faltar o erro vai para o stderr, que o CI apanha.
- O `profile/zsh_plugins.txt` tem: `zsh-users/zsh-completions kind:fpath path:src`, `ohmyzsh/ohmyzsh path:lib`, `ohmyzsh/ohmyzsh path:plugins/git`, `ohmyzsh/ohmyzsh path:plugins/docker`, `zsh-users/zsh-autosuggestions` e `zsh-users/zsh-syntax-highlighting` (o último, como pede o plugin).
- **compinit:** o `lib/` do omz espera que o `compinit` tenha corrido. O `.zshrc` faz `autoload -Uz compinit && compinit` depois de pôr o fpath do zsh-completions e antes do `lib/`. Forma escolhida: o `lib/` e os plugins chamam `compdef` ao carregar, antes de haver `compinit`. O `.zshrc` define um `compdef` provisório que guarda as chamadas numa fila, faz `source` do bundle, remove-o, corre `compinit -d $ZSH_CACHE_DIR/zcompdump` e repete as chamadas da fila. Assim o bundle fica num só ficheiro e o `compinit` corre uma vez. Os cenários "Arranque limpo" e "Aliases git" validam-na, e os aliases do plugin `git` ficam com a completion `_git`.
- **Progresso:** o `antidote bundle` escreve `# antidote cloning …` no stderr. O `install_antidote` guarda-o num ficheiro temporário e só o mostra se o bundle falhar.
- A 2.ª corrida regenera o bundle. Sem plugins novos, o conteúdo é igual, por isso a idempotência mantém-se.
- **Alternativa:** `antidote load` no `.zshrc`. Fica rejeitada porque clona no 1.º arranque e depois de cada mudança do `.txt` (rede no arranque, output no stderr).
- **Alternativa:** pacote apt `zsh-antidote`. Fica rejeitada: as versões diferem entre as 3 distros e o pacote exige privilégios (decisão 12 do proposal).

### 5. starship: apt ou release verificada

- Se o starship já está no `PATH` ou existe `~/.local/bin/starship`, não se faz nada.
- Senão, com `pkg_available starship` e privilégios, usa-se o apt.
- Senão, descarrega-se `starship-<arch>-unknown-linux-musl.tar.gz` da release `STARSHIP_VERSION` para um diretório temporário, verifica-se com `sha256sum -c` contra a constante do componente, extrai-se e faz-se `install -m 0755` para `~/.local/bin`.
- O mapeamento de arquiteturas é `x86_64` e `aarch64`. Outra arquitetura falha com uma mensagem.
- A versão e os sha256 fixam-se na implementação, a partir da última release estável, num só sítio (`components/starship.sh`).

### 6. `link_file` e estado

`link_file <destino> <origem>`:
- se o destino já é um symlink para a origem, não faz nada;
- senão, se o destino existe, faz `mv` para `<destino>-<epoch>` e regista `backup<TAB>destino<TAB>backup`;
- depois faz `ln -s` e regista `link<TAB>destino<TAB>origem`.

O estado fica em `~/.local/state/server-shell/state`. Antes de acrescentar uma linha, faz-se `grep -qxF` para não a duplicar. O nome de backup `~/.zshrc-<epoch>` é o mesmo do instalador antigo.

### 7. `chsh`

- O shell de login vem de `getent passwd "$(id -un)"`.
- Há TTY se `/dev/tty` abre para leitura. Com TTY, pergunta `[y/N]` lendo de `/dev/tty` e só corre `chsh -s "$(command -v zsh)"` com `y`.
- Sem TTY, imprime `chsh -s <zsh>` e continua.

### 8. `profile/.zshrc`

A ordem do ficheiro é esta:
1. `CASE_SENSITIVE=true` e `HISTFILE`/`HISTSIZE`/`SAVEHIST`. Têm de vir antes do `lib/` do omz, que os lê.
2. O `PATH` (`~/.local/bin`, `~/bin`, `~/.yarn/bin`).
3. O locale: `locale -a | grep -qix 'en_US\.utf-\?8'`, senão `C.UTF-8`.
4. O bundle estático e o `compinit` (decisão 4).
5. O `setopt inc_append_history share_history`.
6. O `eval "$(starship init zsh)"`, se o `starship` existir.
7. Os aliases `us-*`, `instructor` e `rename-master`, sem mudanças. Segue-se o `INSTRUCTOR`.
8. O `~/.env`.
9. O `~/.zshrc.local`, no fim.

O `instructor` faz `PS1='$ '`. O starship define o `PROMPT` uma vez no init e não o repõe no precmd, por isso o override fica. Isto é validado pelo cenário "Modo instrutor por variável".

### 9. `profile/starship.toml`

Os módulos são `username` (`show_always`, `style_user` verde, `style_root` vermelho bold), `hostname` (`ssh_only = false`), `directory` (`truncation_length = 1`), `git_branch` e `git_status` reduzido a um `*` quando há alterações, e `character` com o símbolo `$` (verde no sucesso, vermelho no erro). O `format` é explícito, com `[`, `@`, `]` e `( )` literais. Não há outros módulos (`add_newline = false`).

O marcador de alterações passa do `✗` do tema antigo para `*`. É uma consequência da decisão 3 (só ASCII), e não um comportamento novo.

### 10. Testes: a imagem instala a partir de um repo git criado com a working tree

```
ARG BASE=debian:13-slim
FROM ${BASE} AS base
RUN apt-get ... ca-certificates git curl          # sem zsh: o install tem de o instalar
COPY . /src                                       # .dockerignore: .git, openspec/, docs/
RUN git -C /src init -q && git -C /src add -A && git -C /src -c ... commit -qm "working tree" \
 && git config --system --add safe.directory /src/.git
RUN useradd -m -s /bin/sh nosudo                  # para a instalacao sem sudo

FROM base AS nosudo                               # zsh instalado pelo "admin", mais nada
RUN apt-get ... zsh

FROM base                                         # stage por defeito: instalado como root
RUN SERVER_SHELL_REPO=/src sh /src/tools/install.sh
```

- O `safe.directory` é preciso porque o `/src` pertence ao root e o `nosudo` clona-o; sem ele o git recusa o repo ("dubious ownership").
- O stage `nosudo` existe porque, na imagem final, o root já instalou o starship (pelo apt no Debian 13 e no Ubuntu 26.04). O `nosudo` encontrava-o no `PATH` e nunca passava pelo caminho da release, que é o que o cenário "Utilizador sem sudo" quer testar. No stage `nosudo` só há o zsh, como num servidor onde um administrador o instalou.

O clone que se testa é o do bootstrap a sério, e o conteúdo é a working tree, mesmo por commitar. Copiar o `.git` real testaria só o HEAD.

Há 3 scripts em `tests/`, todos POSIX e corridos dentro da imagem:
- **`idempotence.sh`:**
  - se ainda não há instalação (estado inexistente), corre a 1.ª. É o caso do `nosudo`;
  - verifica ficheiros e symlinks e o `zsh -i -c exit` com o stderr vazio;
  - faz o snapshot (os `readlink` dos symlinks, o `cksum` do estado e do bundle, e a lista `ls ~/.zshrc-*`);
  - faz a 2.ª corrida e o diff;
  - também verifica que o `~/.zshrc` resolve para um ficheiro igual a `/src/profile/.zshrc`.
- **`bootstrap.sh`:** cobre os cenários de `shell-installer` que não são o caminho normal, cada um com um `HOME` temporário. São eles: o script truncado (sem a última linha), a falta do `git` e a falta do `zsh` sem privilégios (`PATH` com symlinks para tudo menos o comando), o macOS (um `uname` stub no `PATH`), o pull com alterações locais, o subcomando desconhecido, o checksum errado (carrega `components/starship.sh` e redefine o sha256), o `chsh` sem TTY (procura `chsh -s` no output), o `~/.oh-my-zsh` intacto e o clone existente atualizado sem voltar a ser clonado (um ficheiro marcador no `.git` do clone sobrevive à 2.ª corrida).
- **`profile.sh`:** cobre os cenários de `shell-profile`. O prompt vem de `starship prompt`, com o ANSI removido, num diretório fora de git e num repo com alterações, e verifica-se que é só ASCII e que tem cores de root e de erro. Verifica também:
  - os aliases `gst`;
  - o `ZSH` sem omz;
  - o `HISTFILE`/`SAVEHIST` e as opções `share_history`/`inc_append_history` (um comando passado com `zsh -i -c` não entra no histórico, por isso não se testa entre sessões);
  - o locale (C.UTF-8 na imagem slim; en_US depois de gerar o locale com `locales`);
  - o `~/.zshrc.local` a fazer override;
  - o `INSTRUCTOR=1`.

O arranque sem rede corre no CI com `docker run --network none`.

- **Alternativa:** `COPY` só de `tools/` e `profile/`, com `SERVER_SHELL_REPO` a apontar para essa pasta. Fica rejeitada porque não é um repo git e o clone falharia.

### 11. CI

- No `lint`, o `sh -n` e o `shellcheck` passam a correr sobre `tools/install.sh bin/server-shell lib/*.sh components/*.sh tests/*.sh`. O `sh -n` corre num loop por ficheiro.
- O `install` tem, por distro, estes passos: o build da imagem final e do stage `nosudo` (`--target nosudo`), a verificação da distro, o `zsh -n`, `idempotence.sh` como root, `docker run --user nosudo … server-shell:nosudo … idempotence.sh`, `bootstrap.sh`, `profile.sh` e `docker run --network none … zsh -i -c exit` com o stderr vazio.
- O `zsh -n` passa a apontar para `profile/.zshrc`, porque o tema é removido.

## Risks / Trade-offs

- **[A instalação depende do GitHub (repo, antidote, plugins, release do starship).]** Um falso vermelho no CI resolve-se com re-run. O arranque do zsh não depende da rede (decisão 4).
- **[Plugins no default branch.]** Uma mudança upstream pode partir o arranque. O check de stderr apanha-a no CI, e o `update` da Fase 3 é que vai decidir sobre fixar versões.
- **[Ordem do `compinit` com o `lib/` do omz.]** Se estiver errada, aparece `compdef: command not found` no stderr. O cenário "Arranque limpo" falha e não deixa passar.
- **[O starship como root fica em `/root/.local/bin` quando não há apt.]** Fica por utilizador, não no sistema. Aceite: cada utilizador corre o seu install.
- **[Versão fixada do starship fica velha.]** A Fase 5 (workflow mensal) revê-a.
- **[O prompt muda nos servidores existentes (sem `#` de root, sem 🐳, `*` em vez de `✗`).]** É uma mudança decidida e está marcada como BREAKING no proposal.

## Migration Plan

- **Servidores com a instalação antiga:** correr o bootstrap.
  - O `~/.zshrc` antigo vai para `~/.zshrc-<epoch>`, fica registado no estado e passa a ser um symlink.
  - O `~/.oh-my-zsh` fica no disco, sem uso, até à migração da Fase 3.
- **Rollback manual:**
  - `mv` do backup registado no estado de volta para `~/.zshrc`;
  - `rm ~/.config/starship.toml`.
- **Ordem no repo:** a `test-harness` é arquivada antes desta change (pré-requisito do proposal).
