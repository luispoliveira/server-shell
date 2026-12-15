# install-validation Specification

## Purpose

Define o que o repositório verifica automaticamente sobre o instalador (`tools/install.sh`) antes de uma mudança chegar ao `master`: verificações estáticas, distros-alvo e critério de instalação bem-sucedida e idempotente.

## Requirements

### Requirement: Verificações estáticas bloqueantes
O CI SHALL correr `sh -n` e `shellcheck -s sh` sobre `tools/install.sh`, `bin/server-shell`, `lib/*.sh`, `components/*.sh` e os scripts de teste. O CI SHALL também correr `zsh -n` sobre os ficheiros zsh de `profile/`. Qualquer erro ou aviso SHALL fazer falhar o CI.

#### Scenario: Script com aviso do shellcheck
- **WHEN** uma mudança introduz num desses scripts uma expansão sem aspas que o shellcheck reporta (ex. SC2086)
- **THEN** o CI falha e indica o ficheiro e a linha

#### Scenario: Erro de sintaxe zsh no profile
- **WHEN** uma mudança deixa `profile/.zshrc` com um erro de sintaxe zsh
- **THEN** o CI falha

#### Scenario: Instalador atual limpo
- **WHEN** o CI corre sobre os scripts desta change
- **THEN** as verificações estáticas passam sem avisos

### Requirement: Matriz de distros-alvo
O CI SHALL testar o instalador em Debian 13, Ubuntu 24.04 e Ubuntu 26.04, cada um num job independente, e em macOS num job `macos-latest` com o Homebrew do runner. Basta um job falhar para o CI falhar. O Ubuntu 22.04 e o Alpine SHALL ficar fora da matriz.

#### Scenario: Falha numa só distro
- **WHEN** o instalador passa em Debian 13 e Ubuntu 26.04 mas falha em Ubuntu 24.04
- **THEN** o CI falha e o job de Ubuntu 24.04 aparece como falhado

#### Scenario: Falha só no macOS
- **WHEN** o instalador passa nas três distros mas falha em macOS
- **THEN** o CI falha e o job macOS aparece como falhado

### Requirement: Testa a working tree
A instalação testada (no CI e localmente) SHALL usar os ficheiros da working tree, incluindo alterações ainda por commitar, e nunca os do `master` no GitHub.

#### Scenario: Alteração no profile ainda sem push
- **WHEN** `profile/.zshrc` é alterado localmente, sem commit, e a imagem de teste é construída
- **THEN** o `~/.zshrc` instalado na imagem resolve para um ficheiro igual ao `profile/.zshrc` da working tree

### Requirement: Instalação bem-sucedida
Em cada distro da matriz, a partir de uma imagem só com `git`, `curl` e `ca-certificates`, a 1.ª corrida do instalador como root com `--profile server` SHALL terminar com exit 0 e deixar o `zsh`, o antidote, os bundles estáticos, cada ferramenta do perfil no `PATH` e os symlinks de `~/.zshrc`, `~/.config/starship.toml` e `~/.tmux.conf`. O `zsh -i -c exit` SHALL terminar com exit 0 e o stderr vazio.

#### Scenario: Primeira instalação
- **WHEN** o instalador corre como root com `--profile server` numa imagem limpa de uma distro da matriz
- **THEN** termina com exit 0, nenhum componente é saltado e o `zsh -i -c exit` termina com exit 0 e o stderr vazio

#### Scenario: Instalação incompleta
- **WHEN** a 1.ª corrida termina com exit 0 mas falta algum dos ficheiros, symlinks ou comandos exigidos
- **THEN** o job falha e indica o que falta

#### Scenario: Erro no arranque do zsh
- **WHEN** o `zsh -i -c exit` termina com exit 0 mas escreve no stderr (ex. um `source` de um ficheiro que não existe)
- **THEN** o job falha e mostra o stderr

#### Scenario: Avisos de setlocale no Debian slim
- **WHEN** o `zsh -i -c exit` escreve avisos de `setlocale` no stderr mas termina com exit 0
- **THEN** o job falha e mostra os avisos

