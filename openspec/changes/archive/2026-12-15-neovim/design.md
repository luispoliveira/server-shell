# Design

## Context

- O `install_tool` (`lib/catalog.sh`) descarrega a release, verifica o sha256, extrai para um temporário e faz `install -m 0755` de **um** ficheiro (`release_bin`) para `~/.local/bin/<cmd>`. O `remove_component` apaga só esse ficheiro.
- O campo `bin` (o 10.º) de algumas entradas já aponta para um `…/bin/<cmd>` dentro do arquivo (`btop/bin/btop`, `gh_{version}_linux_{arch}/bin/gh`). Esses binários são autónomos e não precisam de árvore. Por isso, "o caminho tem `/bin/`" não serve para decidir o modo árvore.
- O tarball `nvim-linux-{x86_64,arm64}.tar.gz` (v0.13.0 em 2026-12-15) traz `nvim-linux-<arch>/{bin,lib,share}`. O `bin/nvim` procura o runtime em `../share/nvim/runtime`, relativo a si mesmo. Um symlink para o binário funciona porque o Neovim resolve o caminho real.
- O `link_file` e o `restore` já funcionam com diretorias (`mv` do destino para o backup), e foi assim que o `~/.oh-my-zsh` passou a ser tratado.
- Neovim no apt (2026-12-15): Debian 13 0.10.4, Ubuntu 24.04 0.9.5, Ubuntu 26.04 0.11.6.

## Goals / Non-Goals

**Goals:**
- `nvim` ≥ 0.11 nas três distros e no macOS, com e sem root.
- Uma config que arranca offline, sem plugins e sem nada para manter.
- Suporte a releases em árvore no catálogo, com o mínimo de formato novo.

**Non-Goals:**
- Plugins, gestores de plugins, LSP e treesitter (decisão do utilizador: só `init.lua`).
- `EDITOR`/`VISUAL` e aliases `vi`/`vim`: mudariam o comportamento de outras ferramentas (git, crontab). Ficam para o `~/.zshrc.local`.
- Converter outras entradas (gh, btop) para o modo árvore.
- AppImage: precisa de FUSE, que não existe em containers.

## Decisions

### D1. Marca `tree:` no campo `bin`

Uma entrada em árvore escreve o campo `bin` como `tree:nvim-linux-{arch}/bin/nvim`.

- **No `install_tool`:** com a marca, a diretoria "árvore" é a que está dois níveis acima do binário (`nvim-linux-<arch>`). Ela é copiada para `~/.local/lib/<nome>.new`, depois:
  - remove-se a `~/.local/lib/<nome>` antiga;
  - faz-se `mv` da nova para o lugar;
  - faz-se `ln -sf` de `~/.local/bin/<cmd>` para `~/.local/lib/<nome>/bin/<cmd>`.

  Sem a marca, nada muda.
- **No `tools/pin`:** a marca é tirada antes de verificar que o binário existe em cada arquitetura, e volta a ser impressa na linha.
- **No teste de formato:** o `bin` pode começar por `tree:`, e o resto tem de acabar em `/bin/<comando>`.
- **Alternativas rejeitadas:**
  - um 14.º campo no catálogo: mexe em todas as ~30 linhas, no `cat_load`, no pin e nos testes por causa de uma só ferramenta;
  - decidir pelo `/bin/` no caminho: mudaria o gh e o btop (ver Context);
  - um `install_neovim` próprio em `components/neovim.sh`: duplicaria o download, o sha256, a arquitetura, a versão fixada e o estado, que o catálogo já faz.

### D2. A árvore fica em `~/.local/lib/<nome>`, sem versão no caminho

O `~/.local/lib` está ao lado do `~/.local/bin`, que o instalador já usa.

- **Porquê `~/.local/lib` e não `~/.local/share/<nome>`:** a `~/.local/share/nvim` é a diretoria de dados do próprio Neovim, e `~/.local/share/server-shell` é o clone.
- **Porquê sem versão no caminho:** o symlink nunca muda. Uma versão nova substitui a árvore. O estado já guarda a versão, e a regra "Release na versão fixada" decide quando reinstalar.

