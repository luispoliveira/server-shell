# tool-catalog Specification

## Purpose

Define como o instalador instala as ferramentas do catálogo: de onde vem cada uma em cada sistema, a versão mínima, a verificação de releases com sha256 fixado, os nomes do Debian, o que acontece quando não há forma de instalar, e o script que fixa versões novas.

## Requirements

### Requirement: Catálogo de ferramentas
O repositório SHALL ter um catálogo com uma entrada por ferramenta: nome, perfis, pacote apt e versão mínima, pacote brew, versão da release, URL e caminho do binário por arquitetura (x86_64 e aarch64), sha256 por arquitetura e descrição. Cada entrada SHALL ser um componente selecionável, com o mesmo tratamento que os de `components/`.

#### Scenario: Ferramenta do catálogo selecionável
- **WHEN** se corre `server-shell install --with ripgrep`
- **THEN** o ripgrep é instalado como qualquer outro componente e fica registado no estado

#### Scenario: Entrada mal formada
- **WHEN** uma entrada do catálogo tem um sha256 que não são 64 carateres hexadecimais, ou um perfil desconhecido
- **THEN** o teste do catálogo falha e nomeia a ferramenta

### Requirement: Origem por sistema
No macOS, uma ferramenta do catálogo SHALL ser instalada pelo Homebrew. Em Debian/Ubuntu, SHALL vir do apt quando há privilégios e o pacote existe numa versão ≥ à mínima. Caso contrário, SHALL vir da release fixada, instalada em `~/.local/bin`. Uma entrada sem pacote apt (como o `yq`) SHALL NOT usar o apt.

#### Scenario: Debian 13 como root
- **WHEN** se instala o perfil `server` como root em Debian 13
- **THEN** o ripgrep, o fd e o bat vêm do apt e nenhum binário deles é descarregado para `~/.local/bin` (lá ficam só os symlinks `fd` e `bat` do requisito "Nomes do Debian")

#### Scenario: fzf antigo no apt
- **WHEN** se instala o fzf como root em Ubuntu 24.04, onde o apt tem o fzf 0.44 e a mínima é 0.48
- **THEN** o fzf da release fica em `~/.local/bin` e o `fzf --version` no zsh interativo é ≥ 0.48

#### Scenario: Sem privilégios
- **WHEN** um utilizador sem root nem `sudo` instala o perfil `server`
- **THEN** nenhum comando do apt corre, e as ferramentas com release ficam em `~/.local/bin`

#### Scenario: yq
- **WHEN** se instala o `yq` em Debian/Ubuntu, mesmo como root
- **THEN** vem da release (o `yq` 4.x em Go) e o pacote apt `yq` não é instalado

### Requirement: Ferramenta já presente
Uma ferramenta SHALL contar como instalada quando o seu comando existe no `PATH` e, se tiver versão mínima, a versão desse comando é ≥ à mínima. Uma ferramenta presente numa versão abaixo da mínima SHALL ser instalada a partir da release, em `~/.local/bin`, sem remover a versão existente.

#### Scenario: fzf 0.44 instalado por um administrador
- **WHEN** o `/usr/bin/fzf` é a versão 0.44 e o `install` corre sem privilégios
- **THEN** o fzf da release fica em `~/.local/bin`, o `/usr/bin/fzf` fica intocado e o zsh interativo usa o de `~/.local/bin`

### Requirement: Release verificada
Antes de instalar o binário de uma release, o instalador SHALL verificar o sha256 do ficheiro descarregado contra o valor fixado no catálogo para a arquitetura da máquina. Se não corresponder, SHALL NOT instalar nada dessa ferramenta. Nunca SHALL executar um script remoto.

#### Scenario: Checksum errado
- **WHEN** o sha256 do ficheiro descarregado não corresponde ao do catálogo
- **THEN** a ferramenta não é instalada, é listada como saltada com o motivo, e nenhum binário seu fica em `~/.local/bin`

### Requirement: Nomes do Debian
Quando o apt instala o fd ou o bat com o nome do Debian (`fdfind`, `batcat`), o instalador SHALL criar em `~/.local/bin` os symlinks `fd` e `bat` para esses comandos.

#### Scenario: fd e bat em Debian
- **WHEN** o fd e o bat são instalados pelo apt em Debian 13
- **THEN** os comandos `fd` e `bat` funcionam no zsh interativo

