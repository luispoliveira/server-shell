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
O `bin/server-shell` SHALL aceitar o subcomando `install`, com as opções de seleção da capability `component-selection`, e os subcomandos da capability `lifecycle`. Qualquer outro subcomando, ou nenhum, SHALL mostrar o uso e terminar com exit ≠ 0.

#### Scenario: Subcomando desconhecido
- **WHEN** se corre `bin/server-shell foo`
- **THEN** o uso é mostrado e o exit é ≠ 0, sem alterar nada

### Requirement: Sistemas suportados
O instalador SHALL suportar Debian, Ubuntu e macOS. Noutro sistema, SHALL terminar com exit ≠ 0 e o nome do sistema detetado.

#### Scenario: macOS
- **WHEN** o `install` corre em macOS com Homebrew, como utilizador normal
- **THEN** a instalação prossegue e termina com exit 0

#### Scenario: Sistema não suportado
- **WHEN** o `install` corre num sistema cujo `/etc/os-release` tem `ID=alpine`
- **THEN** termina com exit ≠ 0 antes de alterar ficheiros, e a mensagem nomeia `alpine`

### Requirement: Privilégios
Em Debian/Ubuntu, o instalador SHALL usar o gestor de pacotes diretamente quando corre como root, e com `sudo` quando não é root e o `sudo` existe. Sem root e sem `sudo`, SHALL NOT instalar pacotes do sistema. No macOS, SHALL usar o Homebrew como o utilizador atual, nunca com `sudo`.

#### Scenario: Utilizador sem sudo
- **WHEN** o `install` corre como utilizador não-root numa máquina Debian/Ubuntu sem `sudo`
- **THEN** nenhum comando do gestor de pacotes é executado

### Requirement: Componente zsh
Em Debian/Ubuntu, o instalador SHALL instalar o `zsh` pelo gestor de pacotes quando falta e há privilégios. Se o `zsh` falta e não há privilégios, SHALL terminar com exit ≠ 0 e uma mensagem que diz como instalar o zsh. No macOS, SHALL usar o zsh do sistema e não instalar nenhum zsh.

#### Scenario: zsh em falta como root
- **WHEN** o `install` corre como root numa imagem sem `zsh`
- **THEN** o `zsh` fica instalado

#### Scenario: zsh em falta sem privilégios
- **WHEN** o `install` corre sem root, sem `sudo` e sem `zsh`
- **THEN** termina com exit ≠ 0 e a mensagem indica que o zsh tem de ser instalado por um administrador

#### Scenario: zsh no macOS
- **WHEN** o `install` corre em macOS
- **THEN** nenhum zsh é instalado pelo Homebrew e o shell de login proposto ao `chsh` é o `/bin/zsh`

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
O starship SHALL ser uma entrada do catálogo (capability `tool-catalog`) e seguir as suas regras: apt quando há privilégios e o pacote chega à versão mínima, senão a release fixada com sha256 em `~/.local/bin`, e Homebrew no macOS. Nunca SHALL executar um script remoto.

#### Scenario: Ubuntu 24.04 como root
- **WHEN** o `install` corre como root em Ubuntu 24.04, onde o apt não tem `starship`
- **THEN** o starship da release fixada fica em `~/.local/bin/starship`

#### Scenario: Checksum errado
- **WHEN** o sha256 do tarball descarregado não corresponde ao fixado
- **THEN** nenhum binário do starship é instalado, o starship é listado como saltado e o `~/.config/starship.toml` não é ligado

#### Scenario: starship no macOS
- **WHEN** o `install` corre em macOS sem starship
- **THEN** o starship fica instalado pelo Homebrew e nada é escrito em `~/.local/bin`

### Requirement: Configuração por symlink com backup
O instalador SHALL ligar `~/.zshrc` a `profile/.zshrc` do clone, por symlink, em todas as corridas. SHALL ligar `~/.config/starship.toml` a `profile/starship.toml` quando o starship fica instalado, e `~/.tmux.conf` a `profile/tmux.conf` quando o tmux fica instalado. Um ficheiro anterior que não seja já esse symlink SHALL ser movido para um backup com timestamp antes de o symlink ser criado.

