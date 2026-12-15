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
As versões dos runtimes SHALL estar no ficheiro `profile/mise.toml` do repositório, com o Node fixado na major `26` e o Python na minor `3.15`. Quando o mise fica instalado, o instalador SHALL ligar `~/.config/mise/config.toml` a esse ficheiro por symlink, com backup de um ficheiro anterior que não seja já esse symlink.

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
Depois de instalar o mise e ligar a sua config, o instalador SHALL instalar as versões de `profile/mise.toml`, de modo que um zsh interativo novo tenha o `node` da major 26 e o `python` da minor 3.15 no `PATH`. As versões anteriores que o mise já tinha instalado SHALL ficar em `~/.local/share/mise`, sem estarem ativas.

#### Scenario: Runtimes disponíveis
- **WHEN** um zsh interativo arranca depois de `server-shell install --with mise` em Debian 13, Ubuntu 24.04 e Ubuntu 26.04
- **THEN** `node --version` começa por `v26.` e `python --version` indica `3.15.`

#### Scenario: Máquina com os runtimes anteriores
- **WHEN** o mise tem o Node 24 e o Python 3.14 instalados e se corre `server-shell update` com rede, com o `profile/mise.toml` novo
- **THEN** no zsh interativo `node --version` começa por `v26.` e `python --version` indica `3.15.`, e o Node 24 continua em `~/.local/share/mise/installs`

### Requirement: Falha dos runtimes não aborta
Se a instalação dos runtimes falhar, o instalador SHALL avisar com o motivo, manter o mise instalado e registado no estado, e continuar com os outros componentes. O exit SHALL ser 0 por esta falha. Uma corrida seguinte de `install` ou de `update` SHALL voltar a tentar instalar os runtimes.

#### Scenario: Sem rede para os runtimes
- **WHEN** o mise já está em `~/.local/bin` e o `install` corre sem acesso à rede
- **THEN** o exit é 0, o output tem um aviso sobre os runtimes do mise e o estado continua a ter o mise

#### Scenario: Nova tentativa no update
- **WHEN** os runtimes falharam numa corrida anterior e se corre `server-shell update` com rede
- **THEN** no fim, `node --version` no zsh interativo começa por `v26.`

### Requirement: Uninstall do mise preserva os runtimes
O `uninstall mise` SHALL remover o que o instalador criou para o mise (o binário da release e o symlink da config, repondo o backup) e SHALL NOT apagar `~/.local/share/mise`. SHALL imprimir esse caminho, dizendo que contém os runtimes e pode ser apagado à mão.

#### Scenario: Uninstall do mise
- **WHEN** o mise foi instalado da release com os runtimes e se corre `server-shell uninstall mise`
- **THEN** o `~/.local/bin/mise` e o symlink `~/.config/mise/config.toml` deixam de existir, o `~/.local/share/mise` continua a existir e o output inclui o caminho `~/.local/share/mise`

#### Scenario: Config anterior reposta
- **WHEN** o mise foi instalado numa máquina com um `~/.config/mise/config.toml` próprio e se corre `server-shell uninstall mise`
- **THEN** o `~/.config/mise/config.toml` volta a ser o ficheiro original do utilizador

### Requirement: Biblioteca do Node no Linux
Em Debian/Ubuntu, antes de instalar os runtimes, o instalador SHALL garantir o pacote `libatomic1`, de que o Node 26 pré-compilado precisa. Se faltar, com privilégios SHALL instalá-lo pelo apt e registá-lo no estado como pacote extra do mise. Sem privilégios SHALL avisar e imprimir o comando de instalação para um administrador, e continuar. No macOS SHALL NOT fazer nada.

#### Scenario: Imagem slim com root
- **WHEN** `server-shell install --with mise` corre como root num `debian:13-slim` sem `libatomic1`
- **THEN** o `libatomic1` fica instalado, o estado tem a linha `package mise libatomic1` e `node --version` no zsh interativo começa por `v26.`

#### Scenario: Já presente
- **WHEN** o `libatomic1` já está instalado antes do `install --with mise`
- **THEN** o estado não tem nenhuma linha `package mise`

#### Scenario: Sem privilégios
- **WHEN** um utilizador sem `sudo` corre `install --with mise` numa máquina sem `libatomic1`
- **THEN** o exit é 0, o output tem um aviso com `apt-get install libatomic1` e o mise fica instalado e registado no estado

#### Scenario: Uninstall
- **WHEN** se corre `server-shell uninstall mise` depois de o instalador ter instalado o `libatomic1`
- **THEN** o pacote continua instalado, o output tem `apt-get remove` com `libatomic1`, e o estado deixa de ter a linha `package mise libatomic1`
