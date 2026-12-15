# docker Specification

## Purpose

Define como o instalador põe o Docker numa máquina de desenvolvimento: só a partir dos pacotes da distro (no macOS, o do Docker Desktop já instalado), com o compose v2, o grupo `docker` só com consentimento explícito, e o que o uninstall deixa por fazer.

## Requirements

### Requirement: Docker dos pacotes do sistema
O docker SHALL ser uma entrada do catálogo de ferramentas (capability `tool-catalog`), sem release. Em Debian/Ubuntu com privilégios, SHALL vir do pacote apt `docker.io` da distro e, quando este não traz o comando `docker` (Debian 13), também do `docker-cli`, registado no estado. O instalador SHALL NOT acrescentar repositórios apt nem chaves GPG. Sem privilégios e sem o comando `docker`, o docker SHALL ser saltado.

#### Scenario: Debian 13 como root
- **WHEN** se corre `server-shell install --with docker` como root em Debian 13
- **THEN** o comando `docker` existe, o estado regista o docker com origem `apt` e o pacote `docker-cli`, e nenhum ficheiro novo aparece em `/etc/apt/sources.list.d` nem em `/etc/apt/keyrings`

#### Scenario: Sem privilégios
- **WHEN** um utilizador sem root nem `sudo`, numa máquina sem docker, corre `server-shell install --with docker`
- **THEN** o exit é 0, o output lista o docker como saltado com o motivo e o estado não tem a entrada `component` do docker

#### Scenario: Docker já instalado por um administrador
- **WHEN** o comando `docker` já existe e se corre `server-shell install --with docker`
- **THEN** o estado regista o docker com origem `present` e nenhum pacote do docker é instalado

### Requirement: Docker no macOS
No macOS o instalador SHALL NOT instalar nada para o docker: o docker do Docker Desktop no `PATH` conta como presente e, sem ele, o docker SHALL ser saltado com o motivo a pedir o Docker Desktop.

#### Scenario: macOS sem Docker Desktop
- **WHEN** se corre `server-shell install --with docker` no macOS sem o comando `docker`
- **THEN** o exit é 0, nada é instalado pelo Homebrew, o output lista o docker como saltado com o motivo a pedir o Docker Desktop e o estado não tem a entrada `component` do docker

#### Scenario: macOS com Docker Desktop
- **WHEN** o Docker Desktop já pôs o `docker` no `PATH` e se corre `server-shell install --with docker` no macOS
- **THEN** o estado regista o docker com origem `present`, sem pergunta nem comando sobre o grupo, e o `uninstall docker` não imprime comandos de remoção

### Requirement: Compose v2
Em Debian/Ubuntu com privilégios, quando `docker compose version` falha, o instalador SHALL instalar o plugin compose v2 da distro: o pacote `docker-compose-v2` quando existe, senão o `docker-compose` quando a sua versão é ≥ 2. SHALL NOT instalar o `docker-compose` v1. O pacote instalado SHALL ficar registado no estado. Sem pacote v2, SHALL avisar e continuar.

#### Scenario: Ubuntu 24.04
- **WHEN** se corre `server-shell install --with docker` como root em Ubuntu 24.04, onde o `docker-compose` do apt é a versão 1
- **THEN** `docker compose version` indica a versão 2 e o pacote `docker-compose` não fica instalado

#### Scenario: Debian 13
- **WHEN** se corre `server-shell install --with docker` como root em Debian 13
- **THEN** `docker compose version` indica a versão 2 e o estado regista o pacote `docker-compose`

#### Scenario: Compose já disponível
- **WHEN** `docker compose version` já funciona antes do `install`
- **THEN** nenhum pacote compose é instalado nem registado no estado

### Requirement: Grupo docker com consentimento
Para um utilizador que não é root e não pertence ao grupo `docker`, o instalador SHALL, num terminal e sem `--yes`, perguntar se o acrescenta ao grupo, avisando que isso dá acesso equivalente a root. Só com a resposta `y` SHALL acrescentá-lo, registar a adição no estado e dizer que é preciso voltar a entrar na sessão. Sem terminal ou com `--yes`, SHALL NOT acrescentá-lo e SHALL imprimir o comando.

#### Scenario: Resposta y num terminal
- **WHEN** um utilizador com `sudo`, fora do grupo `docker`, instala o docker num terminal e responde `y`
- **THEN** o utilizador fica no grupo `docker`, o estado regista a adição e o output diz que é preciso voltar a entrar na sessão

#### Scenario: Resposta vazia
- **WHEN** o mesmo utilizador responde com Enter
- **THEN** o utilizador não fica no grupo e o estado não regista a adição

#### Scenario: Sem terminal ou com --yes
- **WHEN** o docker é instalado sem terminal, ou com `--yes`, por um utilizador fora do grupo
- **THEN** o utilizador não fica no grupo e o output inclui o comando `usermod` que o acrescenta e o aviso de que equivale a root

#### Scenario: Root ou já no grupo
- **WHEN** o docker é instalado como root, ou por um utilizador que já está no grupo `docker`
- **THEN** não há pergunta nem comando impresso sobre o grupo

### Requirement: Uninstall do docker
O `uninstall docker` SHALL imprimir, sem os correr, o comando que remove os pacotes que o instalador instalou (o `docker.io`, o `docker-cli` e o compose registados) e, se o estado regista a adição ao grupo, o comando que tira o utilizador do grupo `docker`. SHALL tirar do estado o docker, o pacote compose e a adição ao grupo.

#### Scenario: Uninstall depois da instalação pelo apt
- **WHEN** o docker e o `docker-compose-v2` foram instalados pelo apt, o utilizador foi acrescentado ao grupo e se corre `server-shell uninstall docker`
- **THEN** os pacotes continuam instalados, o output inclui `apt-get remove` com `docker.io` e `docker-compose-v2` e o comando `gpasswd -d` com o utilizador e `docker`, e o estado deixa de ter as três entradas

#### Scenario: Docker que já existia
- **WHEN** o estado regista o docker com origem `present`, sem pacote compose registado, e se corre `server-shell uninstall docker`
- **THEN** o output não inclui nenhum comando para remover pacotes do docker e o estado deixa de ter o docker

### Requirement: Segunda corrida do docker
Uma 2.ª corrida do `install` ou um `update` com o docker instalado SHALL NOT instalar pacotes de novo nem duplicar entradas no estado.

#### Scenario: Segunda corrida como root
- **WHEN** o `install --with docker` corre duas vezes como root
- **THEN** a 2.ª corrida não chama o `apt-get install` para o docker nem para o compose, e o estado fica igual
