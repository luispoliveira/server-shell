# shell-installer Specification

## Purpose

Define o que o instalador do server-shell faz numa máquina Debian/Ubuntu: o bootstrap a partir de `curl`, a origem do código, os pré-requisitos, os privilégios, os componentes zsh/antidote/starship, os backups, o estado e o comportamento numa 2.ª corrida.

## Requirements

### Requirement: Bootstrap atómico
O `tools/install.sh` SHALL ser POSIX `sh`, correr com `set -eu` e ter toda a lógica dentro de funções, com a chamada a `main` na última linha. Um download incompleto do script SHALL NOT executar nenhuma ação.

#### Scenario: Download truncado
- **WHEN** o `tools/install.sh` é executado sem a última linha (como num `curl` interrompido)
- **THEN** o script termina sem clonar, instalar ou alterar nenhum ficheiro

### Requirement: Pré-requisitos do bootstrap
Antes de qualquer alteração, o bootstrap SHALL verificar que `git` e `curl` existem. Se faltar algum, SHALL terminar com exit ≠ 0 e uma mensagem que nomeia o comando em falta.

#### Scenario: Falta o git
- **WHEN** o bootstrap corre numa máquina sem `git`
- **THEN** termina com exit ≠ 0, a mensagem nomeia `git` e nenhum ficheiro é alterado

### Requirement: Origem do código
O bootstrap SHALL clonar o repositório indicado por `SERVER_SHELL_REPO` (URL git ou caminho local; por defeito o fork no GitHub) para `~/.local/share/server-shell` e correr `bin/server-shell install` a partir desse clone, passando-lhe todos os argumentos que recebeu. Se o clone já existir, SHALL fazer `git pull --ff-only` em vez de clonar.

#### Scenario: Primeira execução
- **WHEN** o bootstrap corre sem `~/.local/share/server-shell`
- **THEN** o repositório de `SERVER_SHELL_REPO` é clonado para esse caminho e o `install` corre a partir dele

#### Scenario: Clone existente
- **WHEN** o bootstrap corre com `~/.local/share/server-shell` já clonado e sem alterações locais
- **THEN** faz `git pull --ff-only`, não volta a clonar e corre o `install`

#### Scenario: Clone com alterações locais
- **WHEN** o `git pull --ff-only` falha (ex. alterações locais ou histórico divergente)
- **THEN** o bootstrap termina com exit ≠ 0 e uma mensagem com o caminho do clone, sem correr o `install`

#### Scenario: Argumentos via curl | sh
- **WHEN** o bootstrap corre como `sh -s -- --without starship` com o script no stdin
- **THEN** o `install` recebe `--without starship` e o starship não é instalado

### Requirement: CLI de instalação
O `bin/server-shell` SHALL aceitar o subcomando `install`, com as opções de seleção da capability `component-selection`. Qualquer outro subcomando, ou nenhum, SHALL mostrar o uso e terminar com exit ≠ 0.

#### Scenario: Subcomando desconhecido
- **WHEN** se corre `bin/server-shell update`
- **THEN** o uso é mostrado e o exit é ≠ 0, sem alterar nada

### Requirement: Sistemas suportados
O instalador SHALL suportar Debian e Ubuntu. No macOS, SHALL terminar com exit ≠ 0 e a mensagem de que o macOS chega na Fase 2. Noutro sistema, SHALL terminar com exit ≠ 0 e o nome do sistema detetado.

#### Scenario: macOS
- **WHEN** o `install` corre em macOS
- **THEN** termina com exit ≠ 0 antes de alterar ficheiros, com uma mensagem a dizer que o macOS ainda não é suportado

### Requirement: Privilégios
O instalador SHALL usar o gestor de pacotes diretamente quando corre como root, e com `sudo` quando não é root e o `sudo` existe. Sem root e sem `sudo`, SHALL NOT instalar pacotes do sistema.

#### Scenario: Utilizador sem sudo
- **WHEN** o `install` corre como utilizador não-root numa máquina sem `sudo`
- **THEN** nenhum comando do gestor de pacotes é executado

### Requirement: Componente zsh
O instalador SHALL instalar o `zsh` pelo gestor de pacotes quando falta e há privilégios. Se o `zsh` falta e não há privilégios, SHALL terminar com exit ≠ 0 e uma mensagem que diz como instalar o zsh.

#### Scenario: zsh em falta como root
- **WHEN** o `install` corre como root numa imagem sem `zsh`
- **THEN** o `zsh` fica instalado

#### Scenario: zsh em falta sem privilégios
- **WHEN** o `install` corre sem root, sem `sudo` e sem `zsh`
- **THEN** termina com exit ≠ 0 e a mensagem indica que o zsh tem de ser instalado por um administrador

