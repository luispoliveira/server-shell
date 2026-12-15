## MODIFIED Requirements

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
