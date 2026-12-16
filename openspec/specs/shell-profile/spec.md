# shell-profile Specification

## Purpose

Define o comportamento do zsh depois da instalação: plugins, histórico, prompt, locale, PATH, overrides locais e os aliases e funções pessoais que o perfil mantém.

## Requirements

### Requirement: Plugins carregados
O zsh interativo SHALL carregar, a partir do bundle estático do antidote, o `lib/` e os plugins `git` e `docker` do oh-my-zsh (sem o framework), mais `zsh-autosuggestions`, `zsh-syntax-highlighting` e `zsh-completions`. Quando os componentes `fzf-tab` e `zsh-history-substring-search` estão instalados, SHALL carregá-los a partir de um 2.º bundle estático, depois do `compinit`.

#### Scenario: Aliases git do oh-my-zsh
- **WHEN** um zsh interativo arranca depois da instalação
- **THEN** o alias `gst` existe e expande para `git status`

#### Scenario: Sem oh-my-zsh como framework
- **WHEN** um zsh interativo arranca
- **THEN** o `oh-my-zsh.sh` não é carregado e a variável `ZSH` não aponta para `~/.oh-my-zsh`

#### Scenario: fzf-tab e history-substring-search
- **WHEN** um zsh interativo arranca depois de instalar o perfil `server`
- **THEN** o widget `history-substring-search-up` existe, o fzf-tab está ativo e o stderr fica vazio

#### Scenario: Perfil minimal
- **WHEN** um zsh interativo arranca depois de instalar só o perfil `minimal`
- **THEN** nenhum desses dois plugins é carregado e o stderr fica vazio

### Requirement: Arranque limpo
Um zsh interativo SHALL arrancar e sair (`zsh -i -c exit`) com exit 0 e sem output no stderr.

#### Scenario: Arranque numa imagem slim
- **WHEN** se corre `zsh -i -c exit` numa imagem Debian/Ubuntu `-slim` sem o locale `en_US.UTF-8` gerado
- **THEN** o exit é 0 e o stderr fica vazio

### Requirement: Histórico persistente
O histórico de comandos SHALL ser guardado em ficheiro e partilhado entre sessões abertas (`share_history`, `inc_append_history`).

#### Scenario: Histórico em ficheiro e partilhado
- **WHEN** um zsh interativo arranca com o perfil
- **THEN** o `HISTFILE` está definido, o `SAVEHIST` é maior que 0 e as opções `share_history` e `inc_append_history` estão ligadas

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

### Requirement: Cores do prompt
Quando o utilizador é root, o nome de utilizador SHALL aparecer a vermelho e bold, e, nos outros casos, a verde. Quando o último comando falhou, o `$` SHALL aparecer a vermelho. As cores SHALL ser códigos de cor do terminal, sem depender de fontes especiais.

#### Scenario: Root
- **WHEN** o prompt é renderizado como root
- **THEN** o nome `root` vem com os códigos de vermelho e bold

#### Scenario: Comando falhado
- **WHEN** o último comando terminou com exit ≠ 0
- **THEN** o `$` vem com o código de vermelho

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

### Requirement: Locale
O perfil SHALL exportar `LANG` e `LC_ALL` como `en_US.UTF-8` quando esse locale aparece em `locale -a`, e como `C.UTF-8` nos outros casos.

#### Scenario: Locale en_US gerado
- **WHEN** `locale -a` lista `en_US.utf8`
- **THEN** `LC_ALL` é `en_US.UTF-8`

#### Scenario: Locale en_US em falta
- **WHEN** `locale -a` não lista `en_US.utf8`
- **THEN** `LC_ALL` é `C.UTF-8`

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

### Requirement: Overrides locais
O perfil SHALL carregar `~/.env` se existir e, no fim de tudo, `~/.zshrc.local` se existir, para que este possa redefinir qualquer coisa do perfil.

#### Scenario: Override de alias
- **WHEN** o `~/.zshrc.local` define `alias gst='git status -sb'`
- **THEN** no zsh interativo o `gst` expande para `git status -sb`

#### Scenario: Sem ficheiros locais
- **WHEN** nem `~/.env` nem `~/.zshrc.local` existem
- **THEN** o zsh arranca sem erros

### Requirement: Aliases e funções pessoais
O perfil SHALL manter os aliases `us-main`, `us-master` e `us-develop`, e as funções `instructor` e `rename-master`, com o mesmo comportamento do perfil anterior. A função `instructor` SHALL pôr o prompt em `$ ` e desligar as autosuggestions. Com a variável `INSTRUCTOR` definida, o modo instrutor SHALL ficar ativo ao arrancar.

#### Scenario: Modo instrutor por variável
- **WHEN** um zsh interativo arranca com `INSTRUCTOR=1`
- **THEN** o prompt é `$ ` e as autosuggestions estão desligadas

### Requirement: Integração das ferramentas
O `.zshrc` SHALL ativar, cada um só quando o comando existe: o `fzf --zsh` (atalhos Ctrl-R e Ctrl-T), o `zoxide init zsh` (comando `z`), o `atuin init zsh`, o `mise activate zsh` (runtimes do mise no `PATH`) e os aliases `ll`, `la` e `lt` com o eza (sem eza ficam os do oh-my-zsh). SHALL NOT substituir `ls`, `cat`, `find`, `grep` nem `cd` por estas ferramentas.

#### Scenario: Ferramentas instaladas
- **WHEN** um zsh interativo arranca depois de instalar o perfil `server`
- **THEN** o comando `z` existe, o alias `ll` usa o eza, o Ctrl-R está ligado ao widget do fzf, e `ls` e `cat` não chamam o eza nem o bat

#### Scenario: Ferramentas ausentes
- **WHEN** um zsh interativo arranca sem fzf, zoxide, atuin, mise nem eza
- **THEN** termina com o stderr vazio, `z` não existe e `ll`, `la` e `lt` não usam o eza

#### Scenario: mise ativado
- **WHEN** um zsh interativo arranca com o mise instalado e os runtimes de `profile/mise.toml` instalados
- **THEN** `command -v node` aponta para um caminho dentro de `~/.local/share/mise` e o stderr do arranque está vazio

#### Scenario: Arranque offline com o mise
- **WHEN** um zsh interativo arranca sem rede com o mise instalado
- **THEN** termina com exit 0 e o stderr vazio
