## MODIFIED Requirements

### Requirement: Componente starship
O starship SHALL ser uma entrada do catálogo (capability `tool-catalog`) e seguir as suas regras: apt quando há privilégios e o pacote chega à versão mínima, senão a release fixada com sha256 em `~/.local/bin`, e Homebrew no macOS. Nunca SHALL executar um script remoto.

#### Scenario: Ubuntu 24.04 como root
- **WHEN** o `install` corre como root em Ubuntu 24.04, onde o apt não tem `starship`
- **THEN** o starship da release fixada fica em `~/.local/bin/starship`

#### Scenario: Checksum errado
- **WHEN** o sha256 do tarball descarregado não corresponde ao fixado
- **THEN** nenhum binário do starship é instalado, o starship é listado como saltado e o `~/.config/starship.toml` não é ligado

#### Scenario: starship no macOS
- **WHEN** o `install` corre em macOS sem starship
- **THEN** o starship fica instalado pelo Homebrew e nada é escrito em `~/.local/bin`

### Requirement: Configuração por symlink com backup
O instalador SHALL ligar `~/.zshrc` a `profile/.zshrc` do clone, por symlink, em todas as corridas. SHALL ligar `~/.config/starship.toml` a `profile/starship.toml` quando o starship fica instalado, e `~/.tmux.conf` a `profile/tmux.conf` quando o tmux fica instalado. Um ficheiro anterior que não seja já esse symlink SHALL ser movido para um backup com timestamp antes de o symlink ser criado.

#### Scenario: .zshrc existente
- **WHEN** o `~/.zshrc` é um ficheiro normal
- **THEN** o seu conteúdo fica num backup `~/.zshrc-<timestamp>` e o `~/.zshrc` passa a ser o symlink

#### Scenario: Symlink já correto
- **WHEN** o `~/.zshrc` já é o symlink para o clone
- **THEN** não é criado nenhum backup

#### Scenario: starship excluído
- **WHEN** o `install` corre com `--without starship` numa máquina com um `~/.config/starship.toml` próprio
- **THEN** esse ficheiro fica intocado e não é criado nenhum backup dele

#### Scenario: tmux.conf existente
- **WHEN** o tmux é instalado numa máquina com um `~/.tmux.conf` próprio
- **THEN** esse ficheiro fica num backup `~/.tmux.conf-<timestamp>` e o `~/.tmux.conf` passa a ser o symlink para `profile/tmux.conf`

## ADDED Requirements

### Requirement: delta no ~/.gitconfig
Quando o delta fica instalado, o instalador SHALL acrescentar ao `~/.gitconfig` global uma entrada `include.path` para `profile/delta.gitconfig` do clone, só se ainda não existir, e registar esse caminho no estado. SHALL NOT alterar nenhuma outra entrada do `~/.gitconfig`.

#### Scenario: gitconfig com config do utilizador
- **WHEN** o delta é instalado numa máquina com um `~/.gitconfig` com `user.name` e um alias
- **THEN** o `~/.gitconfig` mantém essas entradas, ganha uma única `include.path` para `profile/delta.gitconfig` e o `git config core.pager` devolve `delta`

#### Scenario: Segunda corrida
- **WHEN** o `install` corre segunda vez com o delta instalado
- **THEN** o `~/.gitconfig` fica igual e continua com uma só `include.path` para o delta

#### Scenario: delta não selecionado
- **WHEN** o `install` corre sem o delta na seleção
- **THEN** o `~/.gitconfig` não é criado nem alterado
