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
O instalador SHALL ter os perfis `minimal`, `server` e `dev`. Cada componente selecionável SHALL declarar a que perfis pertence. Nesta versão, o único componente selecionável é o `starship`, que pertence aos três perfis.

#### Scenario: Perfil server
- **WHEN** se corre `server-shell install --profile server`
- **THEN** ficam instalados os componentes base e o starship

#### Scenario: Perfil desconhecido
- **WHEN** se corre `server-shell install --profile full`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, e a mensagem lista `minimal`, `server` e `dev`

#### Scenario: Perfil vazio ou com vários nomes
- **WHEN** se corre `server-shell install --profile ""` ou `--profile "minimal server"`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, com a mensagem de perfil desconhecido

### Requirement: Seleção por flags
O `install` SHALL aceitar `--profile <nome>`, `--with <a,b>`, `--without <a,b>` e `--yes`. A seleção SHALL ser os componentes do perfil (por defeito `minimal`), mais os de `--with`, menos os de `--without`. `--with` e `--without` aceitam nomes separados por vírgulas (um valor vazio é uma lista vazia) e podem repetir-se. Uma opção desconhecida, ou sem valor, SHALL mostrar o uso e terminar com exit ≠ 0.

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
O menu SHALL aparecer só quando há terminal (`/dev/tty` legível) e não foi dada nenhuma flag nem env var de seleção (`--profile`, `--with`, `--without`, `--yes` ou as env vars equivalentes). Sem terminal e sem flags/env vars, o instalador SHALL aplicar o perfil `minimal` sem perguntar.

#### Scenario: Sem terminal e sem opções
- **WHEN** o `install` corre sem terminal e sem flags nem env vars
- **THEN** aplica o perfil `minimal` e não lê de `/dev/tty`

#### Scenario: Terminal com flags
- **WHEN** o `install` corre num terminal com `--profile server`
- **THEN** o menu não aparece

### Requirement: Menu: perfil
O menu SHALL ler e escrever em `/dev/tty` e correr antes de qualquer instalação. O 1.º passo SHALL pedir o perfil por número (`1` minimal, `2` server, `3` dev; Enter = `minimal`) e repetir a pergunta perante uma resposta inválida.

#### Scenario: Perfil inválido
- **WHEN** no 1.º passo se responde `9`
- **THEN** a pergunta do perfil repete-se, sem instalar nada

### Requirement: Menu: componentes
O 2.º passo SHALL mostrar a lista numerada dos componentes selecionáveis com `[x]`/`[ ]`, pré-marcada com o perfil escolhido. Uma linha com números separados por espaços SHALL trocar a marca desses componentes e voltar a mostrar a lista; números inválidos SHALL ser ignorados com um aviso. Uma linha vazia SHALL confirmar e começar a instalação.

#### Scenario: Desligar o starship no menu
- **WHEN** no menu se responde Enter ao perfil, depois `1` (o starship) e depois uma linha vazia
- **THEN** ficam instalados os componentes base e o starship não é instalado

#### Scenario: Número inválido
- **WHEN** no 2.º passo se escreve `7`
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
