# component-selection Specification

## Purpose

Define como o instalador decide que componentes instala: componentes base, perfis, flags e env vars, a precedência entre eles, o menu interativo via `/dev/tty` e o facto de uma corrida só acrescentar.

## Requirements

### Requirement: Componentes base
O zsh, o antidote e o `.zshrc` SHALL ser instalados em todas as corridas, seja qual for a seleção. Não SHALL ser possível selecioná-los nem excluí-los: não aparecem no menu e o seu nome em `--with`/`--without` é tratado como nome desconhecido.

#### Scenario: Excluir o zsh
- **WHEN** se corre `server-shell install --without zsh`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, e a mensagem lista os componentes selecionáveis

### Requirement: Perfis
O instalador SHALL ter os perfis `minimal`, `server` e `dev`. Cada componente selecionável SHALL declarar a que perfis pertence. O `minimal` SHALL ter o starship. O `server` SHALL ter também fzf, ripgrep, fd, bat, eza, zoxide, btop, jq, fzf-tab, zsh-history-substring-search, delta, ncdu, lnav, lazydocker e tmux. O `dev` SHALL ter o mesmo que o `server`, mais o lazygit, o mise, o neovim e o docker.

#### Scenario: Perfil server
- **WHEN** se corre `server-shell install --profile server`
- **THEN** ficam instalados os componentes base e os do perfil `server`, a não ser os saltados (capability `tool-catalog`), e nenhum componente opcional

#### Scenario: Perfil dev
- **WHEN** se corre `server-shell install --profile dev`
- **THEN** ficam instalados os componentes do perfil `server`, o lazygit, o mise, o neovim e o docker, a não ser os saltados

#### Scenario: Perfil desconhecido
- **WHEN** se corre `server-shell install --profile full`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, e a mensagem lista `minimal`, `server` e `dev`

#### Scenario: Perfil vazio ou com vários nomes
- **WHEN** se corre `server-shell install --profile ""` ou `--profile "minimal server"`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, com a mensagem de perfil desconhecido

### Requirement: Seleção por flags
O `install` SHALL aceitar `--profile <nome>`, `--with <a,b>`, `--without <a,b>` e `--yes`. A seleção SHALL ser os componentes do perfil (sem `--profile`, o do requisito Perfil por defeito), mais os de `--with`, menos os de `--without`. `--with` e `--without` aceitam nomes separados por vírgulas (um valor vazio é uma lista vazia) e podem repetir-se. Uma opção desconhecida, ou sem valor, SHALL mostrar o uso e terminar com exit ≠ 0.

#### Scenario: Excluir um componente
- **WHEN** se corre `server-shell install --without starship` numa máquina sem starship
- **THEN** ficam instalados os componentes base e o starship não é instalado

#### Scenario: Componente desconhecido
- **WHEN** se corre `server-shell install --with foo`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, e a mensagem nomeia `foo` e lista os componentes selecionáveis

#### Scenario: Mesmo nome em with e without
- **WHEN** se corre `server-shell install --with starship --without starship`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, e a mensagem nomeia `starship`

#### Scenario: Opção desconhecida
- **WHEN** se corre `server-shell install --foo`
- **THEN** o uso é mostrado e o exit é ≠ 0, sem alterar nada

### Requirement: Seleção por env vars
As env vars `SERVER_SHELL_PROFILE`, `SERVER_SHELL_WITH`, `SERVER_SHELL_WITHOUT` e `SERVER_SHELL_YES` (valor `1`) SHALL ter o mesmo efeito que `--profile`, `--with`, `--without` e `--yes`. Quando a flag e a env var do mesmo campo estão ambas presentes, SHALL valer a flag. Uma env var vazia SHALL contar como não definida.

#### Scenario: Env var no Dockerfile
- **WHEN** o `install` corre sem terminal com `SERVER_SHELL_WITHOUT=starship`
- **THEN** o starship não é instalado e nenhuma pergunta é feita

#### Scenario: Flag ganha à env var
- **WHEN** se corre `SERVER_SHELL_WITHOUT=starship server-shell install --without ""`
- **THEN** o starship é instalado

### Requirement: Escolha do modo
O menu SHALL aparecer só quando há terminal (`/dev/tty` legível) e não foi dada nenhuma flag nem env var de seleção (`--profile`, `--with`, `--without`, `--yes` ou as env vars equivalentes). Sem terminal e sem flags/env vars, o instalador SHALL aplicar o perfil `minimal` sem perguntar quando não há instalação registada. Quando há, SHALL só reaplicar os componentes instalados.

#### Scenario: Sem terminal e sem opções
- **WHEN** o `install` corre sem terminal e sem flags nem env vars, numa máquina sem instalação
- **THEN** aplica o perfil `minimal` e não lê de `/dev/tty`

#### Scenario: Terminal com flags
- **WHEN** o `install` corre num terminal com `--profile server`
- **THEN** o menu não aparece

