# Design

## Context

- `bin/server-shell` lista os componentes selecionáveis lendo `PROFILES=` e `DESCRIPTION=` no topo de `components/*.sh`, instala a base (`zsh antidote`) e depois a seleção, por ordem alfabética, e regista `component<TAB><nome>` no estado.
- O `components/starship.sh` já faz o que agora se generaliza: brew no macOS; apt (`pkg_available`/`pkg_install`) com privilégios; senão, a release fixada com sha256 em `~/.local/bin`. Hoje, um checksum errado dá `die`.
- O `.zshrc` carrega um só bundle do antidote **antes** do `compinit`, e fila as chamadas `compdef` até lá. Isto serve o `zsh-completions` e o oh-my-zsh, mas não o fzf-tab: segundo o README dele, tem de carregar depois do `compinit` e antes dos plugins que embrulham widgets (autosuggestions, syntax-highlighting). Por sua vez, o history-substring-search tem de carregar depois do syntax-highlighting.
- Apt das distros (verificado em dezembro de 2026):
  - o Ubuntu 24.04 tem fzf 0.44 (o `fzf --zsh` pede ≥ 0.48) e não tem lazygit, dust, xh nem atuin;
  - o pacote `yq` das três distros é o yq 3.x, em Python, e não o yq 4.x do mikefarah.
- 12 dos 23 projetos não publicam checksums nas releases.
- Os formatos das releases variam: `.tar.gz`, `.tbz` (btop), `.zip` (lnav, yazi) e binário solto (tealdeer, yq). O `debian:13-slim` não tem `unzip` nem `bzip2`.

## Goals / Non-Goals

**Goals:**
- Uma regra de instalação para ~30 ferramentas, definida por dados (uma linha cada) e não por um script cada.
- Tudo o que vem de fora do gestor de pacotes é verificado contra um sha256 que está no repositório.
- Um componente que não se consegue instalar não impede os outros nem o shell base.
- Fixar uma versão nova custa um comando.

**Non-Goals:**
- `uninstall` e `update`, que ficam para a Fase 3. O estado regista o que é preciso para o `uninstall` (o componente e o include do `~/.gitconfig`).
- O workflow mensal de atualização de versões (Fase 5); o `tools/pin` é a peça que ele vai usar.
- O sync do atuin, um repositório apt para o gh e o Alpine.
- Arquiteturas além de x86_64 e aarch64.

## Decisions

### D1. `catalog.txt`: uma linha por ferramenta, campos separados por `|`
Ficheiro na raiz do repositório, lido com `while IFS='|' read …` sem `source`. Linhas com `#` e vazias são ignoradas. Os campos, por esta ordem:

```
name|cmd|profiles|apt|min|brew|version|url|arch_x86_64,arch_aarch64|bin|sha_x86_64|sha_aarch64|description
fzf|fzf|server dev|fzf|0.48|fzf|0.76.0|https://github.com/junegunn/fzf/releases/download/v{version}/fzf-{version}-linux_{arch}.tar.gz|amd64,arm64|fzf|<64hex>|<64hex>|fuzzy finder (Ctrl-R, Ctrl-T)
```

- **`cmd`** é o comando que se procura no `PATH` e se instala; pode ser diferente do nome (`ripgrep` → `rg`, `tealdeer` → `tldr`).
- **`profiles`:** separados por espaços; vazio quer dizer opcional.
- **`apt` / `brew`:** `-` quer dizer que o gestor não é usado (o `yq` tem `apt=-`).
- **`min`:** vazio quer dizer sem versão mínima.
- **`url`:** usa `{version}` e `{arch}`. Os nomes de arquitetura de cada projeto (`x86_64-unknown-linux-musl`, `amd64`, `linux-musl-x86_64`, …) ficam no campo 9.
- **`bin`:** o caminho do binário dentro do arquivo, com `{version}`/`{arch}`. Vazio quer dizer que o download é o próprio binário.
- **`url` vazio:** não há release (tmux, mosh, mtr, trash-cli). Sem privilégios, a ferramenta é saltada.

*Alternativas:*
- Um ficheiro por ferramenta em `components/`: 30 ficheiros quase iguais.
- Um ficheiro shell com variáveis: obriga a fazer `source` de dados.
- TSV: os tabs são invisíveis num diff, e o `|` não aparece em URLs nem em sha256.

