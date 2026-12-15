# Proposal

## Why

O `profile/mise.toml` fixa o Node 24 e o Python 3.14. Desde outubro de 2026, o Node 26 é o LTS ativo (EOL em abril de 2029), e o 24 passou a manutenção. O Python 3.15 também saiu em outubro de 2026 e já tem build pré-compilado no mise (3.15.3). A regra do roadmap é que o default seja o LTS mais recente, e esta change cumpre esse item da Fase 5 ("Rever os defaults de runtimes").

## What Changes

- `profile/mise.toml`: `node = "26"` e `python = "3.15"`. Continua a fixar só a major e a minor, e o mise escolhe o patch mais recente.
- **BREAKING** para quem tem o perfil `dev`: o próximo `server-shell update` instala o Node 26 e o Python 3.15 e ativa-os no zsh. O Node 24 e o Python 3.14 ficam em `~/.local/share/mise`, mas deixam de estar ativos. Os pacotes globais npm/pip instalados com as versões antigas não passam para as novas.
- O binário pré-compilado do Node 26 precisa do `libatomic.so.1`, que o 24 não pedia e que não existe nas imagens `-slim` (Debian 13, Ubuntu 24.04 e 26.04, verificado). Em Debian/Ubuntu, o componente mise passa a instalar o pacote `libatomic1` quando falta, como pacote extra registado no estado (o mesmo padrão do `docker-cli` no componente docker). Sem privilégios, só avisa e imprime o comando para um administrador. O `uninstall mise` junta-o à linha `apt-get remove` que imprime, sem o remover.
- `tests/mise.sh` e `tests/macos.sh` passam a verificar `v26.` e `3.15.`.
- `README.md` (tabela de perfis e secção do mise) e `docs/ROADMAP.md`:
  - a tabela de componentes e a secção "Runtimes" do contexto passam a indicar Node 26 e Python 3.15;
  - o item da Fase 5 fica marcado, já reescrito, porque falava do Node 22 quando o default já era o 24.

## Capabilities

### New Capabilities

(nenhuma)

### Modified Capabilities

- `dev-runtimes`: as versões fixadas passam a ser Node 26 e Python 3.15 ("Versões dos runtimes versionadas", "Runtimes instalados", "Falha dos runtimes não aborta"). Acrescenta-se um cenário para a mudança de versão numa máquina que já tinha as anteriores. Acrescenta-se também o requisito "Biblioteca do Node no Linux" (`libatomic1`).

## Impact

- **Ficheiros:**
  - `profile/mise.toml`;
  - `components/mise.sh` (`libatomic1` no `configure_mise`, e o `unconfigure_mise` passa a imprimi-lo);
  - `CLAUDE.md` (descrição do componente);
  - `tests/mise.sh` e `tests/macos.sh`;
  - `README.md` e `docs/ROADMAP.md`.
- **Instalador:** só o `components/mise.sh` muda. Não há mudanças em `bin/`, `lib/` nem no `catalog.txt`. O `configure_mise` já corre `mise install` em cada `install`/`update`.
- **Servidores com o perfil `dev`:** o primeiro `update` depois do push descarrega os novos runtimes, por isso precisa de rede. Se falhar, só avisa; esse comportamento já existe.
- **Servidores sem `sudo`:** num servidor slim sem `libatomic1`, o Node 26 não arranca até um administrador instalar o pacote. O instalador avisa e o resto continua.
- **Perguntas em aberto:** nenhuma. A dependência do `libatomic1` foi decidida pelo utilizador a 2026-12-15, depois de a implementação a descobrir. A disponibilidade do Python 3.15 pré-compilado foi verificada em 2026-12-15 (`mise ls-remote python` → 3.15.3; python-build-standalone 20261211 tem `x86_64-unknown-linux-gnu`).