#### Scenario: .zshrc existente
- **WHEN** o `~/.zshrc` é um ficheiro normal
- **THEN** o seu conteúdo fica num backup `~/.zshrc-<timestamp>` e o `~/.zshrc` passa a ser o symlink

#### Scenario: Symlink já correto
- **WHEN** o `~/.zshrc` já é o symlink para o clone
- **THEN** não é criado nenhum backup

#### Scenario: starship excluído
- **WHEN** o `install` corre com `--without starship` numa máquina com um `~/.config/starship.toml` próprio
- **THEN** esse ficheiro fica intocado e não é criado nenhum backup dele

#### Scenario: tmux.conf existente
- **WHEN** o tmux é instalado numa máquina com um `~/.tmux.conf` próprio
- **THEN** esse ficheiro fica num backup `~/.tmux.conf-<timestamp>` e o `~/.tmux.conf` passa a ser o symlink para `profile/tmux.conf`

### Requirement: Ficheiro de estado
O instalador SHALL registar em `~/.local/state/server-shell/`, sem duplicar uma entrada que já exista: cada backup feito (original e destino), cada symlink criado, cada componente instalado com sucesso (base incluídos) com a sua origem, os ficheiros e diretórios que gera fora dos symlinks, e o shell de login anterior quando corre `chsh`.

#### Scenario: Registo de backup
- **WHEN** o `install` faz backup do `~/.zshrc`
- **THEN** o ficheiro de estado tem uma entrada com o caminho original e o caminho do backup

#### Scenario: Registo de componentes
- **WHEN** o `install` corre com o perfil `minimal`
- **THEN** o ficheiro de estado tem uma entrada `component` para `zsh`, `antidote` e `starship`, cada uma com a sua origem

#### Scenario: Componente excluído
- **WHEN** o `install` corre com `--without starship` numa máquina sem starship
- **THEN** o ficheiro de estado não tem a entrada `component` do `starship`

#### Scenario: Shell anterior
- **WHEN** o shell de login é `/bin/bash` e o utilizador responde `y` à pergunta do `chsh`
- **THEN** o estado regista `/bin/bash` como shell anterior

### Requirement: Ficheiros do utilizador intocados
O instalador SHALL NOT criar, alterar ou apagar `~/.env` nem `~/.zshrc.local`. O `~/.oh-my-zsh` SHALL só ser alterado pela migração do oh-my-zsh.

#### Scenario: oh-my-zsh de uma instalação antiga
- **WHEN** o `install` corre sem terminal e sem `--yes` numa máquina com `~/.oh-my-zsh` de uma versão anterior do instalador
- **THEN** o `~/.oh-my-zsh` fica exatamente como estava e o output tem um aviso sobre ele

### Requirement: Segunda corrida
Uma 2.ª corrida do bootstrap sobre uma instalação completa SHALL terminar com exit 0 sem criar backups, sem alterar o ficheiro de estado e sem alterar os symlinks.

#### Scenario: Reinstalação
- **WHEN** o bootstrap corre duas vezes seguidas
- **THEN** depois da 2.ª corrida não há backups novos, e o ficheiro de estado e os symlinks são iguais aos da 1.ª

### Requirement: Homebrew obrigatório no macOS
No macOS, antes de alterar ficheiros, o instalador SHALL procurar o `brew` no `PATH`, em `/opt/homebrew/bin/brew` e em `/usr/local/bin/brew`. Se não o encontrar, SHALL terminar com exit ≠ 0 e uma mensagem que diz que o Homebrew é necessário e como o instalar. SHALL NOT instalar o Homebrew. Se o encontrar fora do `PATH`, SHALL usá-lo a partir desse caminho.

#### Scenario: macOS sem Homebrew
- **WHEN** o `install` corre em macOS sem `brew` em nenhum dos três sítios
- **THEN** termina com exit ≠ 0, a mensagem nomeia o Homebrew e nenhum ficheiro é alterado

#### Scenario: brew fora do PATH
- **WHEN** o `install` corre em macOS com `/opt/homebrew/bin/brew` mas sem essa pasta no `PATH`
- **THEN** a instalação usa esse `brew` e termina com exit 0