### D2. `lib/catalog.sh`: `install_tool <name>`, com ordem de origem fixa
```
ja presente (cmd no PATH ou em ~/.local/bin, e versao >= min)? -> ok
macOS                                  -> brew_install <brew>
apt != - e has_priv e candidato apt >= min -> pkg_install <apt>; nomes Debian
url != -                               -> release: curl, sha256, extrair, ~/.local/bin
senao                                  -> skip "no package and no release without root"
```
- **Versões:** a do candidato apt compara-se com `dpkg --compare-versions`. A do comando presente obtém-se com o 1.º `[0-9]+(\.[0-9]+)+` do `<cmd> --version` e compara-se com uma função `version_ge` em `awk`. Isto só corre quando `min` não está vazio.
- **Extração pelo sufixo do URL:** `.tar.gz`/`.tgz` com `tar -xzf`; `.tbz` com `tar -xjf` (precisa de `bzip2`); `.zip` com `unzip`; outro sufixo quer dizer binário solto. Se falta o descompressor, a ferramenta é saltada com esse motivo.
- **Nomes do Debian:** depois de um `pkg_install` de `fd-find` ou `bat`, se o `cmd` não existe mas `fdfind`/`batcat` existe, cria o symlink em `~/.local/bin`. Ficam fixos num `case`, porque só há estes dois.
- **sha256:** `sha256sum`, ou `shasum -a 256` se o primeiro não existir (o `tools/pin` também corre no macOS).

### D3. Saltar em vez de falhar: `install_*` devolve 1 e põe `SKIP_REASON`
- Os `install_*` do catálogo e dos componentes devolvem 1 com `SKIP_REASON="…"` quando o problema é do componente (download, checksum, sem origem, sem descompressor).
- O CLI acumula `nome: motivo` e não regista o componente no estado. Também não corre o `configure_<nome>` (D5), nem instala os componentes que dependem dele (motivo `needs <dep>`).
- No fim imprime `skipped:` com a lista, e o exit é 0.
- `die` fica para erros do instalador e da base (zsh, antidote, argumentos).
- **Muda o comportamento atual:** um checksum errado no starship deixa de dar exit ≠ 0. O requisito "Componente starship" foi alterado em conformidade.

### D4. Componentes do catálogo e de `components/` numa só lista
- O `selectable()` junta os nomes de `components/*.sh` que têm `PROFILES=` aos de `catalog.txt`, por ordem alfabética. O `meta` lê `PROFILES`/`DESCRIPTION`/`DEPENDS` de um e de outro.
- Um nome que exista nos dois sítios é um erro, que o teste do catálogo apanha.
- `profiles` vazio no catálogo, ou `PROFILES=""` num componente, quer dizer opcional: aparece no menu e aceita `--with`, mas nenhum perfil o marca.
- **`DEPENDS`** só existe em `components/`, em `fzf-tab.sh` (`DEPENDS="fzf"`); o catálogo não precisa dele.
  - O resolver acrescenta as dependências à seleção.
  - A instalação é recursiva, com uma guarda de "já tratado", e as dependências instalam-se primeiro.
  - `--without` de uma dependência de algo selecionado dá erro no `validate`.

### D5. Config: `configure_<nome>` em `components/<nome>.sh`, corrido depois da instalação
Uma ferramenta do catálogo pode ter um `components/<nome>.sh` sem `PROFILES=`, só com `configure_<nome>`. O CLI corre-o depois de um `install_tool` bem-sucedido.
- **starship:** o `components/starship.sh` passa a ter só o `configure_starship`, que liga o `~/.config/starship.toml`. Sai do `bin/server-shell` o caso especial do starship.
- **tmux:** o `configure_tmux` liga o `~/.tmux.conf` a `profile/tmux.conf`, com `set -g set-clipboard on` e `terminal-features ',*:clipboard'` para o OSC52 (tmux ≥ 3.2, que as três distros e o brew têm). O `~/.tmux.conf.local` é carregado no fim.
- **delta:** o `configure_delta` corre o `git config --global --get-all include.path`. Se ainda não tem o caminho do clone, corre `git config --global --add include.path <clone>/profile/delta.gitconfig`. Depois regista `gitconfig-include<TAB><caminho>` no estado. O `profile/delta.gitconfig` define o `core.pager`, o `interactive.diffFilter` e uma secção `[delta]` sem cores fixas.

