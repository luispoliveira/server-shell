## ADDED Requirements

### Requirement: Ambiente do servidor na instalação
O `install` SHALL gravar o ambiente do servidor numa linha `SERVER_SHELL_ENV=<nome>` do `~/.env`, trocando uma linha `SERVER_SHELL_ENV=` ou `export SERVER_SHELL_ENV=` existente ou acrescentando-a (criado com modo 600 se não existir). O nome SHALL ter só letras, dígitos, `.`, `_` e `-`. O `uninstall` não mexe no `~/.env`.

#### Scenario: Flag sem terminal
- **WHEN** `server-shell install --env prod` corre sem terminal e o `~/.env` não existe
- **THEN** o `~/.env` fica com a linha `SERVER_SHELL_ENV=prod` e modo 600

#### Scenario: Upsert
- **WHEN** o `~/.env` tem `API_KEY=x` e `export SERVER_SHELL_ENV=dev`, e corre `install --env prod`
- **THEN** o `~/.env` tem `API_KEY=x` e uma só linha `SERVER_SHELL_ENV=prod`, sem backup

#### Scenario: Env var
- **WHEN** corre `SERVER_SHELL_ENV=staging server-shell install` sem terminal
- **THEN** o `~/.env` fica com `SERVER_SHELL_ENV=staging`

#### Scenario: A flag ganha
- **WHEN** corre `SERVER_SHELL_ENV=staging server-shell install --env prod`
- **THEN** o `~/.env` fica com `SERVER_SHELL_ENV=prod`

#### Scenario: Nome inválido
- **WHEN** corre `install --env 'prod;rm'`
- **THEN** sai com exit ≠ 0 antes de instalar seja o que for, com uma mensagem que nomeia o valor, e o `~/.env` não muda

#### Scenario: Sem terminal nem valor
- **WHEN** o `install` corre sem terminal, sem `--env` e sem `SERVER_SHELL_ENV`
- **THEN** o `~/.env` não é criado nem alterado

### Requirement: Pergunta do ambiente
Num terminal, sem `--env`, sem `SERVER_SHELL_ENV`, sem `--yes` e quando o `~/.env` não tem `SERVER_SHELL_ENV`, o `install` SHALL perguntar no fim, depois de instalar: `1) nenhum 2) prod 3) staging 4) dev 5) outro`, com Enter = nenhum. Com `5` pede o nome, e um nome inválido pede de novo. Nenhum, ou o fim do input, deixa o `~/.env` como está. O `update` nunca pergunta, e o `--env`/`SERVER_SHELL_ENV` não esconde o menu de componentes.

#### Scenario: Escolher prod
- **WHEN** o `install --profile server` corre num terminal e a resposta à pergunta do ambiente é `2`
- **THEN** o `~/.env` fica com `SERVER_SHELL_ENV=prod`

#### Scenario: Outro
- **WHEN** a resposta é `5` e depois `cliente-x`
- **THEN** o `~/.env` fica com `SERVER_SHELL_ENV=cliente-x`

#### Scenario: Nenhum
- **WHEN** a resposta é Enter
- **THEN** o `~/.env` não é criado nem alterado e o `install` termina com exit 0

#### Scenario: Fim do input
- **WHEN** o input do terminal acaba (Ctrl-D) na pergunta do ambiente
- **THEN** o `~/.env` não é criado nem alterado e o `install` termina com exit 0 (sem teste automático: num pty de `script(1)` o fim do input não chega ao `/dev/tty`; ver design)

#### Scenario: Já definido
- **WHEN** o `~/.env` já tem `SERVER_SHELL_ENV=dev` e o `install` corre num terminal
- **THEN** a pergunta do ambiente não aparece

#### Scenario: --yes
- **WHEN** o `install --yes` corre num terminal sem `SERVER_SHELL_ENV` no `~/.env`
- **THEN** a pergunta do ambiente não aparece e o `~/.env` não muda
