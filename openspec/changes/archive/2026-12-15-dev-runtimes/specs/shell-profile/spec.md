## MODIFIED Requirements

### Requirement: Integração das ferramentas
O `.zshrc` SHALL ativar, cada um só quando o comando existe: o `fzf --zsh` (atalhos Ctrl-R e Ctrl-T), o `zoxide init zsh` (comando `z`), o `atuin init zsh`, o `mise activate zsh` (runtimes do mise no `PATH`) e os aliases `ll`, `la` e `lt` com o eza (sem eza ficam os do oh-my-zsh). SHALL NOT substituir `ls`, `cat`, `find`, `grep` nem `cd` por estas ferramentas.

#### Scenario: Ferramentas instaladas
- **WHEN** um zsh interativo arranca depois de instalar o perfil `server`
- **THEN** o comando `z` existe, o alias `ll` usa o eza, o Ctrl-R está ligado ao widget do fzf, e `ls` e `cat` não chamam o eza nem o bat

#### Scenario: Ferramentas ausentes
- **WHEN** um zsh interativo arranca sem fzf, zoxide, atuin, mise nem eza
- **THEN** termina com o stderr vazio, `z` não existe e `ll`, `la` e `lt` não usam o eza

#### Scenario: mise ativado
- **WHEN** um zsh interativo arranca com o mise instalado e os runtimes de `profile/mise.toml` instalados
- **THEN** `command -v node` aponta para um caminho dentro de `~/.local/share/mise` e o stderr do arranque está vazio

#### Scenario: Arranque offline com o mise
- **WHEN** um zsh interativo arranca sem rede com o mise instalado
- **THEN** termina com exit 0 e o stderr vazio
