# install-validation Specification

## Purpose

Define o que o repositório verifica automaticamente sobre o instalador (`tools/install.sh`) antes de uma mudança chegar ao `master`: verificações estáticas, distros-alvo e critério de instalação bem-sucedida e idempotente.

## Requirements

### Requirement: Verificações estáticas bloqueantes
O CI SHALL correr `sh -n` e `shellcheck -s sh` sobre `tools/install.sh` e sobre os scripts de teste. O CI SHALL também correr `zsh -n` sobre os ficheiros zsh de `profile/`. Qualquer erro ou aviso SHALL fazer falhar o CI.

#### Scenario: Script com aviso do shellcheck
- **WHEN** uma mudança introduz em `tools/install.sh` uma expansão sem aspas que o shellcheck reporta (ex. SC2086)
- **THEN** o CI falha e indica o ficheiro e a linha

#### Scenario: Erro de sintaxe zsh no profile
- **WHEN** uma mudança deixa `profile/.zshrc` com um erro de sintaxe zsh
- **THEN** o CI falha

#### Scenario: Instalador atual limpo
- **WHEN** o CI corre sobre o `tools/install.sh` desta change
- **THEN** as verificações estáticas passam sem avisos

### Requirement: Matriz de distros-alvo
O CI SHALL testar o instalador em Debian 13, Ubuntu 24.04 e Ubuntu 26.04, cada um num job independente. Basta uma distro falhar para o CI falhar. O Ubuntu 22.04 e o Alpine SHALL ficar fora da matriz.

#### Scenario: Falha numa só distro
- **WHEN** o instalador passa em Debian 13 e Ubuntu 26.04 mas falha em Ubuntu 24.04
- **THEN** o CI falha e o job de Ubuntu 24.04 aparece como falhado

### Requirement: Testa a working tree
A instalação testada (no CI e localmente) SHALL usar os ficheiros de `tools/` e `profile/` da working tree e nunca os do `master` no GitHub.

#### Scenario: Alteração no profile ainda sem push
- **WHEN** `profile/.zshrc` é alterado localmente e a imagem de teste é construída
- **THEN** o `~/.zshrc` instalado na imagem é igual ao `profile/.zshrc` da working tree

### Requirement: Instalação bem-sucedida
Em cada distro da matriz, a 1.ª corrida do instalador SHALL terminar com exit 0 e deixar presentes `~/.oh-my-zsh/oh-my-zsh.sh`, o tema e os plugins `zsh-autosuggestions` e `zsh-syntax-highlighting`. Um zsh interativo SHALL arrancar e sair com exit 0 (`zsh -i -c exit`). Output no stderr no arranque do zsh NÃO é critério de falha nesta versão: a change `modular-installer` vai torná-lo critério.

#### Scenario: Primeira instalação
- **WHEN** o instalador corre numa imagem limpa de uma distro da matriz que já tem `git`, `curl` e `zsh`
- **THEN** termina com exit 0 e `zsh -i -c exit` termina com exit 0

#### Scenario: Instalação incompleta
- **WHEN** a 1.ª corrida termina com exit 0 mas falta `~/.oh-my-zsh/oh-my-zsh.sh`, o tema ou um dos plugins (ex. o clone do oh-my-zsh falhou)
- **THEN** o job falha e indica o ficheiro em falta, mesmo que `zsh -i -c exit` termine com exit 0

#### Scenario: Avisos de setlocale no Debian slim
- **WHEN** o `zsh -i -c exit` escreve avisos de `setlocale` no stderr mas termina com exit 0
- **THEN** o job não falha por causa desse output

### Requirement: Segunda corrida idempotente
Numa instalação já feita, uma 2.ª corrida do instalador SHALL terminar com exit 0, deixar `zsh -i -c exit` com exit 0 e deixar `~/.zshrc`, o ficheiro do tema e a lista de plugins custom com o mesmo conteúdo que tinham depois da 1.ª corrida. Backups `~/.zshrc-<timestamp>` adicionais são tolerados.

#### Scenario: Reinstalação sem alterações
- **WHEN** o instalador corre uma 2.ª vez sobre a instalação da 1.ª corrida
- **THEN** termina com exit 0, `zsh -i -c exit` termina com exit 0, e `~/.zshrc`, o tema e a lista de plugins são idênticos aos da 1.ª corrida

#### Scenario: Segunda corrida duplica um plugin
- **WHEN** a 2.ª corrida deixa a lista de plugins custom diferente da 1.ª (ex. um diretório de plugin a mais)
- **THEN** o job falha e indica o que mudou

#### Scenario: Backup extra
- **WHEN** a 2.ª corrida cria um novo `~/.zshrc-<timestamp>` e não muda mais nada
- **THEN** o job passa

### Requirement: Reprodução local
As verificações de instalação da matriz SHALL poder correr localmente com Docker, com o mesmo resultado que no CI, para qualquer distro da matriz.

#### Scenario: Correr localmente uma distro
- **WHEN** um developer constrói a imagem de teste para Ubuntu 24.04 e corre a verificação de idempotência
- **THEN** obtém o mesmo resultado (passa/falha) que o job de Ubuntu 24.04 do CI
