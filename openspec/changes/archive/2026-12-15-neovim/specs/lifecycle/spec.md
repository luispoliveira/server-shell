## MODIFIED Requirements

### Requirement: uninstall de um componente
O `uninstall <nome>` SHALL remover um componente selecionável instalado: apaga o binário quando a origem é `release` (e, numa release em árvore, também a árvore em `~/.local/lib/<nome>`), remove a configuração que o instalador lhe ligou (repondo o backup) e tira-o do estado. Para a origem `apt` ou `brew`, SHALL imprimir o comando que remove o pacote, sem o correr. A origem `present` SHALL deixar o binário intocado.

#### Scenario: Ferramenta de release
- **WHEN** o fzf foi instalado da release em `~/.local/bin` e se corre `server-shell uninstall fzf`
- **THEN** o `~/.local/bin/fzf` deixa de existir e o estado deixa de ter o fzf

#### Scenario: Ferramenta de release em árvore
- **WHEN** o neovim foi instalado da release e se corre `server-shell uninstall neovim`
- **THEN** o `~/.local/bin/nvim` e a `~/.local/lib/neovim` deixam de existir e o estado deixa de ter o neovim

#### Scenario: Ferramenta do apt
- **WHEN** o ripgrep foi instalado pelo apt e se corre `server-shell uninstall ripgrep`
- **THEN** o pacote continua instalado, o output inclui o comando `apt-get remove` com o pacote e o estado deixa de ter o ripgrep

#### Scenario: Ferramenta que já existia
- **WHEN** o estado regista o jq com origem `present` e se corre `server-shell uninstall jq`
- **THEN** o comando `jq` continua disponível e o estado deixa de ter o jq

#### Scenario: starship com config anterior
- **WHEN** o starship foi instalado numa máquina com um `~/.config/starship.toml` próprio e se corre `server-shell uninstall starship`
- **THEN** o `~/.config/starship.toml` volta a ser o ficheiro original do utilizador

#### Scenario: delta
- **WHEN** se corre `server-shell uninstall delta`
- **THEN** o `~/.gitconfig` deixa de ter o `include.path` do delta e mantém as outras entradas

#### Scenario: Plugin do zsh
- **WHEN** se corre `server-shell uninstall fzf-tab`
- **THEN** o zsh interativo arranca sem o fzf-tab carregado, com exit 0 e o stderr vazio
