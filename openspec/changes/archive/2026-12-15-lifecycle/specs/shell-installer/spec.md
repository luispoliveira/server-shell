# Spec Delta

## MODIFIED Requirements

### Requirement: CLI de instalação
O `bin/server-shell` SHALL aceitar o subcomando `install`, com as opções de seleção da capability `component-selection`, e os subcomandos da capability `lifecycle`. Qualquer outro subcomando, ou nenhum, SHALL mostrar o uso e terminar com exit ≠ 0.

#### Scenario: Subcomando desconhecido
- **WHEN** se corre `bin/server-shell foo`
- **THEN** o uso é mostrado e o exit é ≠ 0, sem alterar nada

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

## ADDED Requirements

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
