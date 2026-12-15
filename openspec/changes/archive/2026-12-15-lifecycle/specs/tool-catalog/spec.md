# Spec Delta

## ADDED Requirements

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
