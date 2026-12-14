# Tasks

## 1. Metadados e estado dos componentes

- [x] 1.1 Escrever em `tests/selection.sh` (novo, mesmo estilo `check`/`ok`/`nok` de `tests/bootstrap.sh`) os testes de estado: o perfil `minimal` regista `component` para `zsh`, `antidote` e `starship`; uma 2.ª corrida não duplica linhas. Verificar que falham contra o código atual
- [x] 1.2 Acrescentar `PROFILES`/`DESCRIPTION` ao cabeçalho de `components/*.sh` (D2) e registar `component\t<nome>` depois de cada `install_<nome>` bem-sucedido (D5); verificar que os testes de 1.1 passam e que `tests/idempotence.sh` continua a passar
- [x] 1.3 Ligar `tests/selection.sh` ao `.github/workflows/ci.yml` e à secção "Validação" do `CLAUDE.md`; verificar que o `shellcheck -s sh -x` passa

## 2. Flags, env vars e validação

- [x] 2.1 Escrever em `tests/selection.sh` os cenários das specs `component-selection` (Componentes base, Perfis, Seleção por flags, Seleção por env vars, Escolha do modo sem terminal, Corridas só acrescentam com `--without`) e `shell-installer` (Componente excluído, starship excluído com `starship.toml` próprio, `--yes` imprime o `chsh`); verificar que falham
- [x] 2.2 Implementar em `bin/server-shell` o parse de `--profile`/`--with`/`--without`/`--yes`, as env vars com a flag a ganhar, a validação antes de instalar e a seleção final base + seleção + já instalados (D3); o `starship.toml` só é ligado quando o starship está na seleção; verificar que os testes de 2.1 passam
- [x] 2.3 Fazer o `install_zsh` tratar `SERVER_SHELL_YES=1` como "sem TTY" (D6); verificar o cenário `--yes num terminal` com `script`
- [x] 2.4 Atualizar o `usage` de `bin/server-shell` com as opções; verificar o cenário "Opção desconhecida"

## 3. Bootstrap

- [x] 3.1 Escrever em `tests/bootstrap.sh` o cenário "Argumentos via curl | sh" (`sh -s -- --without starship < tools/install.sh`); verificar que falha
- [x] 3.2 Fazer o `tools/install.sh` passar `"$@"` ao `bin/server-shell install`; verificar que 3.1 passa e que o cenário "Download truncado" continua a passar

## 4. Menu interativo

- [x] 4.1 Escrever em `tests/selection.sh`, com `script -qec` (D7), os cenários do menu: Enter + `1` + linha vazia não instala o starship; perfil `9` repete a pergunta; número `7` dá aviso; EOF termina com exit ≠ 0 sem instalar; starship já instalado aparece `(installed)` e não se desmarca; terminal com `--profile server` não mostra o menu; verificar que falham
- [x] 4.2 Implementar o menu em dois passos em POSIX `sh` via `/dev/tty` (D4, D5); verificar que os testes de 4.1 passam em Debian 13, Ubuntu 24.04 e Ubuntu 26.04

## 5. Documentação e integração

- [x] 5.1 Atualizar o `README.md`: flags, env vars, menu, perfis, componentes base e a regra "só acrescenta" (com `curl … | sh -s -- --profile server` e o exemplo de Dockerfile com `SERVER_SHELL_PROFILE`); verificar que os comandos documentados correm como estão escritos no container
- [x] 5.2 Atualizar o `CLAUDE.md` (Estrutura: `tests/selection.sh`, metadados `PROFILES`/`DESCRIPTION`) e o `docs/ROADMAP.md` (marcar flags e menu com `_(change \`component-selection\`)_`; o `DEPENDS` passa para a change `cli-catalog`)
- [x] 5.3 Correr toda a secção "Validação" do `CLAUDE.md` (sintaxe, shellcheck, `zsh -n`, builds `test`/`nosudo`, `idempotence`, `bootstrap`, `profile`, `selection`, arranque offline) e verificar que passa nas três distros

## Workflow follow-up

- Arquivar a change depois da revisão.
- Seguir para a change `macos`.
