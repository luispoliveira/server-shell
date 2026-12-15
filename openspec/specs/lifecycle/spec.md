# lifecycle Specification

## Purpose

Define como se gere uma instalação do server-shell que já existe: atualizar, desinstalar no todo ou por componente, listar o que está instalado e diagnosticar problemas, a partir do comando `server-shell`.

## Requirements

### Requirement: Subcomandos de ciclo de vida
O `bin/server-shell` SHALL aceitar, além de `install`, os subcomandos `update`, `uninstall [nome]`, `list` e `doctor`. Um argumento a mais, ou desconhecido, SHALL mostrar o uso e terminar com exit ≠ 0 sem alterar nada.

#### Scenario: Argumento a mais
- **WHEN** se corre `server-shell list foo`
- **THEN** o uso é mostrado e o exit é ≠ 0, sem alterar nada

### Requirement: Comandos sem instalação
`update`, `uninstall` e `doctor` SHALL terminar com exit ≠ 0, e uma mensagem que diz que não há instalação, quando o ficheiro de estado não existe. O `list` SHALL funcionar sem instalação e mostrar tudo como não instalado.

#### Scenario: uninstall numa máquina limpa
- **WHEN** se corre `server-shell uninstall` sem `~/.local/state/server-shell/state`
- **THEN** termina com exit ≠ 0, a mensagem indica que não há instalação e nenhum ficheiro é alterado

### Requirement: update atualiza o clone
O `update` SHALL fazer `git pull --ff-only` no clone e só depois aplicar a versão nova do instalador. Se o pull falhar, SHALL terminar com exit ≠ 0 e o caminho do clone, sem instalar nem remover nada.

#### Scenario: Clone com alterações locais
- **WHEN** o clone tem alterações locais e se corre `server-shell update`
- **THEN** termina com exit ≠ 0, a mensagem tem o caminho do clone e o ficheiro de estado fica igual

### Requirement: update só aplica o instalado
O `update` SHALL instalar e configurar só os componentes registados no estado. SHALL NOT acrescentar componentes de nenhum perfil nem fazer perguntas, e SHALL comportar-se como uma corrida sem terminal: não corre `chsh` e não move o `~/.oh-my-zsh`.

#### Scenario: Perfil ganhou uma ferramenta
- **WHEN** o perfil `server` passa a incluir uma ferramenta nova e se corre `server-shell update` numa instalação feita com `--profile server`
- **THEN** a ferramenta nova não é instalada

#### Scenario: Componente excluído na instalação
- **WHEN** a instalação foi feita com `--without starship` e se corre `server-shell update`
- **THEN** o starship continua por instalar

#### Scenario: update num terminal
- **WHEN** se corre `server-shell update` num terminal, com o shell de login diferente do zsh e com `~/.oh-my-zsh`
- **THEN** não aparece nenhuma pergunta, o `chsh` não corre e o `~/.oh-my-zsh` fica como estava

### Requirement: uninstall de um componente
O `uninstall <nome>` SHALL remover um componente selecionável instalado: apaga o binário quando a origem é `release` (e, numa release em árvore, também a árvore em `~/.local/lib/<nome>`), remove a configuração que o instalador lhe ligou (repondo o backup) e tira-o do estado. Para a origem `apt` ou `brew`, SHALL imprimir o comando que remove o pacote, sem o correr. A origem `present` SHALL deixar o binário intocado.

#### Scenario: Ferramenta de release
- **WHEN** o fzf foi instalado da release em `~/.local/bin` e se corre `server-shell uninstall fzf`
- **THEN** o `~/.local/bin/fzf` deixa de existir e o estado deixa de ter o fzf

#### Scenario: Ferramenta de release em árvore
- **WHEN** o neovim foi instalado da release e se corre `server-shell uninstall neovim`
- **THEN** o `~/.local/bin/nvim` e a `~/.local/lib/neovim` deixam de existir e o estado deixa de ter o neovim

#### Scenario: Ferramenta do apt
- **WHEN** o ripgrep foi instalado pelo apt e se corre `server-shell uninstall ripgrep`
- **THEN** o pacote continua instalado, o output inclui o comando `apt-get remove` com o pacote e o estado deixa de ter o ripgrep

#### Scenario: Ferramenta que já existia
- **WHEN** o estado regista o jq com origem `present` e se corre `server-shell uninstall jq`
- **THEN** o comando `jq` continua disponível e o estado deixa de ter o jq

#### Scenario: starship com config anterior
- **WHEN** o starship foi instalado numa máquina com um `~/.config/starship.toml` próprio e se corre `server-shell uninstall starship`
- **THEN** o `~/.config/starship.toml` volta a ser o ficheiro original do utilizador

#### Scenario: delta
- **WHEN** se corre `server-shell uninstall delta`
- **THEN** o `~/.gitconfig` deixa de ter o `include.path` do delta e mantém as outras entradas

#### Scenario: Plugin do zsh
- **WHEN** se corre `server-shell uninstall fzf-tab`
- **THEN** o zsh interativo arranca sem o fzf-tab carregado, com exit 0 e o stderr vazio

### Requirement: uninstall de um componente inválido
O `uninstall <nome>` SHALL terminar com exit ≠ 0, sem alterar nada, quando o nome não é um componente selecionável (incluindo os base, `zsh` e `antidote`), quando o componente não está instalado, ou quando outro componente instalado depende dele. Neste último caso, a mensagem SHALL nomear os dois.

#### Scenario: Dependente instalado
- **WHEN** o fzf e o fzf-tab estão instalados e se corre `server-shell uninstall fzf`
- **THEN** termina com exit ≠ 0, a mensagem nomeia o `fzf` e o `fzf-tab`, e o fzf continua instalado

