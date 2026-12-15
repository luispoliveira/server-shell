## ADDED Requirements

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
