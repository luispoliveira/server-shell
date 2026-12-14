# Tasks

## 1. Deteção do macOS, root e Homebrew

- [x] 1.1 Em `tests/bootstrap.sh`, trocar os cenários "macOS não suportado" (stub de `uname` → Darwin) por: como root → exit ≠ 0, a mensagem pede um utilizador não-root, HOME vazia; como `nosudo` sem brew → exit ≠ 0, a mensagem nomeia o Homebrew, HOME vazia; `ID=alpine` num `/etc/os-release` falso → exit ≠ 0 e a mensagem nomeia `alpine`. Verificar que os novos cenários falham
- [x] 1.2 Implementar no `detect_os` (`lib/common.sh`) o ramo macOS (D1, D2): recusa como root, procura do brew (`PATH`, `/opt/homebrew/bin`, `/usr/local/bin`) com a pasta acrescentada ao `PATH`, `die` com o comando de instalação do Homebrew, `OS_ID=macos`; verificar que os testes de 1.1 passam nas três distros

## 2. Componentes zsh e starship

- [x] 2.1 Escrever o `tests/macos.sh` (D5): HOME descartável, repo git temporário a partir da working tree, instalação sem terminal; verificar o antidote, o bundle, o starship do brew (`brew list starship`, nada em `~/.local/bin`), os symlinks, as linhas `component` no estado, o `zsh -i -c exit` sem stderr e a 2.ª corrida igual. Correr num Mac e verificar que falha
- [x] 2.2 Acrescentar `login_shell` a `lib/common.sh` (`dscl` no macOS, `getent` em Linux) e usá-la no `install_zsh`, que no macOS não instala nada (D3); verificar que o `tests/bootstrap.sh` (cenários do `chsh`) continua a passar nas três distros
- [x] 2.3 Acrescentar o ramo `macos) brew install starship` ao `install_starship` (D4); verificar que o `tests/macos.sh` passa num Mac

## 3. Homebrew no PATH do perfil

- [x] 3.1 Escrever em `tests/profile.sh` o cenário "Homebrew fora do PATH" com um stub `/opt/homebrew/bin/brew` (D5): o marcador do `shellenv` fica carregado e `~/.local/bin` fica antes de `/opt/homebrew/bin`; verificar que falha
- [x] 3.2 Acrescentar ao `profile/.zshrc` a procura do brew com `eval "$(<brew> shellenv)"` antes do `export PATH` (D2); verificar que o `tests/profile.sh` passa e que o arranque offline sem stderr continua a passar

## 4. CI e documentação

- [x] 4.1 Acrescentar ao `.github/workflows/ci.yml` o job `macos` (`macos-latest`, `needs: lint`) que corre o `tests/macos.sh`; verificar com o `shellcheck` e confirmar o job verde no 1.º push
- [x] 4.2 Atualizar o `README.md` (macOS nos sistemas suportados, Homebrew obrigatório, sem root, zsh do sistema, starship pelo brew, `brew shellenv` no `.zshrc`) e o `CLAUDE.md` (Estrutura: `tests/macos.sh`; Regras: o macOS deixa de ser "Fase 2"; Validação: como correr o `tests/macos.sh` num Mac); verificar que os comandos documentados correm como estão escritos
- [x] 4.3 Atualizar o `docs/ROADMAP.md` (marcar "Adicionar o macOS ao CI" com `_(change \`macos\`)_`) e correr toda a secção "Validação" do `CLAUDE.md` nas três distros, mais o `tests/macos.sh` num Mac

## Workflow follow-up

- Arquivar a change depois da revisão e do job macOS verde no CI.
- Seguir para a change `cli-catalog`.