#### Scenario: Componente base
- **WHEN** se corre `server-shell uninstall zsh`
- **THEN** termina com exit ≠ 0, a mensagem lista os componentes selecionáveis e nada é alterado

#### Scenario: Não instalado
- **WHEN** o dust não está instalado e se corre `server-shell uninstall dust`
- **THEN** termina com exit ≠ 0 e a mensagem indica que o dust não está instalado

### Requirement: uninstall total
O `uninstall` sem nome SHALL remover todos os componentes selecionáveis instalados, pelas regras do uninstall de um componente. SHALL também remover os symlinks, os bundles, o clone do antidote e os symlinks `fd`/`bat` que o instalador criou, e repor os backups registados. No fim, SHALL apagar o clone `~/.local/share/server-shell` e o diretório de estado.

#### Scenario: Instalação numa máquina com .zshrc próprio
- **WHEN** a instalação fez backup de um `~/.zshrc` do utilizador e se corre `server-shell uninstall`
- **THEN** o `~/.zshrc` volta a ser o ficheiro original, e não fica `~/.local/share/server-shell`, `~/.local/state/server-shell`, `~/.local/share/antidote`, `~/.zsh_plugins.zsh`, `~/.zsh_plugins_post.zsh` nem `~/.local/bin/server-shell`

#### Scenario: Pacotes do sistema
- **WHEN** a instalação instalou ferramentas pelo apt e se corre `server-shell uninstall`
- **THEN** os pacotes continuam instalados e o output inclui um comando que os remove

#### Scenario: Ficheiros do utilizador
- **WHEN** existem `~/.env` e `~/.zshrc.local` e se corre `server-shell uninstall`
- **THEN** ambos ficam exatamente como estavam

### Requirement: Reposição de backups
Quando o estado tem vários backups do mesmo caminho, o `uninstall` SHALL repor o mais antigo e listar no output os outros, que ficam no disco. Um caminho que já não é o symlink criado pelo instalador SHALL ficar intocado, com um aviso, e o seu backup não é reposto.

#### Scenario: Dois backups do .zshrc
- **WHEN** o estado tem os backups `~/.zshrc-1700` e `~/.zshrc-1800` e se corre `server-shell uninstall`
- **THEN** o `~/.zshrc` passa a ter o conteúdo de `~/.zshrc-1700`, e o `~/.zshrc-1800` continua no disco e aparece no output

#### Scenario: Symlink substituído pelo utilizador
- **WHEN** o utilizador trocou o symlink `~/.tmux.conf` por um ficheiro seu e se corre `server-shell uninstall tmux`
- **THEN** o `~/.tmux.conf` fica com o conteúdo do utilizador e o output avisa que não foi reposto

### Requirement: Shell de login no uninstall
Quando o estado regista o shell de login anterior e se corre o `uninstall` total, o instalador SHALL perguntar via `/dev/tty` se o deve repor e, só com resposta afirmativa, correr `chsh` com esse shell. Sem terminal, SHALL NOT correr `chsh` e SHALL imprimir o comando para o fazer à mão.

#### Scenario: Sem terminal
- **WHEN** o estado regista `/bin/bash` como shell anterior e se corre `server-shell uninstall` sem terminal
- **THEN** o `chsh` não corre e o output inclui `chsh -s /bin/bash`

#### Scenario: Sem shell registado
- **WHEN** o instalador nunca correu `chsh` e se corre `server-shell uninstall`
- **THEN** não há pergunta nem comando `chsh` no output

### Requirement: list
O `list` SHALL mostrar uma linha por componente selecionável, com o nome, se está instalado e, quando está, a origem e a versão do comando, se a tiver. SHALL NOT alterar nenhum ficheiro.

#### Scenario: Perfil minimal
- **WHEN** a instalação foi feita com o perfil `minimal` e se corre `server-shell list`
- **THEN** a linha do starship o indica como instalado, com origem e versão, e a do fzf como não instalado

### Requirement: doctor
O `doctor` SHALL verificar, sem alterar nada:
- que cada symlink do estado existe e aponta para o clone;
- que cada ferramenta do catálogo instalada está presente numa versão ≥ à mínima;
- que o locale usado pelo `.zshrc` existe.

Cada falha SHALL ser uma linha no output e, havendo alguma, o exit SHALL ser ≠ 0. Um shell de login que não seja o zsh SHALL aparecer como aviso, sem afetar o exit.

#### Scenario: Instalação saudável
- **WHEN** se corre `server-shell doctor` logo após uma instalação completa num container
- **THEN** termina com exit 0

#### Scenario: Symlink partido
- **WHEN** o `~/.config/starship.toml` foi apagado e se corre `server-shell doctor`
- **THEN** termina com exit ≠ 0 e o output nomeia o `~/.config/starship.toml`

#### Scenario: Shell de login não é o zsh
- **WHEN** o shell de login é o bash e o resto está bem
- **THEN** o output tem um aviso sobre o shell de login e o exit é 0

### Requirement: doctor avisa um clone alterado
O `doctor` SHALL avisar quando o clone tem alterações locais, que fazem o `update` parar, nomeando os ficheiros alterados. O aviso SHALL NOT afetar o exit e o `doctor` SHALL NOT alterar o clone.

#### Scenario: Clone com alterações locais
- **WHEN** o `profile/mise.toml` do clone foi alterado através do symlink (por exemplo, com `mise use -g`) e se corre `server-shell doctor`
- **THEN** o output tem um aviso que nomeia `profile/mise.toml` e diz que o `update` vai parar, o exit é 0 e o ficheiro continua alterado

#### Scenario: Clone limpo
- **WHEN** o clone não tem alterações locais e se corre `server-shell doctor`
- **THEN** o output não tem nenhum aviso sobre o clone
