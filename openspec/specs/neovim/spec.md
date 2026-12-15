# neovim Specification

## Purpose

Define como o instalador põe o Neovim numa máquina de desenvolvimento: a versão mínima, de onde vem em cada sistema, a config mínima própria ligada por symlink, e o arranque sem erros e sem rede.

## Requirements

### Requirement: Neovim na versão mínima
O neovim SHALL ser uma entrada do catálogo de ferramentas (capability `tool-catalog`), com o comando `nvim` e a versão mínima 0.11. O instalador SHALL seguir a origem por sistema do catálogo: brew no macOS, apt com privilégios e versão ≥ 0.11, senão a release fixada.

#### Scenario: Debian 13 como root
- **WHEN** se corre `server-shell install --with neovim` como root em Debian 13, onde o apt tem o Neovim 0.10
- **THEN** o pacote apt `neovim` não é instalado, o estado regista o neovim com origem `release` e o `nvim --version` no zsh interativo é ≥ 0.11

#### Scenario: Ubuntu 26.04 como root
- **WHEN** se corre `server-shell install --with neovim` como root em Ubuntu 26.04
- **THEN** o estado regista o neovim com origem `apt` e nada do Neovim fica em `~/.local/lib`

#### Scenario: Sem privilégios
- **WHEN** um utilizador sem root nem `sudo` corre `server-shell install --with neovim`
- **THEN** o Neovim da release fica em `~/.local/lib/neovim`, o `~/.local/bin/nvim` aponta para ele e nenhum comando do apt corre

### Requirement: Config mínima do Neovim
Quando o neovim fica instalado, o instalador SHALL ligar `~/.config/nvim` à diretoria `profile/nvim` do clone, por symlink. Uma `~/.config/nvim` anterior que não seja já esse symlink SHALL ser movida para um backup com timestamp, registado no estado. A config SHALL NOT instalar nem descarregar plugins.

#### Scenario: Config anterior do utilizador
- **WHEN** o neovim é instalado numa máquina com uma `~/.config/nvim/init.vim` própria
- **THEN** a diretoria anterior fica num backup `~/.config/nvim-<timestamp>` e a `~/.config/nvim` passa a ser o symlink para `profile/nvim`

#### Scenario: Segunda corrida
- **WHEN** o `install` corre uma 2.ª vez com o neovim instalado
- **THEN** não é criado nenhum backup novo da `~/.config/nvim`

#### Scenario: Uninstall repõe a config
- **WHEN** o neovim foi instalado numa máquina com uma `~/.config/nvim` própria e se corre `server-shell uninstall neovim`
- **THEN** a `~/.config/nvim` volta a ser a diretoria original do utilizador

### Requirement: Arranque limpo do Neovim
Com a config instalada, o Neovim SHALL arrancar e sair sem mensagens de erro, com e sem rede, e SHALL NOT criar ficheiros dentro de `profile/nvim` do clone.

#### Scenario: Arranque headless
- **WHEN** se corre `nvim --headless +qa` depois de instalar o neovim
- **THEN** o exit é 0 e o stderr está vazio

#### Scenario: Arranque sem rede
- **WHEN** se corre `nvim --headless +qa` num container sem rede, com o neovim instalado
- **THEN** o exit é 0 e o stderr está vazio

#### Scenario: Clone intocado
- **WHEN** se edita e grava um ficheiro com o `nvim` da config instalada
- **THEN** o `git status` do clone continua limpo

### Requirement: Opções da config mínima
A config SHALL ativar: números de linha, indentação com espaços (largura 4), pesquisa que ignora maiúsculas, a não ser que o padrão as tenha, undo persistente e o rato. Numa sessão SSH (com `SSH_TTY` definido), SHALL usar o clipboard por OSC52.

#### Scenario: Opções ativas
- **WHEN** se lê com `nvim --headless` o valor de `number`, `expandtab`, `shiftwidth`, `ignorecase`, `smartcase` e `undofile`
- **THEN** os valores são, respetivamente, ligado, ligado, 4, ligado, ligado e ligado

#### Scenario: Clipboard em SSH
- **WHEN** o `nvim --headless` arranca com `SSH_TTY` definido
- **THEN** o clipboard configurado é o OSC52

#### Scenario: Fora de SSH
- **WHEN** o `nvim --headless` arranca sem `SSH_TTY`
- **THEN** a config não define um clipboard próprio
