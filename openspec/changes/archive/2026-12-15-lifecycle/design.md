# Design

## Context

- O `bin/server-shell` só tem o `install`.
- O estado (`~/.local/state/server-shell/state`) é append-only, com linhas separadas por TAB: `component<TAB>nome`, `link<TAB>dest<TAB>src`, `backup<TAB>dest<TAB>bak` e `gitconfig-include<TAB>caminho`. O `state_add` evita duplicar uma linha exatamente igual.
- O que falta no estado para se poder reverter:
  - **A origem da ferramenta.** O `install_tool` devolve 0 também quando a ferramenta já existia (`tool_present`), e a linha `component` fica igual nos dois casos.
  - **O shell anterior.** O `components/zsh.sh` corre `chsh` sem o guardar.
  - **Os ficheiros gerados:** clone do antidote, `~/.zsh_plugins.zsh`, `~/.zsh_plugins_post.zsh` e os symlinks `fd`/`bat` do `debian_name`.
- O `tool_present` compara só com a versão mínima, por isso uma mudança da versão fixada nunca chega a um binário de release.
- O `cmd_install` usa `profile=minimal` quando não há flags, o que faz a corrida repetida acrescentar o starship a quem o excluiu.
- O `install.sh` antigo (antes do commit `4bc8cb5`) instalava o oh-my-zsh por `curl | sh`, com plugins em `~/.oh-my-zsh/custom/plugins` e o tema em `~/.oh-my-zsh/custom/themes`. Escrevia o `~/.zshrc` como ficheiro. O `link_file` do instalador atual já faz backup desse `.zshrc`.

## Goals / Non-Goals

**Goals:**
- O `update`, o `uninstall [nome]`, o `list` e o `doctor`, em POSIX `sh`, no mesmo `bin/server-shell`.
- Um `uninstall` que só desfaz o que o instalador fez, a partir do estado.
- Ler sem erro os estados escritos por versões anteriores.
- Migrar do oh-my-zsh de forma reversível.

**Non-Goals:**
- Remover pacotes apt/brew: o `uninstall` imprime o comando, não o corre.
- Atualizar pacotes do sistema: isso é do `apt upgrade`/`brew upgrade`.
- Um `uninstall` que limpe os backups antigos. Ficam no disco e são listados.
- Verificar fontes no `doctor`: não é detetável num servidor via SSH.
- Seguir o perfil no `update` (ver Decisões).

## Decisions

### Formato do estado

As linhas continuam separadas por TAB e append-only:

```
component<TAB>nome<TAB>origem[<TAB>versão]   # origem: present | apt | brew | release; versão só para release do catálogo
link<TAB>dest<TAB>src
backup<TAB>dest<TAB>bak
file<TAB>caminho                   # ficheiro ou diretório gerado (bundles, antidote e os clones dos plugins, a cache do .zshrc, fd/bat)
shell<TAB>/bin/bash                # shell antes do chsh
gitconfig-include<TAB>caminho
```

- Um componente tem uma só linha. Uma função `state_component NAME ORIGIN` só escreve quando não há linha para esse nome, e a que já existe ganha sempre.
- O `installed()` passa a casar o prefixo `component<TAB>nome` seguido de TAB ou de fim de linha. Assim, as linhas antigas sem origem continuam a contar, e o `component_origin` devolve `present` para elas.
- O `install_tool` passa a pôr `ORIGIN` (`present`, `brew`, `apt`, `release`) no ramo que instala. A base regista o mesmo: o `zsh` fica `apt` se o instalou, senão `present`; o `antidote` fica `release`, porque é um clone de versão fixa.
- Alternativa rejeitada: um ficheiro por componente. Seriam mais ficheiros e mais código para o mesmo resultado.

### Remoção no estado

O estado só cresce, exceto em dois casos:
- o `uninstall <nome>` reescreve-o sem as linhas desse componente (`grep -v` para um `.tmp`, depois `mv`);
- o `uninstall` total apaga o diretório inteiro.

As linhas `link` e `backup` pertencem a um componente através do `dest`. Cada componente sabe o que configura:

| componente | dest | outro |
|---|---|---|
| starship | `~/.config/starship.toml` | |
| tmux | `~/.tmux.conf` | |
| delta | | `gitconfig-include` |
| fd, bat | | `file` `~/.local/bin/fd`, `~/.local/bin/bat` |

A remoção é uma função `unconfigure_NAME` opcional no mesmo `components/NAME.sh`, o espelho do `configure_NAME`. Os plugins (fzf-tab, history-substring-search) não precisam dela: basta voltar a gerar o `~/.zsh_plugins_post.zsh` com o `post_bundle`, porque o componente já saiu do estado.

### Reposição de backups

O `restore DEST` funciona assim:
1. Se o `DEST` é o symlink registado no estado, apaga-o. Se for outra coisa, avisa e não repõe nada.
2. Repõe com `mv` o primeiro `backup<TAB>DEST` do estado, que por ser append-only é o mais antigo. Dois backups do mesmo caminho no mesmo segundo não colidem: o `backup_name` acrescenta `.<n>` ao segundo (`~/.zshrc-<epoch>.1`).
3. Imprime os outros backups do mesmo `DEST`.

### update

O `update` faz `git -C "$ROOT" pull --ff-only` e depois `exec sh "$ROOT/bin/server-shell" install --installed-only`.

