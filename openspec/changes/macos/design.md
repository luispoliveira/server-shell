# Design

## Context

O `detect_os` (`lib/common.sh`) faz `die` em Darwin antes de ler o `/etc/os-release`. O que é específico de Linux está em quatro sítios:
- `pkg_available`/`pkg_install`/`apt_update_once` (apt);
- `components/zsh.sh` (`getent passwd` para o shell de login);
- `components/starship.sh` (tarball `linux-musl` e `sha256sum`);
- os testes, que correm todos em Docker (root, `su nosudo`, stubs do apt, `script -qec`).

O resto do instalador já é portável para o macOS: o antidote (git + zsh), o `link_file`, o estado, o menu (`/dev/tty`) e o `sed`/`tr`/`grep -qxF` do `bin/server-shell`. Motivação: ver proposal.md.

## Goals / Non-Goals

**Goals:**
- `install` completo no macOS com Homebrew, com os componentes atuais (zsh do sistema, antidote, starship).
- Um ponto único onde o SO é decidido (`OS_ID`), para que a change `cli-catalog` só tenha de escolher entre a coluna apt e a coluna brew.

**Non-Goals:**
- Instalar o Homebrew, ou fazer fallback para binários darwin sem brew.
- Uma camada genérica de "gestor de pacotes": nesta change só o starship usa o brew; a abstração só é decidida quando o catálogo tiver as duas colunas.
- Testar Intel (`/usr/local`) no CI. Ver riscos.

## Decisions

### D1. `detect_os` passa a devolver `OS_ID=macos`
Em Darwin, por esta ordem:
1. `id -u` = 0 → `die` (o brew recusa root);
2. procurar o brew (D2), e `die` com o comando de instalação do Homebrew se não houver;
3. `OS_ID=macos`.

Tudo corre antes de qualquer escrita, como hoje. Debian/Ubuntu não mudam. Os componentes decidem com `case "$OS_ID"`.
*Alternativa:* um `lib/macos.sh` separado. Rejeitada porque são ~15 linhas.

### D2. Procura do brew e `PATH`
`command -v brew`, senão `/opt/homebrew/bin/brew`, senão `/usr/local/bin/brew`. Se o brew vier de um caminho fixo, a sua pasta é acrescentada ao `PATH` do processo do instalador. Assim, o `brew install starship` e o `command -v starship` funcionam sem mais código. O `profile/.zshrc` repete a mesma procura (só os caminhos fixos, quando o `brew` não está no `PATH`) com `eval "$(<brew> shellenv)"`. Este passo corre **antes** do `export PATH="$HOME/.local/bin:…"`, para que `~/.local/bin` continue à frente.
*Alternativa:* exigir que o utilizador tenha o `brew shellenv` no `~/.zprofile`. Rejeitada: um shell sem essa linha ficava sem starship.

### D3. zsh do sistema e shell de login
No macOS, o `install_zsh` não instala nada: o `/bin/zsh` existe sempre. O shell de login lê-se com uma função `login_shell` em `lib/common.sh`:
- macOS: `dscl . -read "/Users/$(id -un)" UserShell`;
- Linux: o `getent` atual.

A pergunta do `chsh` e o caso sem TTY/`--yes` não mudam. No macOS, o caminho proposto é sempre o `/bin/zsh`, mesmo que haja um zsh do brew à frente no `PATH` (este não está no `/etc/shells`, e o `chsh` falharia). Em Linux continua a ser o `command -v zsh`.
*Alternativa:* `brew install zsh`. Rejeitada em explore: o `chsh` para um shell fora do `/etc/shells` precisa de `sudo`.

### D4. starship via brew
O `install_starship` mantém o `command -v starship` (já instalado → nada a fazer) e ganha `macos) brew install starship` antes do caminho apt/release. O output do brew é encaminhado como o do apt (silencioso, mostrado em caso de erro).

### D5. Testes
- **`tests/macos.sh`** (novo): corre diretamente no runner ou num Mac, nunca em Docker.
  - Usa uma HOME descartável e `SERVER_SHELL_REPO` = a working tree (com `git init` num diretório temporário a partir da árvore, como faz o Dockerfile), e corre com `--yes`, para que nenhuma pergunta fique à espera de um terminal quando se corre num Mac.
  - Verifica: a instalação completa, o `zsh -i -c exit` sem stderr e uma 2.ª corrida igual (o mesmo snapshot que o `tests/idempotence.sh`).
  - Não toca na `~/.zshrc` real. Pode instalar o starship com o brew na máquina, e isso fica escrito no cabeçalho do script.
- **`tests/bootstrap.sh`**: os cenários macOS continuam no Docker com o stub de `uname` → Darwin:
  - como root → mensagem de "não-root";
  - como `nosudo` (sem brew nos três sítios) → mensagem do Homebrew.

  Nos dois casos, nenhum ficheiro é alterado.
- **`tests/profile.sh`**: um stub `/opt/homebrew/bin/brew` cujo `shellenv` exporta uma variável marcador e põe `/opt/homebrew/bin` no `PATH`. Verifica que o zsh interativo carrega o marcador e que `~/.local/bin` fica antes de `/opt/homebrew/bin`. O caso "sem Homebrew" é o arranque limpo que já é testado.
- **CI**: um job `macos` (`runs-on: macos-latest`, `needs: lint`) corre o `tests/macos.sh`.

## Risks / Trade-offs

- [Intel (`/usr/local/bin/brew`) sem cobertura no CI, porque os runners Intel do GitHub estão a ser retirados] → o caminho fica só na lista de procura (D2), e o teste do `.zshrc` cobre a lógica de procura com o caminho Apple Silicon.
- [`macos-latest` muda de versão sem aviso e o roadmap pede as duas últimas versões] → começar só com `macos-latest`. Acrescentar a versão anterior à matriz quando o GitHub tiver as duas imagens estáveis. Isto não muda a spec.
- [Sem Xcode Command Line Tools, o `/usr/bin/git` é um stub que falha no `git clone` do bootstrap] → o Homebrew já exige as CLT, por isso só acontece numa máquina sem brew. Nesse caso, o bootstrap falha no clone com a mensagem do `xcrun`, sem ter instalado nada.
- [`brew install` no CI é lento e depende da rede] → aceitável: é um só pacote com bottle.

## Migration Plan

Nada a migrar. Num Mac, quem já corria o instalador via Docker continua a poder fazê-lo. A instalação nativa faz backup da `~/.zshrc` existente, como em Linux.