### Requirement: Componentes saltados
Quando um componente não pode ser instalado (sem privilégios e sem release, download ou verificação falhados, ou arquivo zip sem `unzip`), o instalador SHALL saltá-lo, continuar com os outros e, no fim, listar cada componente saltado com o motivo. Um componente saltado SHALL NOT ficar registado no estado. O exit SHALL ser 0 se só houver componentes saltados.

#### Scenario: tmux sem privilégios
- **WHEN** um utilizador sem root nem `sudo`, numa máquina sem tmux, corre `server-shell install --profile server`
- **THEN** o exit é 0, o output lista o tmux como saltado com o motivo, o estado não tem a entrada `component` do tmux e as outras ferramentas ficam instaladas

### Requirement: Fixar versões
O repositório SHALL ter um script de manutenção que, dado o nome de uma ferramenta do catálogo e uma versão, descarrega a release das duas arquiteturas e imprime a entrada do catálogo com os sha256 calculados. O script SHALL NOT alterar o catálogo.

#### Scenario: Fixar uma versão nova
- **WHEN** se corre o script de pin para o fzf e uma versão publicada
- **THEN** imprime a entrada do fzf com essa versão e os sha256 de x86_64 e aarch64, e o catálogo fica igual

### Requirement: Release na versão fixada
Uma ferramenta registada com origem `release` SHALL ser reinstalada a partir da release fixada, com o sha256 verificado, quando a versão registada no estado é diferente da versão fixada no catálogo. A comparação SHALL NOT depender do `--version` da ferramenta. As origens `present`, `apt` e `brew` SHALL NOT ser atualizadas pelo instalador.

#### Scenario: Versão fixada nova
- **WHEN** o fzf foi instalado da release na versão 0.55, o catálogo passa a fixar a 0.56 e se corre `server-shell update`
- **THEN** o `~/.local/bin/fzf --version` passa a indicar 0.56 e o estado regista a 0.56

#### Scenario: --version diferente da release
- **WHEN** a release fixada do sd é a 1.1.0, o seu `--version` indica 1.0.0 e o `install` corre uma 2.ª vez
- **THEN** o sd não é descarregado de novo

#### Scenario: Ferramenta do apt
- **WHEN** o ripgrep foi instalado pelo apt e se corre `server-shell update`
- **THEN** nenhum comando do gestor de pacotes é executado para o ripgrep

### Requirement: Release em árvore
Uma entrada do catálogo SHALL poder marcar a sua release como árvore, para uma ferramenta cujo binário precisa dos ficheiros que vêm ao lado dele. Nesse caso, depois de verificar o sha256, o instalador SHALL copiar a diretoria da release que contém o binário para `~/.local/lib/<nome>` e ligar `~/.local/bin/<comando>` por symlink ao binário dentro dela. As entradas sem a marca SHALL continuar a instalar só o binário.

#### Scenario: Release em árvore instalada
- **WHEN** o neovim é instalado da release
- **THEN** existe `~/.local/lib/neovim/share/nvim/runtime`, o `~/.local/bin/nvim` é um symlink para `~/.local/lib/neovim/bin/nvim` e o estado regista a origem `release` com a versão fixada

#### Scenario: Entrada sem a marca
- **WHEN** o fzf é instalado da release
- **THEN** o `~/.local/bin/fzf` é um ficheiro executável, não um symlink, e nada do fzf fica em `~/.local/lib`

#### Scenario: Versão fixada nova numa árvore
- **WHEN** o neovim foi instalado da release numa versão, o catálogo passa a fixar outra e se corre `server-shell update`
- **THEN** a `~/.local/lib/neovim` só tem a árvore da versão nova, o `nvim --version` indica essa versão e o estado regista-a

#### Scenario: Checksum errado numa árvore
- **WHEN** o sha256 da release em árvore descarregada não corresponde ao do catálogo
- **THEN** a ferramenta é listada como saltada, e nem `~/.local/lib/<nome>` nem `~/.local/bin/<comando>` são criados ou alterados

#### Scenario: Pin de uma release em árvore
- **WHEN** se corre o script de pin para o neovim e uma versão publicada
- **THEN** imprime a entrada com a marca de árvore, a versão nova e os sha256 das duas arquiteturas, e o catálogo fica igual