O `exec` garante que é o código novo que reaplica o estado. A flag `--installed-only` é interna e não está documentada: seleção vazia mais o que está instalado, sem menu e sem perguntas. Exporta `SERVER_SHELL_NO_TTY=1`, que o `zsh.sh` e a migração do oh-my-zsh tratam como "sem terminal".

Alternativa rejeitada: uma função `cmd_update` no mesmo processo. Correria o código antigo, já carregado em memória, contra o catálogo novo.

### Perfil por defeito só na 1.ª instalação

No `cmd_install`, o perfil é `minimal` quando não é dado nem há estado, e vazio quando há estado. O `validate` aceita o perfil vazio só nesse caso: um `--profile ""` explícito continua a ser um erro. O menu continua a perguntar o perfil, porque é escolha explícita.

O `update` passa a ser o mesmo que uma corrida sem flags e sem terminal numa máquina instalada; o `--installed-only` só acrescenta a garantia de que não há menu.

### Release na versão fixada

No `install_tool`, antes do `tool_present`: se a origem registada é `release` e a versão registada no estado for diferente de `c_version`, salta o `tool_present` e vai direto ao ramo da release. Depois de instalar, a versão do estado passa a `c_version`.

A versão vem do estado e não do `--version`, porque há releases cujo binário reporta outra versão: a release do sd 1.1.0 diz `sd 1.0.0`, e seria reinstalada em todas as corridas. Uma linha `release` sem versão conta como desatualizada e é reinstalada uma vez.

Uma falha (download, checksum) deixa o binário antigo, porque o `install -m` só corre depois do sha256 bater, e lista a ferramenta em `skipped`.

### uninstall total: ordem

1. Os componentes selecionáveis instalados, com os dependentes antes das dependências, por ordem inversa da instalação (os que têm `DEPENDS` primeiro).
2. O `~/.zshrc`, o `~/.local/bin/server-shell` e o backup do `~/.oh-my-zsh`, pela regra de reposição.
3. As linhas `file` (bundles, antidote) com `rm -rf`, mas só dentro de `$HOME`, como proteção contra um estado corrompido.
4. A pergunta do `chsh`, quando há linha `shell` e o shell de login atual é diferente do registado (se já for o mesmo, não há nada a repor).
5. Os comandos apt/brew agregados (`sudo apt-get remove a b`, `brew uninstall a b`), só com as origens `apt`/`brew` dos componentes selecionáveis. O `zsh` nunca entra, porque o utilizador pode usá-lo fora do server-shell.
6. O `rm -rf` do diretório de estado e do clone, por esta ordem, como última ação. O `sh` já tem o script aberto, por isso apagar o ficheiro não interrompe a execução em Linux nem em macOS.

O `uninstall` não pede confirmação: escrever o comando é a confirmação. A única pergunta é a do `chsh`, que pede a password e segue a regra do install.

### Dependentes no uninstall de um componente

O `uninstall X` percorre os componentes instalados. Se algum tem `X` no seu `DEPENDS`, falha com `X is needed by Y; uninstall Y first`. Não há cascata.

### Migração do oh-my-zsh

Um passo `migrate_omz` no `cmd_install`, depois da base e antes do `link_file ~/.zshrc`:
- Com `~/.oh-my-zsh` e `--yes`, ou com terminal e resposta `y`: `mv` para `~/.oh-my-zsh-<epoch>` e regista `backup<TAB>~/.oh-my-zsh<TAB>…`.
- Sem terminal e sem `--yes`: só um `log` com o aviso.

A reposição usa a mesma regra dos outros backups, o que dá a simetria: o `.zshrc` do oh-my-zsh e o `~/.oh-my-zsh` voltam juntos.

### list e doctor

O `list` mostra uma linha por componente: `nome<TAB>installed|-<TAB>origem<TAB>versão`. A versão sai do mesmo `grep` do `tool_present`, e fica vazia para plugins e para quem não tem `--version`.

O `doctor` mostra uma linha por problema, `problem: …` ou `warning: …`, e sai com exit 1 se houver algum `problem`. Verifica:
- cada `link` do estado: tem de ser um symlink para o seu `src`, e o `src` tem de existir;
- cada componente do catálogo instalado, com o `tool_present`;
- o locale: `locale -a` tem `en_US.UTF-8` ou `C.UTF-8`;
- o `login_shell` não ser o zsh, que dá só um `warning`.

### CLI no PATH

O `install` faz `link_file "$HOME/.local/bin/server-shell" "$ROOT/bin/server-shell"`. O `.zshrc` já põe `~/.local/bin` no `PATH`.

## Risks / Trade-offs

- **Estado corrompido ou editado à mão leva o `rm -rf` a sítios errados.** Mitigação: o `rm` só corre em caminhos dentro de `$HOME`, e um `link` só é apagado se ainda for o symlink registado.
- **Uma origem `present` errada de uma instalação antiga deixa um binário de release em `~/.local/bin` no uninstall.** Aceite: é preferível deixar um binário a apagar um que o utilizador instalou. Só afeta instalações feitas antes desta change, e o binário pode ser apagado à mão.
- **`git pull` num clone com alterações locais.** O `update` falha antes de mexer em nada, como já faz o bootstrap.
- **O `rm` do clone apaga alterações locais do utilizador ao clone.** Aceite: o README diz que não se edita o clone (os overrides são `~/.zshrc.local` e `~/.env`).
- **Os testes de migração precisam de um `~/.oh-my-zsh` falso.** Um diretório com um ficheiro chega, porque o instalador só o move e nunca o lê.