### Requirement: Shell por defeito
Quando o shell de login não é o zsh, o instalador SHALL perguntar via `/dev/tty` se o deve mudar, e só com resposta afirmativa corre `chsh`. Sem TTY, ou com `--yes`/`SERVER_SHELL_YES=1`, SHALL NOT correr `chsh` e SHALL imprimir o comando para o fazer à mão.

#### Scenario: Sem TTY
- **WHEN** o `install` corre sem terminal (CI, `docker build`, cloud-init) e o shell de login não é o zsh
- **THEN** o `chsh` não corre e o output inclui o comando `chsh -s <caminho do zsh>`

#### Scenario: Já é zsh
- **WHEN** o shell de login já é o zsh
- **THEN** o instalador não pergunta nem corre `chsh`

#### Scenario: --yes num terminal
- **WHEN** o `install` corre num terminal com `--yes` e o shell de login não é o zsh
- **THEN** não há pergunta, o `chsh` não corre e o output inclui o comando `chsh -s <caminho do zsh>`

### Requirement: Componente antidote
O instalador SHALL clonar o antidote numa versão fixada e gerar o bundle estático dos plugins durante a instalação, de modo que o arranque do zsh não descarregue nada.

#### Scenario: Arranque sem rede
- **WHEN** a instalação terminou e o zsh interativo arranca sem acesso à rede
- **THEN** os plugins carregam sem erros e sem tentativas de clone

### Requirement: Componente starship
O instalador SHALL instalar o starship pelo gestor de pacotes quando o pacote existe e há privilégios. Caso contrário, SHALL descarregar a release do GitHub numa versão fixada, verificar o sha256 e instalá-la em `~/.local/bin`. Nunca SHALL executar um script remoto.

#### Scenario: Ubuntu 24.04 como root
- **WHEN** o `install` corre como root em Ubuntu 24.04, onde o apt não tem `starship`
- **THEN** o starship da release fixada fica em `~/.local/bin/starship`

#### Scenario: Checksum errado
- **WHEN** o sha256 do tarball descarregado não corresponde ao fixado
- **THEN** o instalador termina com exit ≠ 0 e nenhum binário do starship é instalado

### Requirement: Configuração por symlink com backup
O instalador SHALL ligar `~/.zshrc` a `profile/.zshrc` do clone, por symlink, em todas as corridas, e `~/.config/starship.toml` a `profile/starship.toml` quando o starship está na seleção. Um ficheiro anterior que não seja já esse symlink SHALL ser movido para um backup com timestamp antes de o symlink ser criado.

#### Scenario: .zshrc existente
- **WHEN** o `~/.zshrc` é um ficheiro normal
- **THEN** o seu conteúdo fica num backup `~/.zshrc-<timestamp>` e o `~/.zshrc` passa a ser o symlink

#### Scenario: Symlink já correto
- **WHEN** o `~/.zshrc` já é o symlink para o clone
- **THEN** não é criado nenhum backup

#### Scenario: starship excluído
- **WHEN** o `install` corre com `--without starship` numa máquina com um `~/.config/starship.toml` próprio
- **THEN** esse ficheiro fica intocado e não é criado nenhum backup dele

### Requirement: Ficheiro de estado
O instalador SHALL registar em `~/.local/state/server-shell/` cada backup feito (original e destino), cada symlink criado e cada componente instalado com sucesso, base incluídos (`component<TAB><nome>`). Uma entrada que já exista SHALL NOT ser duplicada.

#### Scenario: Registo de backup
- **WHEN** o `install` faz backup do `~/.zshrc`
- **THEN** o ficheiro de estado tem uma entrada com o caminho original e o caminho do backup

#### Scenario: Registo de componentes
- **WHEN** o `install` corre com o perfil `minimal`
- **THEN** o ficheiro de estado tem uma entrada `component` para `zsh`, `antidote` e `starship`

#### Scenario: Componente excluído
- **WHEN** o `install` corre com `--without starship` numa máquina sem starship
- **THEN** o ficheiro de estado não tem a entrada `component` do `starship`

### Requirement: Ficheiros do utilizador intocados
O instalador SHALL NOT criar, alterar ou apagar `~/.env`, `~/.zshrc.local` nem `~/.oh-my-zsh`.

#### Scenario: oh-my-zsh de uma instalação antiga
- **WHEN** o `install` corre numa máquina com `~/.oh-my-zsh` de uma versão anterior do instalador
- **THEN** o `~/.oh-my-zsh` fica exatamente como estava

### Requirement: Segunda corrida
Uma 2.ª corrida do bootstrap sobre uma instalação completa SHALL terminar com exit 0 sem criar backups, sem alterar o ficheiro de estado e sem alterar os symlinks.

#### Scenario: Reinstalação
- **WHEN** o bootstrap corre duas vezes seguidas
- **THEN** depois da 2.ª corrida não há backups novos, e o ficheiro de estado e os symlinks são iguais aos da 1.ª
