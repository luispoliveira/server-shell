## MODIFIED Requirements

### Requirement: Sistemas suportados
O instalador SHALL suportar Debian, Ubuntu e macOS. Noutro sistema, SHALL terminar com exit ≠ 0 e o nome do sistema detetado.

#### Scenario: macOS
- **WHEN** o `install` corre em macOS com Homebrew, como utilizador normal
- **THEN** a instalação prossegue e termina com exit 0

#### Scenario: Sistema não suportado
- **WHEN** o `install` corre num sistema cujo `/etc/os-release` tem `ID=alpine`
- **THEN** termina com exit ≠ 0 antes de alterar ficheiros, e a mensagem nomeia `alpine`

### Requirement: Privilégios
Em Debian/Ubuntu, o instalador SHALL usar o gestor de pacotes diretamente quando corre como root, e com `sudo` quando não é root e o `sudo` existe. Sem root e sem `sudo`, SHALL NOT instalar pacotes do sistema. No macOS, SHALL usar o Homebrew como o utilizador atual, nunca com `sudo`.

#### Scenario: Utilizador sem sudo
- **WHEN** o `install` corre como utilizador não-root numa máquina Debian/Ubuntu sem `sudo`
- **THEN** nenhum comando do gestor de pacotes é executado

### Requirement: Componente zsh
Em Debian/Ubuntu, o instalador SHALL instalar o `zsh` pelo gestor de pacotes quando falta e há privilégios. Se o `zsh` falta e não há privilégios, SHALL terminar com exit ≠ 0 e uma mensagem que diz como instalar o zsh. No macOS, SHALL usar o zsh do sistema e não instalar nenhum zsh.

#### Scenario: zsh em falta como root
- **WHEN** o `install` corre como root numa imagem sem `zsh`
- **THEN** o `zsh` fica instalado

#### Scenario: zsh em falta sem privilégios
- **WHEN** o `install` corre sem root, sem `sudo` e sem `zsh`
- **THEN** termina com exit ≠ 0 e a mensagem indica que o zsh tem de ser instalado por um administrador

#### Scenario: zsh no macOS
- **WHEN** o `install` corre em macOS
- **THEN** nenhum zsh é instalado pelo Homebrew e o shell de login proposto ao `chsh` é o `/bin/zsh`

### Requirement: Componente starship
Em Debian/Ubuntu, o instalador SHALL instalar o starship pelo gestor de pacotes quando o pacote existe e há privilégios. Caso contrário, SHALL descarregar a release do GitHub numa versão fixada, verificar o sha256 e instalá-la em `~/.local/bin`. No macOS, SHALL instalá-lo com o Homebrew. Nunca SHALL executar um script remoto.

#### Scenario: Ubuntu 24.04 como root
- **WHEN** o `install` corre como root em Ubuntu 24.04, onde o apt não tem `starship`
- **THEN** o starship da release fixada fica em `~/.local/bin/starship`

#### Scenario: Checksum errado
- **WHEN** o sha256 do tarball descarregado não corresponde ao fixado
- **THEN** o instalador termina com exit ≠ 0 e nenhum binário do starship é instalado

#### Scenario: starship no macOS
- **WHEN** o `install` corre em macOS sem starship
- **THEN** o starship fica instalado pelo Homebrew e nada é escrito em `~/.local/bin`

## ADDED Requirements

### Requirement: Homebrew obrigatório no macOS
No macOS, antes de alterar ficheiros, o instalador SHALL procurar o `brew` no `PATH`, em `/opt/homebrew/bin/brew` e em `/usr/local/bin/brew`. Se não o encontrar, SHALL terminar com exit ≠ 0 e uma mensagem que diz que o Homebrew é necessário e como o instalar. SHALL NOT instalar o Homebrew. Se o encontrar fora do `PATH`, SHALL usá-lo a partir desse caminho.

#### Scenario: macOS sem Homebrew
- **WHEN** o `install` corre em macOS sem `brew` em nenhum dos três sítios
- **THEN** termina com exit ≠ 0, a mensagem nomeia o Homebrew e nenhum ficheiro é alterado

#### Scenario: brew fora do PATH
- **WHEN** o `install` corre em macOS com `/opt/homebrew/bin/brew` mas sem essa pasta no `PATH`
- **THEN** a instalação usa esse `brew` e termina com exit 0

### Requirement: Sem root no macOS
No macOS, o instalador SHALL terminar com exit ≠ 0 antes de alterar ficheiros quando corre como root, com uma mensagem que pede para correr como o utilizador normal.

#### Scenario: macOS como root
- **WHEN** o `install` corre em macOS com `id -u` igual a 0
- **THEN** termina com exit ≠ 0, a mensagem pede um utilizador não-root e nenhum ficheiro é alterado
