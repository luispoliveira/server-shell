## MODIFIED Requirements

### Requirement: Prompt
O prompt SHALL ter a forma `[user@host] dir (branch) $ `, só com carateres ASCII. `dir` é o diretório atual ao estilo fish: cada diretório pai reduzido à 1.ª letra e o último inteiro, com `~` para a home (`/var/log` → `/v/log`). `(branch)` só aparece dentro de um repositório git, seguido de ` *` quando há alterações por commitar. O `$` é sempre o mesmo, root ou não.

#### Scenario: Fora de um repositório
- **WHEN** o diretório atual é `/var/log`, fora de um repositório git, como utilizador `deploy` na máquina `web1`
- **THEN** o prompt, sem códigos de cor, é `[deploy@web1] /v/log $ `

#### Scenario: Caminho na home
- **WHEN** o diretório atual é `~/workspace/app`
- **THEN** o `dir` do prompt é `~/w/app`

#### Scenario: Raiz e home
- **WHEN** o diretório atual é `/` ou a home
- **THEN** o `dir` do prompt é `/` ou `~`, respetivamente

#### Scenario: Repositório com alterações
- **WHEN** o diretório atual é um repositório no branch `main` com alterações por commitar
- **THEN** o prompt, sem códigos de cor, contém `(main *)` antes do `$`

#### Scenario: Só ASCII
- **WHEN** o prompt é renderizado em qualquer estado (root, erro, ambiente, duração, jobs, repositório limpo, com alterações, ahead/behind, merge ou rebase a meio)
- **THEN** não contém carateres fora de ASCII

## ADDED Requirements

### Requirement: Ambiente do servidor no prompt
Quando a variável `SERVER_SHELL_ENV` está definida e não vazia (tipicamente no `~/.env`), o prompt SHALL mostrar o seu valor em maiúsculas depois do host, dentro dos parênteses retos, separado por um espaço. Os valores `prod` e `production`, sem distinguir maiúsculas, SHALL aparecer a vermelho e bold; qualquer outro valor a amarelo. Sem a variável, o prompt não muda.

#### Scenario: Produção
- **WHEN** o `~/.env` tem `SERVER_SHELL_ENV=prod`, como `deploy` na máquina `web1`, em `/var/log`
- **THEN** o prompt, sem códigos de cor, é `[deploy@web1 PROD] /v/log $ ` e `PROD` vem com os códigos de vermelho e bold

#### Scenario: Outro ambiente
- **WHEN** o `~/.env` tem `SERVER_SHELL_ENV=staging`
- **THEN** o prompt contém `STAGING]` e `STAGING` vem com o código de amarelo

#### Scenario: Sem ambiente
- **WHEN** `SERVER_SHELL_ENV` não está definida ou está vazia
- **THEN** o prompt é igual ao de um servidor sem esta funcionalidade (`[deploy@web1] /v/log $ `)

### Requirement: Feedback do último comando
Entre o `dir`/`(branch)` e o `$`, o prompt SHALL mostrar, por esta ordem e só quando se aplicam: `[N]` a vermelho quando o último comando terminou com exit N ≠ 0; `took <duração>` quando o último comando demorou 5 s ou mais; `%N` quando há N ≥ 1 jobs em background. Cada elemento é seguido de um espaço.

#### Scenario: Comando falhado
- **WHEN** o último comando terminou com exit 130, em `/var/log`
- **THEN** o prompt, sem códigos de cor, termina em `/v/log [130] $ `

#### Scenario: Comando lento
- **WHEN** o último comando demorou 6 s
- **THEN** o prompt contém `took 6s` antes do `$`

#### Scenario: Comando rápido
- **WHEN** o último comando demorou menos de 5 s e terminou com exit 0, sem jobs
- **THEN** o prompt não contém `took`, `[` depois do `dir` nem `%`

#### Scenario: Jobs em background
- **WHEN** há 1 job em background
- **THEN** o prompt contém `%1` antes do `$`

### Requirement: Estado do git no prompt
Dentro dos parênteses do branch, depois do ` *`, o prompt SHALL mostrar a diferença para o upstream (` +N` com N commits por enviar, ` -N` com N por receber, ` +N -M` quando divergiu) e, quando há uma operação a meio, o seu estado (` MERGING`, ` REBASING n/m`, …). Sem upstream ou em dia, e sem operação a meio, os parênteses ficam como hoje.

#### Scenario: Commits por enviar
- **WHEN** o branch `main` tem 2 commits que o upstream não tem e nenhum por receber
- **THEN** o prompt contém `(main +2)`

#### Scenario: Commits por receber
- **WHEN** o branch `main` tem 1 commit por receber e nenhum por enviar
- **THEN** o prompt contém `(main -1)`

#### Scenario: Divergiu
- **WHEN** o branch `main` tem 2 commits por enviar e 1 por receber
- **THEN** o prompt contém `(main +2 -1)`

#### Scenario: Merge com conflitos
- **WHEN** um `git merge` parou com conflitos no branch `feature`
- **THEN** o prompt contém `(feature * MERGING)`

#### Scenario: Rebase com conflitos
- **WHEN** um `git rebase` de 1 commit parou com conflitos
- **THEN** o prompt contém `* REBASING 1/1)`

#### Scenario: Em dia
- **WHEN** o branch está igual ao upstream e não há operação a meio
- **THEN** os parênteses contêm só o branch (e ` *` se houver alterações)
