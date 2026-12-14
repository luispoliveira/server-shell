## Why

O instalador instala sempre a mesma coisa (zsh, antidote, starship). A Fase 2 do roadmap acrescenta ~25 ferramentas e perfis (`minimal`, `server`, `dev`), e antes disso é preciso poder escolher o que se instala: por flags e env vars em Docker/cloud-init, e por um menu quando há terminal. Esta é a 1.ª de 3 changes da Fase 2 (`component-selection`, `macos`, `cli-catalog`) e entrega só o mecanismo de escolha, com os componentes que já existem.

## What Changes

- `bin/server-shell install` aceita `--profile <minimal|server|dev>`, `--with a,b`, `--without a,b` e `--yes`; as env vars `SERVER_SHELL_PROFILE`, `SERVER_SHELL_WITH`, `SERVER_SHELL_WITHOUT` e `SERVER_SHELL_YES` fazem o mesmo. Uma flag ganha à env var do mesmo campo.
- O bootstrap (`tools/install.sh`) passa os argumentos ao `install`, para `curl … | sh -s -- --profile server` funcionar.
- Menu interativo em POSIX `sh` via `/dev/tty`, em dois passos: escolher o perfil, depois ligar/desligar componentes por número. Só aparece com terminal e sem nenhuma flag nem env var de seleção.
- Sem terminal e sem flags/env: aplica o perfil `minimal` sem perguntar.
- Componentes "base" (zsh, antidote e o `.zshrc`) são sempre instalados e não entram na seleção. O starship passa a ser um componente selecionável, presente nos três perfis.
- Uma corrida só acrescenta: componentes já instalados nunca são removidos pelo `install` (isso é o `uninstall` da Fase 3), e reaparecem marcados no menu.
- O ficheiro de estado passa a registar cada componente instalado (`component<TAB><nome>`).
- `--yes` responde "sim" a todas as perguntas, exceto ao `chsh`, que é saltado com aviso.
- README documenta as flags, as env vars e o menu.

Fora desta change: componentes novos e `DEPENDS` (change `cli-catalog`), macOS (change `macos`), `update`/`uninstall`/`list`/`doctor` (Fase 3).

## Capabilities

### New Capabilities

- `component-selection`: como o instalador decide que componentes instala: perfis, flags, env vars, precedência, menu interativo, componentes base e corridas que só acrescentam.

### Modified Capabilities

- `shell-installer`: o bootstrap passa os argumentos ao `install`; o CLI aceita as opções de seleção; o shell por defeito ganha o caso `--yes`; o ficheiro de estado regista componentes instalados.

## Open Questions

Nenhuma. As decisões de explore estão em `design.md`.

## Impact

- `tools/install.sh`, `bin/server-shell`, `components/starship.sh` (cabeçalho com perfis e descrição), `components/zsh.sh` (`--yes`).
- `tests/`: novo `tests/selection.sh` (flags, env vars, menu via pseudo-terminal) e `tests/helpers.sh` (helpers que saem do `tests/bootstrap.sh` e passam a ser partilhados); `.github/workflows/ci.yml` e a secção de validação do `CLAUDE.md` passam a correr o `tests/selection.sh`.
- `README.md`, `docs/ROADMAP.md` (itens da Fase 2 cumpridos).
- Sem dependências novas: o teste do menu usa o `script` do util-linux/bsdutils, que já existe nas imagens Debian/Ubuntu.
