# dev-runtimes Specification

## Purpose

Define como o instalador põe runtimes de desenvolvimento (Node e Python) através do mise: de onde vem o mise, onde ficam as versões, como os runtimes são instalados e o que o uninstall remove ou deixa.

## Requirements

### Requirement: mise como ferramenta do catálogo
O mise SHALL ser uma entrada do catálogo de ferramentas (capability `tool-catalog`). No macOS SHALL vir do Homebrew. Em Debian/Ubuntu SHALL vir da release fixada, com o sha256 verificado, em `~/.local/bin`, com ou sem privilégios, e SHALL NOT usar o apt nem acrescentar repositórios apt.

#### Scenario: Debian 13 como root
- **WHEN** se corre `server-shell install --with mise` como root em Debian 13
- **THEN** o `~/.local/bin/mise` existe, o estado regista o mise com origem `release` e a versão fixada, e nenhum ficheiro novo aparece em `/etc/apt/sources.list.d`

#### Scenario: Sem privilégios
- **WHEN** um utilizador sem root nem `sudo` corre `server-shell install --with mise`
- **THEN** o mise fica em `~/.local/bin` e nenhum comando do apt corre

### Requirement: Versões dos runtimes versionadas
As versões dos runtimes SHALL estar no ficheiro `profile/mise.toml` do repositório, com o Node fixado na major `24` e o Python na minor `3.14`. Quando o mise fica instalado, o instalador SHALL ligar `~/.config/mise/config.toml` a esse ficheiro por symlink, com backup de um ficheiro anterior que não seja já esse symlink.

#### Scenario: Config ligada
- **WHEN** o mise é instalado numa máquina sem `~/.config/mise/config.toml`
- **THEN** o `~/.config/mise/config.toml` é um symlink para `profile/mise.toml` do clone

#### Scenario: Config anterior do utilizador
- **WHEN** o mise é instalado numa máquina com um `~/.config/mise/config.toml` próprio
- **THEN** esse ficheiro fica num backup com timestamp, registado no estado, e o `~/.config/mise/config.toml` passa a ser o symlink

#### Scenario: Segunda corrida
- **WHEN** o `install` corre uma 2.ª vez com o mise instalado
- **THEN** não é criado nenhum backup novo da config do mise

### Requirement: Runtimes instalados
Depois de instalar o mise e ligar a sua config, o instalador SHALL instalar as versões de `profile/mise.toml`, de modo que um zsh interativo novo tenha o `node` da major 24 e o `python` da minor 3.14 no `PATH`.

#### Scenario: Runtimes disponíveis
- **WHEN** um zsh interativo arranca depois de `server-shell install --with mise` em Debian 13, Ubuntu 24.04 e Ubuntu 26.04
- **THEN** `node --version` começa por `v24.` e `python --version` indica `3.14.`

### Requirement: Falha dos runtimes não aborta
Se a instalação dos runtimes falhar, o instalador SHALL avisar com o motivo, manter o mise instalado e registado no estado, e continuar com os outros componentes. O exit SHALL ser 0 por esta falha. Uma corrida seguinte de `install` ou de `update` SHALL voltar a tentar instalar os runtimes.

#### Scenario: Sem rede para os runtimes
- **WHEN** o mise já está em `~/.local/bin` e o `install` corre sem acesso à rede
- **THEN** o exit é 0, o output tem um aviso sobre os runtimes do mise e o estado continua a ter o mise

#### Scenario: Nova tentativa no update
- **WHEN** os runtimes falharam numa corrida anterior e se corre `server-shell update` com rede
- **THEN** no fim, `node --version` no zsh interativo começa por `v24.`

### Requirement: Uninstall do mise preserva os runtimes
O `uninstall mise` SHALL remover o que o instalador criou para o mise (o binário da release e o symlink da config, repondo o backup) e SHALL NOT apagar `~/.local/share/mise`. SHALL imprimir esse caminho, dizendo que contém os runtimes e pode ser apagado à mão.

#### Scenario: Uninstall do mise
- **WHEN** o mise foi instalado da release com os runtimes e se corre `server-shell uninstall mise`
- **THEN** o `~/.local/bin/mise` e o symlink `~/.config/mise/config.toml` deixam de existir, o `~/.local/share/mise` continua a existir e o output inclui o caminho `~/.local/share/mise`

#### Scenario: Config anterior reposta
- **WHEN** o mise foi instalado numa máquina com um `~/.config/mise/config.toml` próprio e se corre `server-shell uninstall mise`
- **THEN** o `~/.config/mise/config.toml` volta a ser o ficheiro original do utilizador
