## MODIFIED Requirements

### Requirement: Perfis
O instalador SHALL ter os perfis `minimal`, `server` e `dev`. Cada componente selecionável SHALL declarar a que perfis pertence. O `minimal` SHALL ter o starship. O `server` SHALL ter também fzf, ripgrep, fd, bat, eza, zoxide, btop, jq, fzf-tab, zsh-history-substring-search, delta, ncdu, lnav, lazydocker e tmux. O `dev` SHALL ter o mesmo que o `server`, mais o lazygit.

#### Scenario: Perfil server
- **WHEN** se corre `server-shell install --profile server`
- **THEN** ficam instalados os componentes base e os do perfil `server`, a não ser os saltados (capability `tool-catalog`), e nenhum componente opcional

#### Scenario: Perfil desconhecido
- **WHEN** se corre `server-shell install --profile full`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, e a mensagem lista `minimal`, `server` e `dev`

#### Scenario: Perfil vazio ou com vários nomes
- **WHEN** se corre `server-shell install --profile ""` ou `--profile "minimal server"`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, com a mensagem de perfil desconhecido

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

## ADDED Requirements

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
