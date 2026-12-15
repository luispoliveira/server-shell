# Tasks

## 1. Script de pin

- [x] 1.1 Testes em `tests/catalog.sh` (offline):
  - `tools/pin` com um catálogo temporário cujo URL é `file://` para dois arquivos falsos (x86_64/aarch64) imprime a linha com a versão nova e os dois sha256 certos, e deixa o catálogo igual;
  - um nome desconhecido dá exit ≠ 0;
  - um campo `bin` que não existe no arquivo de uma das arquiteturas dá exit ≠ 0 e nomeia a arquitetura.

  Confirmar que falham.
- [x] 1.2 `tools/pin <nome> <versão>` em POSIX sh (D8): lê a linha, descarrega as duas arquiteturas para um temporário, verifica que o `bin` existe em cada arquivo e imprime a linha. Usa `sha256sum` ou `shasum -a 256`.

## 2. Catálogo

- [x] 2.1 Testes de formato em `tests/catalog.sh`, todos offline:
  - cada linha tem 13 campos;
  - os sha256 têm 64 carateres hexadecimais (ou ficam vazios quando o `url` está vazio);
  - os perfis só podem ser `minimal`, `server` ou `dev`;
  - o `url`, quando existe, tem `{version}`;
  - não há nomes repetidos, nem nomes que também existam em `components/` com `PROFILES=`;
  - os perfis batem com o requisito "Perfis" (o `server` tem as 15 ferramentas listadas; o `dev` tem as mesmas mais o lazygit).

  Confirmar que falham.
- [x] 2.2 `catalog.txt` com o starship e as ~28 ferramentas da proposta (D1). As versões e os sha256 vêm do `tools/pin`, com a última release de cada projeto. tmux, mosh, mtr e trash-cli ficam sem `url`; o `yq` fica com `apt=-`; o delta usa `apt=git-delta` e `brew=git-delta`.

## 3. Motor de instalação

- [x] 3.1 Testes em `tests/catalog.sh`, a correr no Docker:
  - Debian 13 como root: o ripgrep, o fd e o bat vêm do apt, e os comandos `fd` e `bat` funcionam;
  - Ubuntu 24.04 como root: o fzf vem da release e a versão é ≥ 0.48;
  - sem privilégios: o fzf e o ripgrep ficam em `~/.local/bin`, e nenhum comando do apt corre (stub do `apt-get` que falha);
  - um `fzf` falso em `/usr/bin`, que imprime `0.44`, leva à release em `~/.local/bin` e não é tocado;
  - o `yq` vem da release mesmo como root, e o pacote apt `yq` não fica instalado;
  - um sha256 alterado numa cópia do repositório faz a ferramenta aparecer como saltada, sem nenhum binário dela;
  - um `PATH` sem `unzip` salta o lnav, com esse motivo;
  - sem privilégios, `--with tmux` dá exit 0, o tmux aparece em `skipped:` e o estado não tem a sua entrada `component`.

  Confirmar que falham.
- [x] 3.2 `lib/catalog.sh` com `install_tool` (D2): presença e `version_ge`; brew, apt ≥ min ou release; extração pelo sufixo; nomes do Debian; e `SKIP_REASON` mais `return 1` (D3).

## 4. Seleção com o catálogo

- [x] 4.1 Testes em `tests/selection.sh`:
  - as ferramentas do catálogo aparecem no menu e são aceites por `--with`;
  - um opcional (dust) não entra com `--profile dev` e entra com `--with dust`;
  - `--with fzf-tab` com o perfil `minimal` instala o fzf antes do fzf-tab;
  - `--profile server --without fzf` dá exit ≠ 0, antes de alterar ficheiros, e nomeia o `fzf` e o `fzf-tab`;
  - no menu, o starship encontra-se pelo nome e não pelo número 1;
  - um número maior do que o último da lista dá o aviso;
  - um componente saltado aparece na lista `skipped:` do fim, e a sua dependência inversa (o fzf-tab, quando o fzf é saltado) aparece com o motivo `needs fzf`.

  Atualizar os cenários que assumiam o starship no número 1. Confirmar que falham.