### D3. O uninstall apaga a árvore

No `remove_component`, a origem `release` com a marca `tree:` faz `rm -f ~/.local/bin/<cmd>` e `rm -rf ~/.local/lib/<nome>`. A árvore é recriada pelo instalador em cada versão, e o utilizador não tem lá dados (esses ficam em `~/.local/share/nvim` e `~/.local/state/nvim`, que ficam intocados).

### D4. Config: `~/.config/nvim` → `profile/nvim/` (a diretoria inteira)

Ligar só o `init.lua` deixaria um `init.vim` anterior ao lado dele, e o Neovim recusa os dois juntos (E5422). Ligar a diretoria move a config antiga inteira para o backup, e o `restore` repõe-na.

O `undodir` e o `shada` ficam em `~/.local/state/nvim` (os defaults do Neovim), por isso nada é escrito no clone.

### D5. Conteúdo do `init.lua` (defaults propostos)

```lua
vim.opt.number = true
vim.opt.expandtab = true
vim.opt.shiftwidth = 4
vim.opt.tabstop = 4
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.undofile = true
vim.opt.mouse = 'a'
if vim.env.SSH_TTY then
  local osc52 = require('vim.ui.clipboard.osc52')
  vim.g.clipboard = {
    name = 'OSC 52',
    copy = { ['+'] = osc52.copy('+'), ['*'] = osc52.copy('*') },
    paste = { ['+'] = osc52.paste('+'), ['*'] = osc52.paste('*') },
  }
end
```

- O `vim.ui.clipboard.osc52` existe desde o 0.10, por isso serve para a mínima 0.11.
- Os filetype plugins do Neovim continuam a ajustar a indentação por linguagem.
- Não há override local da config, porque a `~/.config/nvim` é o clone. Quem quiser a sua config usa `--without neovim` ou `uninstall neovim`, e o Neovim instalado fica a usar a config do utilizador. Um `init.local.lua` só entra se for pedido.
- Só ASCII.

### D6. Testes em `tests/neovim.sh`, na imagem `server-shell:nosudo`

- Como root, nas três distros: a origem esperada por distro (release em Debian 13 e Ubuntu 24.04, apt em 26.04).
- Como `nosudo`: a release em árvore.
- `nvim --headless +qa` com o stderr vazio. As opções são lidas com `nvim --headless -c 'lua io.stdout:write(…)' +qa`.
- Com `SSH_TTY=x`, o nome do clipboard é `OSC 52`.
- O backup de um `init.vim`, o clone limpo depois de gravar um ficheiro, e uma 2.ª corrida.
- A versão nova: com uma release em árvore falsa (offline), em vez de duas releases reais do Neovim: no `tests/catalog.sh` (o pin muda e o `install` troca a árvore) e no `tests/lifecycle.sh` (um commit novo no repo de origem fixa outra versão e o `server-shell update` troca a árvore).
- O uninstall.

O passo offline do CI é `docker run --network none … nvim --headless +qa`.

## Risks / Trade-offs

- **A árvore ocupa cerca de 30 MB por utilizador.** → É aceitável numa máquina de desenvolvimento, e só acontece sem o apt ≥ 0.11.
- **O tarball oficial é linkado contra a glibc**, por isso o Alpine e as distros muito antigas não o correm. → O Alpine está fora do âmbito, e as distros-alvo têm glibc recente.
- **A `~/.local/lib` não está no `PATH` nem é standard XDG.** → Só o symlink em `~/.local/bin` é usado. A diretoria é documentada no README.
- **A config fica fixa: quem já tem uma config do Neovim perde-a para um backup ao instalar o perfil `dev`.** → O backup fica registado e o `uninstall neovim` repõe-no. O README avisa, e `--without neovim` evita-o.
- **Conflito no requisito "Perfis" com as changes `dev-runtimes` e `docker`.** → Task de fecho.
