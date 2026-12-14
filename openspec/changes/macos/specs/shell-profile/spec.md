## MODIFIED Requirements

### Requirement: PATH
O perfil SHALL pôr `~/.local/bin`, `~/bin` e `~/.yarn/bin` à frente do `PATH`. Antes disso, quando o `brew` não está no `PATH` e existe `/opt/homebrew/bin/brew` ou `/usr/local/bin/brew` (por esta ordem), SHALL carregar o ambiente do Homebrew com o `brew shellenv` desse executável.

#### Scenario: starship em ~/.local/bin
- **WHEN** o starship foi instalado em `~/.local/bin`
- **THEN** o zsh interativo encontra-o sem configuração extra

#### Scenario: Homebrew fora do PATH
- **WHEN** o `/opt/homebrew/bin/brew` existe e o zsh interativo arranca com um `PATH` sem `/opt/homebrew/bin`
- **THEN** o ambiente do `brew shellenv` fica carregado e `~/.local/bin` continua à frente das pastas do Homebrew

#### Scenario: Sem Homebrew
- **WHEN** nenhum dos dois caminhos do `brew` existe (ex. Debian/Ubuntu)
- **THEN** o perfil não corre nenhum `brew` e o arranque não escreve no stderr