#### Scenario: Bootstrap repetido sem terminal
- **WHEN** a instalação foi feita com `--without starship` e o bootstrap corre de novo sem terminal e sem opções
- **THEN** o starship continua por instalar

### Requirement: Menu: perfil
O menu SHALL ler e escrever em `/dev/tty` e correr antes de qualquer instalação. O 1.º passo SHALL pedir o perfil por número (`1` minimal, `2` server, `3` dev; Enter = `minimal`) e repetir a pergunta perante uma resposta inválida.

#### Scenario: Perfil inválido
- **WHEN** no 1.º passo se responde `9`
- **THEN** a pergunta do perfil repete-se, sem instalar nada

### Requirement: Menu: componentes
O 2.º passo SHALL mostrar a lista numerada dos componentes selecionáveis com `[x]`/`[ ]`, pré-marcada com o perfil escolhido (os opcionais aparecem desmarcados). Uma linha com números separados por espaços SHALL trocar a marca desses componentes e voltar a mostrar a lista; números inválidos SHALL ser ignorados com um aviso. Uma linha vazia SHALL confirmar e começar a instalação.

#### Scenario: Desligar o starship no menu
- **WHEN** no menu se responde Enter ao perfil, depois o número do starship e depois uma linha vazia
- **THEN** ficam instalados os componentes base e o starship não é instalado

#### Scenario: Número inválido
- **WHEN** no 2.º passo se escreve um número maior do que o último da lista
- **THEN** aparece um aviso, a lista volta a ser mostrada sem alterações e nada é instalado ainda

#### Scenario: Fim de input no menu
- **WHEN** o `/dev/tty` chega ao fim (EOF) a meio do menu
- **THEN** o instalador termina com exit ≠ 0 sem ter instalado nada

### Requirement: Corridas só acrescentam
O `install` SHALL NOT remover componentes já instalados, mesmo que a seleção da corrida não os inclua. No menu, um componente registado como instalado no ficheiro de estado SHALL aparecer marcado e com a indicação `installed`; tentar desmarcá-lo SHALL deixá-lo marcado e mostrar que a remoção é feita pelo `uninstall`.

#### Scenario: Seleção mais pequena que a instalação
- **WHEN** o starship foi instalado numa corrida anterior e o `install` corre com `--without starship`
- **THEN** o starship e o `~/.config/starship.toml` ficam como estavam

#### Scenario: Desmarcar um componente instalado
- **WHEN** no menu se escreve o número do starship, que já está instalado
- **THEN** o starship continua marcado e o menu indica que a remoção é feita com `uninstall`

### Requirement: Confirmações com --yes
Com `--yes` (ou `SERVER_SHELL_YES=1`), o instalador SHALL NOT fazer perguntas.

#### Scenario: --yes num terminal
- **WHEN** o `install` corre num terminal com `--yes`
- **THEN** nem o menu nem nenhuma pergunta aparece, e é aplicado o perfil `minimal`

### Requirement: Componentes opcionais
Um componente SHALL poder não pertencer a nenhum perfil. Nesse caso, só é instalado com `--with` (ou `SERVER_SHELL_WITH`) ou marcado no menu. São opcionais o lazygit no `server` e atuin, gh, mosh, dust, duf, yazi, yq, sd, tealdeer, xh, doggo, mtr, hyperfine, dive e trash-cli em todos os perfis.

#### Scenario: Opcional com --with
- **WHEN** se corre `server-shell install --profile server --with dust`
- **THEN** o dust é instalado além do perfil `server`

#### Scenario: Opcional fora do perfil
- **WHEN** se corre `server-shell install --profile dev`
- **THEN** o atuin não é instalado

### Requirement: Dependências
Um componente SHALL poder declarar os componentes de que depende. A seleção final SHALL incluir as dependências de cada componente selecionado, e cada dependência SHALL ser instalada antes do componente que dela depende. Excluir com `--without` uma dependência de um componente selecionado SHALL terminar com exit ≠ 0 antes de alterar ficheiros, com uma mensagem que nomeia os dois.

#### Scenario: Dependência puxada
- **WHEN** se corre `server-shell install --with fzf-tab` com o perfil `minimal`
- **THEN** o fzf também é instalado, antes do fzf-tab

#### Scenario: Excluir uma dependência
- **WHEN** se corre `server-shell install --profile server --without fzf`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, e a mensagem nomeia o `fzf` e o `fzf-tab`

### Requirement: Perfil por defeito
Sem `--profile`, o perfil SHALL ser o `minimal` quando não há instalação registada no estado. Quando há, SHALL ser nenhum: a corrida só acrescenta os componentes de `--with`.

#### Scenario: --with sobre uma instalação sem starship
- **WHEN** a instalação foi feita com `--without starship` e se corre `server-shell install --with dust`
- **THEN** o dust é instalado e o starship não