### Requirement: Segunda corrida idempotente
Numa instalação já feita, uma 2.ª corrida do instalador SHALL terminar com exit 0, manter o `zsh -i -c exit` com exit 0 e o stderr vazio, e deixar os symlinks, o bundle estático, o ficheiro de estado e a lista de backups iguais aos da 1.ª corrida.

#### Scenario: Reinstalação sem alterações
- **WHEN** o instalador corre uma 2.ª vez sobre a instalação da 1.ª corrida
- **THEN** termina com exit 0, e os symlinks, o ficheiro de estado e a lista de backups são idênticos aos da 1.ª corrida

#### Scenario: Segunda corrida duplica um plugin
- **WHEN** a 2.ª corrida deixa o bundle estático dos plugins diferente do da 1.ª (ex. um plugin a mais)
- **THEN** o job falha e indica o que mudou

#### Scenario: Backup extra
- **WHEN** a 2.ª corrida cria um backup novo
- **THEN** o job falha e indica o backup criado

### Requirement: Reprodução local
As verificações de instalação da matriz SHALL poder correr localmente com Docker, com o mesmo resultado que no CI, para qualquer distro da matriz.

#### Scenario: Correr localmente uma distro
- **WHEN** um developer constrói a imagem de teste para Ubuntu 24.04 e corre a verificação de idempotência
- **THEN** obtém o mesmo resultado (passa/falha) que o job de Ubuntu 24.04 do CI

### Requirement: Instalação sem sudo
Em cada distro da matriz, o CI SHALL testar também a instalação do perfil `server` por um utilizador não-root, sem `sudo`, numa imagem que já tem o `zsh`. Essa instalação SHALL terminar com exit 0, pôr em `~/.local/bin` as ferramentas com release, listar o tmux como saltado e cumprir o arranque limpo do zsh.

#### Scenario: Utilizador sem sudo
- **WHEN** o instalador corre como utilizador não-root sem `sudo`, com o `zsh` já instalado e sem tmux
- **THEN** termina com exit 0, o `~/.local/bin/starship` e o `~/.local/bin/fzf` existem, o tmux aparece como saltado, e o `zsh -i -c exit` termina com exit 0 e o stderr vazio

### Requirement: Instalação no macOS
No job macOS, com a working tree como origem e uma HOME descartável, a 1.ª corrida do instalador como utilizador normal, com `--yes` e `--profile server`, SHALL terminar com exit 0 e deixar o antidote, os bundles estáticos, as ferramentas do perfil (do Homebrew) e os symlinks de `~/.zshrc`, `~/.config/starship.toml` e `~/.tmux.conf`. O `zsh -i -c exit` SHALL terminar com exit 0 e o stderr vazio. Uma 2.ª corrida SHALL ser idempotente.

#### Scenario: Primeira instalação no macOS
- **WHEN** o instalador corre no runner macOS numa HOME vazia
- **THEN** termina com exit 0, os ficheiros e symlinks exigidos existem, nada é escrito em `~/.local/bin` e o `zsh -i -c exit` termina com exit 0 e o stderr vazio

#### Scenario: Segunda corrida no macOS
- **WHEN** o instalador corre segunda vez na mesma HOME
- **THEN** termina com exit 0, não há backups novos e o estado, os symlinks, os bundles e o `~/.gitconfig` ficam iguais

#### Scenario: Reprodução num Mac
- **WHEN** um developer corre o mesmo script de teste num Mac com Homebrew
- **THEN** obtém o mesmo resultado que o job macOS, sem alterar a sua própria `~/.zshrc`

### Requirement: Ciclo de vida testado
O CI SHALL correr, em cada distro da matriz e no runner macOS, os cenários de `update`, `uninstall` por componente, `uninstall` total, `list`, `doctor` e migração do oh-my-zsh. O `uninstall` total SHALL ser verificado contra a máquina de antes da instalação: os ficheiros do utilizador iguais e nenhum ficheiro do server-shell restante.

#### Scenario: uninstall deixa resíduos
- **WHEN** depois do `uninstall` total ainda existe `~/.zsh_plugins.zsh`
- **THEN** o job falha e nomeia o ficheiro

#### Scenario: Ciclo completo
- **WHEN** o job corre install, update, uninstall total e install outra vez
- **THEN** cada passo termina com exit 0 e o zsh interativo arranca sem stderr depois de cada install