### Requirement: Sem root no macOS
No macOS, o instalador SHALL terminar com exit ≠ 0 antes de alterar ficheiros quando corre como root, com uma mensagem que pede para correr como o utilizador normal.

#### Scenario: macOS como root
- **WHEN** o `install` corre em macOS com `id -u` igual a 0
- **THEN** termina com exit ≠ 0, a mensagem pede um utilizador não-root e nenhum ficheiro é alterado

### Requirement: delta no ~/.gitconfig
Quando o delta fica instalado, o instalador SHALL acrescentar ao `~/.gitconfig` global uma entrada `include.path` para `profile/delta.gitconfig` do clone, só se ainda não existir, e registar esse caminho no estado. SHALL NOT alterar nenhuma outra entrada do `~/.gitconfig`.

#### Scenario: gitconfig com config do utilizador
- **WHEN** o delta é instalado numa máquina com um `~/.gitconfig` com `user.name` e um alias
- **THEN** o `~/.gitconfig` mantém essas entradas, ganha uma única `include.path` para `profile/delta.gitconfig` e o `git config core.pager` devolve `delta`

#### Scenario: Segunda corrida
- **WHEN** o `install` corre segunda vez com o delta instalado
- **THEN** o `~/.gitconfig` fica igual e continua com uma só `include.path` para o delta

#### Scenario: delta não selecionado
- **WHEN** o `install` corre sem o delta na seleção
- **THEN** o `~/.gitconfig` não é criado nem alterado

### Requirement: Origem dos componentes
A origem de um componente SHALL ser `present` (já existia), `apt`, `brew` ou `release`. Com a origem `release`, uma ferramenta do catálogo SHALL ter também registada a versão instalada. Um componente já registado SHALL manter a origem registada. Uma entrada sem origem, escrita por uma versão anterior, SHALL contar como origem `present`.

#### Scenario: Origem de uma ferramenta já presente
- **WHEN** o jq já estava instalado antes do `install` com o perfil `server`
- **THEN** a entrada `component` do jq tem a origem `present`

#### Scenario: Origem mantida na 2.ª corrida
- **WHEN** o fzf foi instalado da release e o `install` corre segunda vez
- **THEN** a entrada do fzf continua com a origem `release`

#### Scenario: Estado de uma versão anterior
- **WHEN** o estado tem uma linha `component<TAB>fzf` sem origem e se corre o `install`
- **THEN** o fzf conta como instalado com origem `present`

### Requirement: Migração do oh-my-zsh
Quando existe `~/.oh-my-zsh`, o `install` SHALL movê-lo para `~/.oh-my-zsh-<timestamp>` e registá-lo como backup, que o `uninstall` repõe. Num terminal, SHALL perguntar via `/dev/tty` e só mover com resposta afirmativa. Com `--yes`, SHALL mover sem perguntar. Sem terminal e sem `--yes`, SHALL NOT mover e SHALL imprimir um aviso.

#### Scenario: Migração com --yes
- **WHEN** o `install` corre com `--yes` numa máquina com `~/.oh-my-zsh`
- **THEN** o `~/.oh-my-zsh` deixa de existir, existe um `~/.oh-my-zsh-<timestamp>` com o mesmo conteúdo e o estado tem esse backup

#### Scenario: Resposta negativa
- **WHEN** o `install` corre num terminal numa máquina com `~/.oh-my-zsh` e o utilizador responde `n`
- **THEN** o `~/.oh-my-zsh` fica exatamente como estava

#### Scenario: Reverter a migração
- **WHEN** a migração moveu o `~/.oh-my-zsh` e fez backup do `~/.zshrc` do oh-my-zsh, e se corre `server-shell uninstall`
- **THEN** o `~/.oh-my-zsh` e o `~/.zshrc` voltam a ser os originais

### Requirement: CLI no PATH
O `install` SHALL ligar `~/.local/bin/server-shell` ao `bin/server-shell` do clone, pelas regras de symlink com backup, para que `server-shell` funcione no zsh interativo.

#### Scenario: Comando disponível
- **WHEN** a instalação terminou e se corre `zsh -i -c 'server-shell list'`
- **THEN** o comando termina com exit 0
