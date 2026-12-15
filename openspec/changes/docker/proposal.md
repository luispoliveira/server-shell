## Why

O roadmap pede o Docker no perfil `dev` (Fase 4). Hoje o instalador só traz o lazydocker, que precisa de um Docker que alguém instalou à parte.

Na exploração, o utilizador decidiu usar **só os pacotes da distro**, sem o repo oficial `download.docker.com`. Isso evita chaves GPG de terceiros e um mecanismo novo de repositórios apt. As versões da distro chegam: Docker 26.1 no Debian 13 e 29.1 no Ubuntu 24.04/26.04, com compose v2 em todas.

Esta é uma das três changes da Fase 4 (`dev-runtimes`, `docker` e `neovim`).

## What Changes

- **Docker no catálogo:** uma linha nova, com o pacote apt `docker.io` e sem brew: no macOS o utilizador usa o Docker Desktop, que conta como `present`; sem ele, o docker é saltado com o motivo a pedir o Docker Desktop. Não tem release estática, por isso, sem privilégios, é saltado e listado como as outras ferramentas sem release. No Debian 13 o `docker.io` é só o daemon, por isso o instalador acrescenta o `docker-cli` quando falta o comando `docker` e regista-o no estado (descoberto na implementação). Pertence ao perfil `dev`.
- **Compose v2:** com privilégios em Debian/Ubuntu, quando `docker compose version` não funciona, o instalador instala o plugin compose da distro. É o `docker-compose-v2` onde existe (Ubuntu); se não existir, é o `docker-compose` quando é a versão 2 (Debian 13). Nunca instala o `docker-compose` v1 (python) do Ubuntu 24.04. O pacote instalado fica registado no estado.
- **Grupo `docker`:** para um utilizador que não é root e não está no grupo:
  - num terminal, o instalador pergunta se o acrescenta ao grupo, com o aviso de que isso dá acesso equivalente a root;
  - sem terminal ou com `--yes`, não o acrescenta e imprime o comando;
  - root não precisa do grupo.

  A adição fica registada no estado.
- **Uninstall do docker:**
  - imprime o comando `apt-get remove` com o `docker.io`, o `docker-cli` (Debian 13) e o pacote compose registados, sem o correr, como faz para os outros pacotes apt;
  - se o instalador acrescentou o utilizador ao grupo, imprime também o comando para o tirar do grupo, sem o correr.
- **Serviço:** o instalador não arranca, não para e não configura o `dockerd`; o pacote da distro trata disso.
- **README, CLAUDE.md e roadmap:** o item do Docker fica marcado, com a fonte corrigida (distro, não o repo oficial).

## Capabilities

### New Capabilities

- `docker`: o Docker como componente: origem (distro; Docker Desktop no macOS), o compose v2, o grupo `docker` com aviso e o que o uninstall imprime.

### Modified Capabilities

- `component-selection`: o perfil `dev` passa a ter o docker (requisito "Perfis").

## Open Questions

Nenhuma. As decisões de explore foram estas:
- só pacotes da distro;
- sem repo oficial nem `apt_repo`;
- grupo `docker` com o padrão do `chsh`: pergunta num terminal; sem terminal ou com `--yes`, imprime o comando.

No macOS o instalador não instala nada (decisão depois do explore): o Docker Desktop traz o CLI e o compose, e um `docker` do brew colidiria com ele.

## Impact

- **Código novo:** `components/docker.sh` (`configure_docker`/`unconfigure_docker`).
- **Código alterado:** `catalog.txt` (linha do docker).
- **Testes:**
  - novo `tests/docker.sh`, com origem, compose por distro, nunca o v1, grupo com e sem terminal, sem privilégios, uninstall e 2.ª corrida;
  - alterado `tests/macos.sh`, para cobrir o `--with docker` (só o CLI).
- **CI:** um passo novo para o `tests/docker.sh` na matriz. Não corre o `dockerd`: só o cliente (`docker --version`, `docker compose version`).
- **Docs:** `README.md`, `CLAUDE.md` e `docs/ROADMAP.md`.
- **Dependências:** nenhuma nova no instalador.
