# Tasks

## 1. Releases em árvore no catálogo

- [x] 1.1 Testes em `tests/catalog.sh`, offline, com um catálogo temporário e arquivos falsos por `file://`, como os do pin:
  - uma entrada `tree:` instala a árvore em `~/.local/lib/<nome>` e o symlink `~/.local/bin/<cmd>`, e o estado tem a origem `release` com a versão;
  - uma 2.ª versão fixada substitui a árvore, sem ficheiros da versão antiga;
  - um sha256 errado deixa `~/.local/lib` e `~/.local/bin` iguais e lista a ferramenta em `skipped:`;
  - uma entrada sem a marca continua a ser um ficheiro e não um symlink;
  - `tools/pin` de uma entrada `tree:` imprime a marca e os sha256 e falha se o binário não existir numa arquitetura;
  - o formato aceita o `tree:` só com `…/bin/<comando>`.

  Confirmar que falham.
- [x] 1.2 Modo árvore no `install_tool` (`lib/catalog.sh`) e a marca no `tools/pin` (D1, D2). Verificar com os testes de 1.1 e com `tests/catalog.sh` completo, sem regressões no fzf, gh e btop.

## 2. Uninstall da árvore

- [x] 2.1 Testes em `tests/lifecycle.sh` (com a entrada `tree:` falsa de 1.1):
  - `uninstall <nome>` apaga `~/.local/bin/<cmd>` e `~/.local/lib/<nome>`;
  - o estado fica sem a entrada;
  - o `uninstall` total faz o mesmo.

  Confirmar que falham.
- [x] 2.2 `remove_component` em `bin/server-shell` (D3). Verificar com os testes de 2.1 e com `tests/lifecycle.sh` completo.

## 3. Neovim no catálogo

- [x] 3.1 Testes em `tests/neovim.sh` (novo, imagem `server-shell:nosudo`):
  - como root, em Debian 13 e Ubuntu 24.04, origem `release`, sem o pacote apt `neovim` e `nvim --version` ≥ 0.11 no zsh interativo;
  - em Ubuntu 26.04, origem `apt` e nada em `~/.local/lib`;
  - como `nosudo` (via `su`), a árvore em `~/.local/lib/neovim` e nenhum `apt-get` corre.

  Confirmar que falham.
- [x] 3.2 Linha `neovim` no `catalog.txt`: comando `nvim`, perfil `dev`, `apt=neovim` com mínima `0.11`, `brew=neovim` e `bin=tree:nvim-linux-{arch}/bin/nvim`, com as arquiteturas `x86_64,arm64`. A versão e os sha256 vêm do `tools/pin neovim <última versão>`. Verificar com os testes de 3.1 nas três distros.

## 4. Config mínima

- [x] 4.1 Testes em `tests/neovim.sh`:
  - `~/.config/nvim` é um symlink para `profile/nvim`;
  - com um `~/.config/nvim/init.vim` anterior, a diretoria fica num backup registado e uma 2.ª corrida não cria backups;
  - `nvim --headless +qa` dá exit 0 e o stderr vazio;
  - as opções `number`, `expandtab`, `shiftwidth`=4, `ignorecase`, `smartcase` e `undofile` estão ativas;
  - com `SSH_TTY=x`, o clipboard é `OSC 52`, e sem ele `vim.g.clipboard` fica nulo;
  - gravar um ficheiro com o `nvim` deixa o `git status` do clone limpo;
  - `uninstall neovim` repõe a diretoria original.

  Confirmar que falham.
- [x] 4.2 `profile/nvim/init.lua` (D5) e `components/neovim.sh` com `configure_neovim` (`link_file` da diretoria) e `unconfigure_neovim` (`restore`) (D4). Verificar com os testes de 4.1.

## 5. macOS, CI e docs

- [x] 5.1 `tests/macos.sh`: `--with neovim` instala pelo brew, o `nvim --headless +qa` tem o stderr vazio e o uninstall repõe a `~/.config/nvim`. Verificar num Mac ou no job `macos`.
- [ ] 5.2 `.github/workflows/ci.yml`: um passo para o `tests/neovim.sh` na matriz e outro com `--network none` que corre o `nvim --headless +qa` numa imagem com o neovim instalado. Verificar que o workflow corre verde.
- [x] 5.3 Docs:
  - `README.md`: o neovim no perfil `dev`, as origens, a `~/.local/lib/neovim`, a config mínima (o que ativa, a `~/.config/nvim` anterior vai para backup, `--without neovim` para a manter) e o uninstall;
  - `CLAUDE.md`: a marca `tree:` no formato do catálogo, `~/.local/lib`, `components/neovim.sh`, `profile/nvim/`, `tests/neovim.sh` e o comando de validação;
  - `docs/ROADMAP.md`: o item "Neovim ≥ 0.11 … e tmux" marcado `[x]` com `_(change `neovim`)_`, reescrito sem o tmux (feito no `cli-catalog`) e com a release em árvore.

  Verificar com a validação completa do `CLAUDE.md`.

## Workflow follow-up

- Antes de arquivar: se a change `dev-runtimes` ou `docker` já tiver sido arquivada, juntar ao requisito "Perfis" deste delta o componente que ela acrescentou ao `dev`. O mise (`dev-runtimes`) já foi juntado; falta o `docker`, se for arquivada antes.
- Arquivar a change depois da revisão.
