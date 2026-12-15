# Tasks

Cada grupo segue SDD: o teste é escrito (e falha) antes do código, e o teste fica verde no fim do grupo. Comandos de validação: os do `CLAUDE.md`. `tests/lifecycle.sh` é um ficheiro novo partilhado pelos grupos 3–6, com os helpers de `tests/helpers.sh`.

## 1. Estado com origem

- [x] 1.1 Testes em `tests/idempotence.sh`, a falhar antes do código:
  - as linhas `component` têm origem (`zsh`, `antidote`, `starship`);
  - o fzf fica com `release` no job `nosudo`, cada origem `release`/`apt` bate com o binário em `~/.local/bin` ou o pacote instalado, e o zsh instalado pelo administrador fica com `present` (o jq pré-instalado com `present` é verificado em `tests/lifecycle.sh`);
  - a 2.ª corrida mantém a origem;
  - um estado com a linha antiga `component<TAB>fzf` conta como instalado e não é duplicado.
- [x] 1.2 Em `lib/common.sh`: `state_component NAME ORIGIN` (uma linha por nome, a que já existe ganha), `component_origin NAME` (sem origem dá `present`) e `installed()` a casar `component<TAB>nome` seguido de TAB ou de fim de linha. Verifica com o teste 1.1.
- [x] 1.3 Em `lib/catalog.sh`, o `install_tool` define `ORIGIN` em cada ramo. O `components/zsh.sh` regista `apt` ou `present`, e o `antidote` regista `release`. Verifica com os testes 1.1, `tests/catalog.sh` e `tests/macos.sh` (origem `brew`).
- [x] 1.4 Testes que registam no estado, a falhar antes do código:
  - `file` para o clone do antidote, os dois bundles e os symlinks `fd`/`bat` (no job root);
  - `shell<TAB><anterior>` depois de um `chsh` aceite no pty de `tests/selection.sh`.
- [x] 1.5 Fazer o teste 1.4 passar: `state_add "file<TAB>…"` em `antidote.sh`, `post_bundle` e `debian_name`, e `state_add "shell<TAB>…"` em `zsh.sh` só quando o `chsh` termina com exit 0.

## 2. Perfil por defeito e release na versão fixada

- [x] 2.1 Testes em `tests/selection.sh`, a falhar antes do código:
  - com `--without starship`, uma 2.ª corrida sem flags e sem terminal não instala o starship;
  - `install --with dust` sobre essa instalação também não;
  - `--profile ""` continua a dar exit ≠ 0.
- [x] 2.2 No `cmd_install`/`validate`: perfil vazio quando há estado e não foi dado `--profile`, `minimal` quando não há estado. Verifica com os testes 2.1 e com o `selection.sh` completo verde.
- [x] 2.3 Teste em `tests/catalog.sh`, a falhar antes do código: com uma ferramenta falsa servida por `file://` (sem rede), instalada da release e com um `--version` que nunca diz a versão real, mudar a versão fixada no `catalog.txt` de uma cópia do repo reinstala-a e atualiza a versão no estado; sem mudança não a descarrega de novo; com origem `apt` ou `present` fica como está e o apt não corre.
- [x] 2.4 No `install_tool`: com origem `release` e versão do `~/.local/bin/<cmd>` diferente de `c_version`, ir direto à release. Verifica com o teste 2.3.

## 3. CLI no PATH, list e doctor

- [x] 3.1 Testes em `tests/lifecycle.sh`, a falhar antes do código:
  - `zsh -i -c 'server-shell list'` dá exit 0;
  - o `list` mostra o starship instalado com origem e versão, e o fzf como não instalado no `minimal`;
  - `list foo` dá exit ≠ 0;
  - `bin/server-shell foo` dá exit ≠ 0 e o uso.
- [x] 3.2 Em `bin/server-shell`: `link_file ~/.local/bin/server-shell`, o `cmd_list`, o uso atualizado e o dispatch dos subcomandos novos. Verifica com o teste 3.1 e o `tests/bootstrap.sh` (que testava `update` como desconhecido e passa a testar `foo`).
- [x] 3.3 Testes do `doctor` em `tests/lifecycle.sh`, a falhar antes do código:
  - exit 0 numa instalação saudável;
  - exit ≠ 0 e o caminho no output com o `~/.config/starship.toml` apagado;
  - com o shell de login bash, um `warning` e exit 0;
  - sem estado, exit ≠ 0.
- [x] 3.4 Implementar o `cmd_doctor` (links do estado, `tool_present` das ferramentas instaladas, `locale -a`, `login_shell`) e verificar com o teste 3.3.

## 4. uninstall de um componente

- [x] 4.1 Testes em `tests/lifecycle.sh`, a falhar antes do código, sobre o perfil `server`:
  - `uninstall fzf` com o fzf-tab instalado falha e nomeia os dois;
  - `uninstall fzf-tab` tira o plugin do bundle e o zsh arranca sem stderr;
  - `uninstall fzf` remove o `~/.local/bin/fzf` (job nosudo);
  - `uninstall ripgrep` (apt) imprime `apt-get remove` e o pacote fica;
  - `uninstall jq` com origem `present` deixa o `jq`;
  - `uninstall starship` repõe o `starship.toml` do utilizador;
  - `uninstall delta` tira o `include.path` e mantém o `user.name`;
  - `uninstall zsh`, `uninstall dust` (não instalado) e `uninstall` sem estado dão exit ≠ 0 sem alterar o estado.
