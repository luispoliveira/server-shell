## MODIFIED Requirements

### Requirement: Matriz de distros-alvo
O CI SHALL testar o instalador em Debian 13, Ubuntu 24.04 e Ubuntu 26.04, cada um num job independente, e em macOS num job `macos-latest` com o Homebrew do runner. Basta um job falhar para o CI falhar. O Ubuntu 22.04 e o Alpine SHALL ficar fora da matriz.

#### Scenario: Falha numa só distro
- **WHEN** o instalador passa em Debian 13 e Ubuntu 26.04 mas falha em Ubuntu 24.04
- **THEN** o CI falha e o job de Ubuntu 24.04 aparece como falhado

#### Scenario: Falha só no macOS
- **WHEN** o instalador passa nas três distros mas falha em macOS
- **THEN** o CI falha e o job macOS aparece como falhado

## ADDED Requirements

### Requirement: Instalação no macOS
No job macOS, com a working tree como origem e uma HOME descartável, a 1.ª corrida do instalador como utilizador normal e com `--yes` (sem perguntas, haja ou não terminal) SHALL terminar com exit 0 e deixar o antidote, o bundle estático, o starship (do Homebrew) e os symlinks de `~/.zshrc` e `~/.config/starship.toml`. O `zsh -i -c exit` SHALL terminar com exit 0 e o stderr vazio. Uma 2.ª corrida SHALL ser idempotente.

#### Scenario: Primeira instalação no macOS
- **WHEN** o instalador corre no runner macOS numa HOME vazia
- **THEN** termina com exit 0, os ficheiros e symlinks exigidos existem e o `zsh -i -c exit` termina com exit 0 e o stderr vazio

#### Scenario: Segunda corrida no macOS
- **WHEN** o instalador corre segunda vez na mesma HOME
- **THEN** termina com exit 0, não há backups novos e o estado, os symlinks e o bundle ficam iguais

#### Scenario: Reprodução num Mac
- **WHEN** um developer corre o mesmo script de teste num Mac com Homebrew
- **THEN** obtém o mesmo resultado que o job macOS, sem alterar a sua própria `~/.zshrc`
