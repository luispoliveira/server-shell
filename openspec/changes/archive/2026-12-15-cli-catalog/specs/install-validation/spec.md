## MODIFIED Requirements

### Requirement: Instalação bem-sucedida
Em cada distro da matriz, a partir de uma imagem só com `git`, `curl` e `ca-certificates`, a 1.ª corrida do instalador como root com `--profile server` SHALL terminar com exit 0 e deixar o `zsh`, o antidote, os bundles estáticos, cada ferramenta do perfil no `PATH` e os symlinks de `~/.zshrc`, `~/.config/starship.toml` e `~/.tmux.conf`. O `zsh -i -c exit` SHALL terminar com exit 0 e o stderr vazio.

#### Scenario: Primeira instalação
- **WHEN** o instalador corre como root com `--profile server` numa imagem limpa de uma distro da matriz
- **THEN** termina com exit 0, nenhum componente é saltado e o `zsh -i -c exit` termina com exit 0 e o stderr vazio

#### Scenario: Instalação incompleta
- **WHEN** a 1.ª corrida termina com exit 0 mas falta algum dos ficheiros, symlinks ou comandos exigidos
- **THEN** o job falha e indica o que falta

#### Scenario: Erro no arranque do zsh
- **WHEN** o `zsh -i -c exit` termina com exit 0 mas escreve no stderr (ex. um `source` de um ficheiro que não existe)
- **THEN** o job falha e mostra o stderr

#### Scenario: Avisos de setlocale no Debian slim
- **WHEN** o `zsh -i -c exit` escreve avisos de `setlocale` no stderr mas termina com exit 0
- **THEN** o job falha e mostra os avisos

### Requirement: Instalação sem sudo
Em cada distro da matriz, o CI SHALL testar também a instalação do perfil `server` por um utilizador não-root, sem `sudo`, numa imagem que já tem o `zsh`. Essa instalação SHALL terminar com exit 0, pôr em `~/.local/bin` as ferramentas com release, listar o tmux como saltado e cumprir o arranque limpo do zsh.

#### Scenario: Utilizador sem sudo
- **WHEN** o instalador corre como utilizador não-root sem `sudo`, com o `zsh` já instalado e sem tmux
- **THEN** termina com exit 0, o `~/.local/bin/starship` e o `~/.local/bin/fzf` existem, o tmux aparece como saltado, e o `zsh -i -c exit` termina com exit 0 e o stderr vazio

### Requirement: Instalação no macOS
No job macOS, com a working tree como origem e uma HOME descartável, a 1.ª corrida do instalador como utilizador normal, com `--yes` e `--profile server`, SHALL terminar com exit 0 e deixar o antidote, os bundles estáticos, as ferramentas do perfil (do Homebrew) e os symlinks de `~/.zshrc`, `~/.config/starship.toml` e `~/.tmux.conf`. O `zsh -i -c exit` SHALL terminar com exit 0 e o stderr vazio. Uma 2.ª corrida SHALL ser idempotente.

#### Scenario: Primeira instalação no macOS
- **WHEN** o instalador corre no runner macOS numa HOME vazia
- **THEN** termina com exit 0, os ficheiros e symlinks exigidos existem, nada é escrito em `~/.local/bin` e o `zsh -i -c exit` termina com exit 0 e o stderr vazio

#### Scenario: Segunda corrida no macOS
- **WHEN** o instalador corre segunda vez na mesma HOME
- **THEN** termina com exit 0, não há backups novos e o estado, os symlinks, os bundles e o `~/.gitconfig` ficam iguais

#### Scenario: Reprodução num Mac
- **WHEN** um developer corre o mesmo script de teste num Mac com Homebrew
- **THEN** obtém o mesmo resultado que o job macOS, sem alterar a sua própria `~/.zshrc`
