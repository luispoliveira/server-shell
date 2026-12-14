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
O CI SHALL testar o instalador em Debian 13, Ubuntu 24.04 e Ubuntu 26.04, cada um num job independente. Basta uma distro falhar para o CI falhar. O Ubuntu 22.04 e o Alpine SHALL ficar fora da matriz.

#### Scenario: Falha numa só distro
- **WHEN** o instalador passa em Debian 13 e Ubuntu 26.04 mas falha em Ubuntu 24.04
- **THEN** o CI falha e o job de Ubuntu 24.04 aparece como falhado

### Requirement: Testa a working tree
A instalação testada (no CI e localmente) SHALL usar os ficheiros da working tree, incluindo alterações ainda por commitar, e nunca os do `master` no GitHub.

#### Scenario: Alteração no profile ainda sem push
- **WHEN** `profile/.zshrc` é alterado localmente, sem commit, e a imagem de teste é construída
- **THEN** o `~/.zshrc` instalado na imagem resolve para um ficheiro igual ao `profile/.zshrc` da working tree

### Requirement: Instalação bem-sucedida
Em cada distro da matriz, a partir de uma imagem só com `git`, `curl` e `ca-certificates`, a 1.ª corrida do instalador como root SHALL terminar com exit 0 e deixar o `zsh`, o antidote, o bundle estático, o starship no `PATH` e os symlinks de `~/.zshrc` e `~/.config/starship.toml`. O `zsh -i -c exit` SHALL terminar com exit 0 e o stderr vazio.

#### Scenario: Primeira instalação
- **WHEN** o instalador corre como root numa imagem limpa de uma distro da matriz
- **THEN** termina com exit 0 e o `zsh -i -c exit` termina com exit 0 e o stderr vazio

#### Scenario: Instalação incompleta
- **WHEN** a 1.ª corrida termina com exit 0 mas falta algum dos ficheiros ou symlinks exigidos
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
Em cada distro da matriz, o CI SHALL testar também a instalação por um utilizador não-root, sem `sudo`, numa imagem que já tem o `zsh`. Essa instalação SHALL terminar com exit 0, pôr o starship em `~/.local/bin` e cumprir o arranque limpo do zsh.

#### Scenario: Utilizador sem sudo
- **WHEN** o instalador corre como utilizador não-root sem `sudo`, com o `zsh` já instalado
- **THEN** termina com exit 0, o `~/.local/bin/starship` existe e o `zsh -i -c exit` termina com exit 0 e o stderr vazio