### D6. Plugins: um 2.º bundle depois do `compinit`, gerado a partir de uma lista com marcas
- O `profile/zsh_plugins.txt` fica com o que carrega antes do `compinit` (completions, oh-my-zsh `lib/`, `git`, `docker`).
- O novo `profile/zsh_plugins_post.txt` tem, por esta ordem: `Aloxaf/fzf-tab # component:fzf-tab`, `zsh-users/zsh-autosuggestions`, `zsh-users/zsh-syntax-highlighting` e `zsh-users/zsh-history-substring-search # component:history-substring-search`.
- Depois de instalar a seleção, o CLI filtra as linhas com `# component:X` cujo X não está no estado e gera o `~/.zsh_plugins_post.zsh` com o antidote. O `.zshrc` faz `source` dele depois do `compinit` e do `fzf --zsh`: o script do fzf também liga o Tab, e carregá-lo antes deixa o Tab com o fzf-tab.
- Os componentes `fzf-tab.sh` e `history-substring-search.sh` só declaram metadados; o `install_*` deles não faz nada.
- O `.zshrc` liga as teclas ↑/↓ ao `history-substring-search-up/down`, só se esses widgets existirem.

### D7. Integração no `.zshrc`: só nomes novos, cada um protegido por `$+commands[...]`
- Ativa o `source <(fzf --zsh)`, o `eval "$(zoxide init zsh)"`, o `eval "$(atuin init zsh)"` e `alias ll='eza -l'`, `la='eza -la'` e `lt='eza --tree --level=2'`.
- Não define nenhum alias para `ls`, `cat`, `find`, `grep` nem `cd`.
- O atuin é ativado depois do fzf, para ficar com o Ctrl-R quando os dois existem, e com `--disable-up-arrow`, para o ↑ continuar com o history-substring-search.
- O script do `fzf --zsh` faz `setopt zle`, que falha sem terminal (`zsh -i -c`): o stderr desse `source` é descartado. Com terminal, as teclas ficam ligadas na mesma.

### D8. `tools/pin <nome> <versão>`
- Lê a linha do `catalog.txt`, substitui a versão, descarrega as duas arquiteturas para um diretório temporário, calcula os sha256 e imprime a linha nova. Não escreve no catálogo.
- Aceita qualquer URL que o `curl` aceite, por isso o teste usa `file://`, sem rede.
- Não é chamado pelo instalador; é uma ferramenta de manutenção, e por isso fica em `tools/` e não em `bin/`.

## Risks / Trade-offs

- **CI mais lento e dependente da rede:**
  - Nos jobs sem privilégios, cada distro descarrega ~15 releases do perfil `server`, e mais nos testes de opcionais.
  - Só os testes de seleção e de pin correm sem rede.
  - Uma release apagada no GitHub parte o CI, como já acontece com o starship.
- **aarch64 só testado pelo `tools/pin`:** o CI corre em x86_64, por isso um caminho de binário errado num arquivo aarch64 só aparece num servidor ARM.
  - *Mitigação:* o pin descarrega e lista o arquivo das duas arquiteturas e falha se o campo `bin` não existir em alguma.
- **~60 sha256 para manter:** cada atualização de versão é um `tools/pin` mais uma revisão do diff. Sem o workflow da Fase 5, as versões envelhecem.
- **O `~/.gitconfig` é escrito:** é o 1.º ficheiro do utilizador em que o instalador escreve, mas só com o `git config --add` de uma linha e só com o delta selecionado.
  - O estado guarda essa linha para o `uninstall` a remover.
  - Uma config `core.pager` do utilizador escrita depois do include ganha à nossa, o que é aceitável.
- **Imagem sem privilégios:** a imagem `nosudo` passa a ter `unzip` e `bzip2`, instalados pelo "admin" como o `zsh`, para o perfil `server` instalar tudo menos o tmux. O caminho "falta o descompressor" testa-se com um `PATH` sem eles.
- **macOS:** o `tests/macos.sh` passa a instalar o perfil `server`, o que faz ~15 `brew install`. No CI isto custa alguns minutos; num Mac de desenvolvimento, essas fórmulas ficam instaladas.
- **Menu com ~32 linhas:** continua usável num terminal de 40 linhas, e é preciso fazer scroll num de 24. Agrupar por secções fica para quando alguém se queixar.
