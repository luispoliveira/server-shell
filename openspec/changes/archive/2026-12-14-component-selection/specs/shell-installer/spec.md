## MODIFIED Requirements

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
