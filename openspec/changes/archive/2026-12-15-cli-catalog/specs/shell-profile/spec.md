## MODIFIED Requirements

### Requirement: Plugins carregados
O zsh interativo SHALL carregar, a partir do bundle estático do antidote, o `lib/` e os plugins `git` e `docker` do oh-my-zsh (sem o framework), mais `zsh-autosuggestions`, `zsh-syntax-highlighting` e `zsh-completions`. Quando os componentes `fzf-tab` e `zsh-history-substring-search` estão instalados, SHALL carregá-los a partir de um 2.º bundle estático, depois do `compinit`.

#### Scenario: Aliases git do oh-my-zsh
- **WHEN** um zsh interativo arranca depois da instalação
- **THEN** o alias `gst` existe e expande para `git status`

#### Scenario: Sem oh-my-zsh como framework
- **WHEN** um zsh interativo arranca
- **THEN** o `oh-my-zsh.sh` não é carregado e a variável `ZSH` não aponta para `~/.oh-my-zsh`

#### Scenario: fzf-tab e history-substring-search
- **WHEN** um zsh interativo arranca depois de instalar o perfil `server`
- **THEN** o widget `history-substring-search-up` existe, o fzf-tab está ativo e o stderr fica vazio

#### Scenario: Perfil minimal
- **WHEN** um zsh interativo arranca depois de instalar só o perfil `minimal`
- **THEN** nenhum desses dois plugins é carregado e o stderr fica vazio

## ADDED Requirements

### Requirement: Integração das ferramentas
O `.zshrc` SHALL ativar, cada um só quando o comando existe: o `fzf --zsh` (atalhos Ctrl-R e Ctrl-T), o `zoxide init zsh` (comando `z`), o `atuin init zsh` e os aliases `ll`, `la` e `lt` com o eza (sem eza ficam os do oh-my-zsh). SHALL NOT substituir `ls`, `cat`, `find`, `grep` nem `cd` por estas ferramentas.

#### Scenario: Ferramentas instaladas
- **WHEN** um zsh interativo arranca depois de instalar o perfil `server`
- **THEN** o comando `z` existe, o alias `ll` usa o eza, o Ctrl-R está ligado ao widget do fzf, e `ls` e `cat` não chamam o eza nem o bat

#### Scenario: Ferramentas ausentes
- **WHEN** um zsh interativo arranca sem fzf, zoxide, atuin nem eza
- **THEN** termina com o stderr vazio, `z` não existe e `ll`, `la` e `lt` não usam o eza