- [x] 4.2 Em `lib/common.sh`: `restore DEST` (apaga o symlink registado, repõe o backup mais antigo, lista os outros, avisa e não repõe se o `DEST` foi substituído) e `state_drop` (reescreve o estado sem as linhas de um componente ou caminho). Verifica com os casos de starship/tmux do teste 4.1.
- [x] 4.3 `unconfigure_starship`, `unconfigure_tmux` e `unconfigure_delta` (`git config --global --unset-all include.path <caminho>`), e a remoção dos symlinks `fd`/`bat`. Verifica com o teste 4.1.
- [x] 4.4 O `cmd_uninstall NAME` em `bin/server-shell`: validação (selecionável, instalado, sem dependentes), remoção por origem, `unconfigure`, `state_drop` e `post_bundle`. Verifica com o teste 4.1 verde. A mensagem do menu deixa de dizer "(phase 3)".

## 5. uninstall total e migração do oh-my-zsh

- [x] 5.1 Testes em `tests/lifecycle.sh`, a falhar antes do código. Numa HOME com `.zshrc`, `.env`, `.zshrc.local` e um `.gitconfig` próprios, e com dois backups do `.zshrc` no estado, o `uninstall` total:
  - repõe o `.zshrc` mais antigo e lista o outro;
  - deixa `.env` e `.zshrc.local` idênticos;
  - não deixa clone, estado, antidote, bundles nem `~/.local/bin/server-shell`;
  - imprime o comando apt/brew dos pacotes instalados e, com linha `shell`, `chsh -s <anterior>` (sem terminal).
- [x] 5.2 Implementar o `cmd_uninstall` sem nome pela ordem do design (componentes, `.zshrc`/CLI/oh-my-zsh, `file` só dentro de `$HOME`, `chsh`, comandos de pacotes, estado e clone no fim) e verificar com o teste 5.1.
- [x] 5.3 Testes da migração, a falhar antes do código:
  - com um `~/.oh-my-zsh` falso, o install com `--yes` move-o para `~/.oh-my-zsh-<epoch>` e regista o backup;
  - sem terminal e sem `--yes`, fica e há um aviso;
  - no pty, `n` deixa-o;
  - o `uninstall` total repõe o `~/.oh-my-zsh` e o `.zshrc` antigo.
- [x] 5.4 Implementar o `migrate_omz` no `cmd_install` (antes do `link_file ~/.zshrc`; respeita o `SERVER_SHELL_YES` e o `SERVER_SHELL_NO_TTY`) e verificar com o teste 5.3 e com o `tests/idempotence.sh` (a 2.ª corrida não cria backups).

## 6. update

- [x] 6.1 Testes em `tests/lifecycle.sh`, a falhar antes do código:
  - o `update` com um commit novo no repo de origem (`/src` copiado para um repo temporário) faz pull e aplica-o;
  - não instala uma ferramenta acrescentada ao perfil nesse commit;
  - não instala o starship excluído;
  - não pergunta nada num pty com `~/.oh-my-zsh` e shell bash;
  - com alterações locais no clone, dá exit ≠ 0, nomeia o clone e o estado fica igual;
  - sem estado, dá exit ≠ 0.
- [x] 6.2 Implementar o `cmd_update` (`git pull --ff-only`, depois `exec` do novo `bin/server-shell install --installed-only`, com `SERVER_SHELL_NO_TTY=1`) e o `--installed-only` no `cmd_install`. O `zsh.sh` passa a respeitar o `SERVER_SHELL_NO_TTY`. Verifica com o teste 6.1.

## 7. CI, docs e roadmap

- [x] 7.1 Acrescentar o `tests/lifecycle.sh` ao `.github/workflows/ci.yml` (um passo como root em cada distro; os casos sem sudo correm dentro dele com `su`) e o ciclo install → update → uninstall → install ao `tests/macos.sh`. Verifica com a validação completa do `CLAUDE.md` local (sh -n, shellcheck 0.9.0, as três distros, nosudo) verde.
- [x] 7.2 Atualizar o `README.md`: secções Update e Uninstall com os comandos novos, `list`/`doctor`, CLI em `~/.local/bin`, migração do oh-my-zsh e "a run only adds" sem o "planned". Verifica que os comandos documentados correm como escritos no container.
- [x] 7.3 Marcar a Fase 3 no `docs/ROADMAP.md` com `_(change `lifecycle`)_` e reescrever os itens onde a implementação divergiu (o uninstall não remove pacotes apt/brew; a migração move para backup em vez de apagar). Verifica com a leitura do diff.

## Workflow follow-up

- Arquivar a change depois da revisão (`openspec archive lifecycle`).
- Confirmar que as specs principais ficaram com os requisitos novos e modificados.
