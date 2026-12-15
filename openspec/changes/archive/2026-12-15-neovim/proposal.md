## Why

O perfil `dev` não tem editor, e o roadmap pede na Fase 4 o Neovim ≥ 0.11 com uma config mínima própria. O apt fica abaixo dessa versão em duas das três distros-alvo:

| Distro | Neovim no apt |
|---|---|
| Debian 13 | 0.10.4 |
| Ubuntu 24.04 | 0.9.5 |
| Ubuntu 26.04 | 0.11.6 |

Por isso, a release do GitHub é a origem normal.

Ao contrário das outras ferramentas, a release do Neovim é uma árvore (`bin/`, `lib/`, `share/nvim/runtime`), e o binário sozinho não arranca. É por isso que o catálogo atual, que copia um só binário para `~/.local/bin`, não chega.

Esta é uma das três changes da Fase 4 (`dev-runtimes`, `docker` e `neovim`). O tmux, que o item do roadmap também referia, já foi entregue na change `cli-catalog`.

## What Changes

- **Neovim no catálogo:** uma linha nova, com o pacote apt `neovim` e a versão mínima 0.11, o brew `neovim`, e a release `nvim-linux-{arch}.tar.gz` fixada com sha256. Pertence ao perfil `dev`. Ficam assim:
  - Ubuntu 26.04 com root: apt;
  - Debian 13 e Ubuntu 24.04, ou sem privilégios: release;
  - macOS: brew.
- **Releases em árvore no catálogo:** uma entrada pode marcar a release como árvore. Nesse caso, o instalador copia a diretoria inteira da release para `~/.local/lib/<nome>` e liga `~/.local/bin/<comando>` ao binário de dentro dela. O sha256 é verificado como nas outras. Quando a versão fixada muda, a árvore é substituída. O `tools/pin` aceita a marca.
- **Uninstall de uma release em árvore:** apaga o symlink e a árvore.
- **Config:** `profile/nvim/init.lua`, só com opções e sem plugins:
  - números de linha;
  - indentação com espaços;
  - pesquisa sem maiúsculas, a não ser que haja alguma;
  - undo persistente;
  - rato;
  - clipboard por OSC52 em sessões SSH.

  Não descarrega nada e arranca offline. A diretoria `~/.config/nvim` é ligada por symlink a `profile/nvim`, com backup da config anterior (incluindo um `init.vim`).
- **Fora:** o `EDITOR`/`VISUAL`, aliases `vi`/`vim` e plugins. O utilizador pode pô-los no `~/.zshrc.local`.
- **README, CLAUDE.md e roadmap:** o item do Neovim fica marcado, e o "e tmux" sai do item por já estar feito.

## Capabilities

### New Capabilities

- `neovim`: o Neovim como componente: versão mínima, origem por distro, a config mínima ligada por symlink e o arranque sem erros e offline.

### Modified Capabilities

- `tool-catalog`: requisito novo para as releases em árvore (instalação, substituição na versão nova).
- `lifecycle`: o `uninstall` de uma ferramenta de release em árvore apaga também a árvore (requisito "uninstall de um componente").
- `component-selection`: o perfil `dev` passa a ter o neovim (requisito "Perfis").

## Open Questions

Nenhuma. Ficou decidido em explore que a config é um `init.lua` sem plugins e que o tmux já está feito. Os valores das opções do `init.lua` são os defaults propostos em `design.md`. Mudá-los não altera os requisitos nem as tasks.

## Impact

- **Código novo:** `components/neovim.sh` (`configure_neovim`/`unconfigure_neovim`) e `profile/nvim/init.lua`.
- **Código alterado:**
  - `lib/catalog.sh`: instalação de uma release em árvore;
  - `bin/server-shell`: o uninstall apaga a árvore;
  - `tools/pin`: aceita a marca de árvore;
  - `catalog.txt`: linha do neovim.
- **Testes:**
  - novo `tests/neovim.sh`, com origem por distro, árvore, arranque headless sem stderr e offline, config com backup, OSC52 em SSH, versão nova, uninstall e 2.ª corrida;
  - alterado `tests/catalog.sh`, para o formato da marca e o pin de uma árvore;
  - alterado `tests/macos.sh`, para cobrir o `--with neovim`.
- **CI:** um passo novo para o `tests/neovim.sh` na matriz.
- **Docs:** `README.md`, `CLAUDE.md` e `docs/ROADMAP.md`.
- **Dependências:** nenhuma nova.
