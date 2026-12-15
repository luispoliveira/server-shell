# Tasks

## 1. Docker no catálogo

- [x] 1.1 Testes em `tests/docker.sh` (novo, com `tests/helpers.sh`, imagem `server-shell:nosudo`):
  - como root, `install --with docker` deixa o comando `docker` e o estado com `component docker apt`;
  - `/etc/apt/sources.list.d` e `/etc/apt/keyrings` ficam iguais;
  - como `nosudo` (via `su`), o exit é 0, o docker aparece em `skipped:` com o motivo e não fica no estado;
  - com um `docker` falso no `PATH`, a origem é `present` e nenhum `apt-get install` corre;
  - o teste de formato do `tests/catalog.sh` aceita a linha.

  Confirmar que falham.
- [x] 1.2 Linha `docker` no `catalog.txt` (D1): `apt=docker.io`, `brew=-`, perfil `dev`; no `install_tool`, o motivo do docker sem brew no macOS pede o Docker Desktop, sem versão, URL nem sha256. Verificar com os testes de 1.1 nas três distros.

## 2. Compose v2

- [x] 2.1 Testes em `tests/docker.sh`:
  - em Ubuntu 24.04, `docker compose version` indica v2, o estado tem `package docker docker-compose-v2` e o pacote `docker-compose` não está instalado;
  - em Debian 13, o estado tem `package docker docker-compose` e `docker compose version` indica v2;
  - em Ubuntu 26.04, `docker-compose-v2`;
  - com o compose já funcional, nenhum pacote compose é instalado nem registado;
  - uma 2.ª corrida não chama `apt-get install` (um `apt-get` falso no `PATH` regista as chamadas) e o estado fica igual.

  Confirmar que falham.
- [x] 2.2 `components/docker.sh` com `configure_docker`, parte do CLI (`docker-cli` quando o `docker.io` não traz o comando, Debian 13) e do compose (D2), e o comentário das linhas de estado em `lib/common.sh` atualizado com `package` e `group`. Verificar com os testes de 2.1.

## 3. Grupo docker

- [x] 3.1 Testes em `tests/docker.sh`. O teste instala o `sudo` e cria um utilizador com `NOPASSWD`; o pty vem do `script`, como no `tests/selection.sh`:
  - resposta `y`: o utilizador fica no grupo, o estado tem `group docker <user>` e o output pede para voltar a entrar;
  - resposta Enter: fora do grupo e nada no estado;
  - `SERVER_SHELL_NO_TTY=1` e `--yes`: fora do grupo, com o output a incluir `usermod -aG docker <user>` e o aviso;
  - root, ou um utilizador já no grupo: sem pergunta e sem comando impresso.

  Confirmar que falham.
- [x] 3.2 Parte do grupo em `configure_docker` (D3), com as mesmas condições do `chsh` em `components/zsh.sh`. Verificar com os testes de 3.1.

## 4. Uninstall

- [x] 4.1 Testes em `tests/docker.sh`:
  - depois da instalação pelo apt, com o grupo, `uninstall docker` deixa os pacotes instalados;
  - o output inclui `apt-get remove` com `docker.io` e o pacote compose, e `gpasswd -d <user> docker`;
  - o estado deixa de ter `component docker`, `package docker` e `group docker`;
  - com a origem `present` e sem compose registado, não há `apt-get remove` para o docker;
  - o `uninstall` total também limpa as linhas `package` e `group`.

  Confirmar que falham.
- [x] 4.2 `unconfigure_docker` em `components/docker.sh` (D4). Verificar com os testes de 4.1.

## 5. macOS, CI e docs

- [x] 5.1 `tests/macos.sh`: `--with docker` não instala nada pelo brew: com o Docker Desktop no `PATH` a origem é `present` e o uninstall não imprime remoções; sem ele, é saltado com o motivo a pedir o Docker Desktop. Nunca pergunta pelo grupo. Verificar num Mac ou no job `macos`.
- [ ] 5.2 `.github/workflows/ci.yml`: passo `docker run --rm --entrypoint sh server-shell:nosudo /src/tests/docker.sh` na matriz. Verificar que o workflow corre verde.
- [x] 5.3 Docs:
  - `README.md`: o docker no perfil `dev`, os pacotes da distro (não o repo oficial), o compose, o grupo `docker` (pergunta, aviso, comando com `--yes`), o que o uninstall imprime, e o macOS com o Docker Desktop (o instalador não instala nada);
  - `CLAUDE.md`: `components/docker.sh`, as linhas de estado `package` e `group`, `tests/docker.sh` e o comando de validação;
  - `docs/ROADMAP.md`: o item do Docker marcado `[x]` com `_(change `docker`)_`, reescrito para "pacotes da distro (`docker.io` + compose v2), sem o repo oficial", e a linha da tabela de perfis atualizada.

  Verificar com a validação completa do `CLAUDE.md`.

## Workflow follow-up

- Antes de arquivar: se a change `dev-runtimes` ou `neovim` já tiver sido arquivada, juntar ao requisito "Perfis" deste delta o componente que ela acrescentou ao `dev`.
- Arquivar a change depois da revisão.