- [x] 4.2 `bin/server-shell`:
  - o `selectable()` e o `meta` juntam `components/` e o `catalog.txt`;
  - o `DEPENDS` entra no resolver, no `validate` e na instalação recursiva;
  - os saltados acumulam-se e são impressos no fim, com exit 0;
  - o `configure_<nome>` corre depois de cada instalação bem-sucedida (D3, D4, D5).

  O `components/starship.sh` passa a ter só o `configure_starship`. Os `components/fzf-tab.sh` e `components/history-substring-search.sh` ficam só com metadados (o fzf-tab com `DEPENDS="fzf"`).

## 5. Config do tmux e do delta

- [x] 5.1 Testes em `tests/catalog.sh`:
  - um `~/.tmux.conf` próprio vai para backup e o novo é o symlink para `profile/tmux.conf`;
  - um `~/.gitconfig` com `user.name` e um alias mantém-nos e ganha uma única `include.path` para o delta;
  - o `git config core.pager` devolve `delta`;
  - uma 2.ª corrida deixa o `~/.gitconfig` igual;
  - o estado tem a linha `gitconfig-include`;
  - sem o delta na seleção, o `~/.gitconfig` não é criado.

  Confirmar que falham.
- [x] 5.2 `components/tmux.sh` e `components/delta.sh` com o `configure_*`, e os ficheiros `profile/tmux.conf` (OSC52) e `profile/delta.gitconfig` (D5).

## 6. Plugins e integração no `.zshrc`

- [x] 6.1 Testes em `tests/profile.sh`:
  - com o perfil `server`: o widget `history-substring-search-up` existe; o fzf-tab está ativo; `z` e `ll` existem; o `^R` está ligado ao widget do fzf; `ls` e `cat` não são aliases; o stderr fica vazio;
  - com o perfil `minimal`: nenhum desses plugins é carregado, `z`, `ll`, `la` e `lt` não existem e o stderr fica vazio;
  - o `gst` continua a existir nos dois perfis.

  Confirmar que falham.
- [x] 6.2 Separar os plugins:
  - `profile/zsh_plugins.txt`: o que carrega antes do `compinit`;
  - `profile/zsh_plugins_post.txt`: o que carrega depois, com as marcas `# component:` (D6).

  O CLI gera o `~/.zsh_plugins_post.zsh` filtrado pelo estado. No `.zshrc`: o `source` do 2.º bundle depois do `compinit`, as teclas do history-substring-search e a integração do fzf, do zoxide, do atuin e do eza (D7).

## 7. Testes de instalação completa, CI e docs

- [x] 7.1 Testes de instalação completa e imagem de teste:
  - o `tests/idempotence.sh` e o `tests/macos.sh` passam a usar `--profile server` e verificam cada comando do perfil, o symlink do `~/.tmux.conf` e que o `~/.gitconfig` fica igual na 2.ª corrida;
  - sem privilégios, o tmux tem de aparecer como saltado;
  - o `Dockerfile` dá `unzip` e `bzip2` à imagem `nosudo`.
- [x] 7.2 `.github/workflows/ci.yml`: passo `tests/catalog.sh` nas três distros, e o `tools/pin` no shellcheck.
- [x] 7.3 Atualizar as docs:
  - `README.md`: perfis e ferramentas, regra de origem, saltados, o `include.path` no `~/.gitconfig`, `tools/pin`;
  - `CLAUDE.md`: estrutura, regras e validação;
  - `docs/ROADMAP.md`: itens da Fase 2 marcados, com as divergências descritas.
- [ ] 7.4 Validação completa do `CLAUDE.md` em Debian 13, Ubuntu 24.04 e Ubuntu 26.04, mais o `tests/macos.sh` num Mac. Depois do push, o CI tem de ficar verde, incluindo o job `macos`.
