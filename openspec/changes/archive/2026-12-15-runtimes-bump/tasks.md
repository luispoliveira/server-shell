# Tasks

## 1. Testes (antes do bump)

- [x] 1.1 Em `tests/mise.sh`, trocar as verificações `v24.`/`3.14.` por `v26.`/`3.15.` ("runtimes: node is 26.x", "python is 3.15.x", "zsh: node 26", "update without runtimes: node 26 again"). Confirmar que falham contra o `profile/mise.toml` atual: `docker build --target nosudo . -t server-shell:nosudo && docker run --rm --entrypoint sh server-shell:nosudo /src/tests/mise.sh`.
- [x] 1.2 Em `tests/mise.sh`, acrescentar o cenário "Máquina com os runtimes anteriores":
  - com o mise já instalado, `mx mise install node@24`;
  - depois, `ss update`;
  - verificar que `node --version` no zsh interativo começa por `v26.`, que `python --version` indica `3.15.` e que existe `$h/.local/share/mise/installs/node/24*`.
  Confirmar que falha antes do bump (o `v26.` não aparece).
- [x] 1.3 Em `tests/macos.sh` (linhas 91 e 95), trocar `v24.`/"node 24" por `v26.`/"node 26". Verificar com `sh -n tests/macos.sh` e o shellcheck do `CLAUDE.md`.

## 2. libatomic1 (Node 26 no Linux)

- [x] 2.0a Escrever primeiro os testes em `tests/mise.sh` para o requisito "Biblioteca do Node no Linux":
  - root numa imagem sem `libatomic1`: o pacote fica instalado e há a linha `package mise libatomic1` no estado;
  - já presente: nenhuma linha `package mise`;
  - nosudo via `su`, antes de o root o instalar: exit 0, aviso com `apt-get install libatomic1` e o mise no estado;
  - `uninstall mise`: o pacote fica instalado, o output tem `apt-get remove` com `libatomic1` e a linha sai do estado.
  Confirmar que falham sem o código.
- [x] 2.0b `components/mise.sh`:
  - no `configure_mise`, fora do macOS e antes do `mise install`: se `dpkg -s libatomic1` falha, com `has_priv` e `pkg_available` faz `pkg_install` + `state_add package mise libatomic1`; sem privilégios, `log` com o aviso e `sudo apt-get install libatomic1`;
  - no `unconfigure_mise`: junta os pacotes `package mise` ao `pkgs_apt` e faz `state_drop package mise`, como o `unconfigure_docker`.
  Verificar que os testes da 2.0a passam e que o shellcheck 0.9.0 está limpo.

## 3. Bump

- [x] 3.1 `profile/mise.toml`: `node = "26"` e `python = "3.15"`. Verificar que o `tests/mise.sh` (1.1 e 1.2) passa em Debian 13, Ubuntu 24.04 e Ubuntu 26.04 (`--build-arg BASE=…`). Verificar também que o arranque offline com o mise continua sem stderr, com o passo `server-shell:mise` do `CLAUDE.md`.

## 4. Documentação

- [x] 4.1 `README.md`: a tabela de perfis (linha `dev`) e a secção do mise passam a dizer Node 26 e Python 3.15. Acrescentar que, em Debian/Ubuntu, o mise instala o `libatomic1` (sem `sudo`, um administrador tem de o instalar) e que um `update` instala as versões novas e deixa as antigas em `~/.local/share/mise`, sem os pacotes globais npm/pip. Verificar com `grep -n "Node 2[46]\|3\.1[45]" README.md`.
- [x] 4.2 `docs/ROADMAP.md`:
  - a tabela de componentes (`mise + Node 26, Python 3.15`) e a secção "Runtimes" do contexto passam a indicar o Node 26 como LTS ativo, o 24 em manutenção e o novo calendário anual a partir do 27;
  - o item da Fase 5 "Rever os defaults de runtimes" fica `[x]`, reescrito para o que foi feito, com `` _(change `runtimes-bump`)_ ``.
  Verificar que não sobra nenhuma referência a "Node 22 → LTS seguinte".

## 5. Integração

- [x] 5.1 Correr a validação completa do `CLAUDE.md` (sintaxe, shellcheck 0.9.0, builds e testes Docker) nas três distros, e o `sh tests/macos.sh` num Mac com Homebrew. Tudo tem de passar.

## Workflow follow-up

- Arquivar a change depois do push para `master` e do CI verde (incluindo o job `macos`).
