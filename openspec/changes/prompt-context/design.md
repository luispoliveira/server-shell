## Context

O prompt é todo do starship: `profile/starship.toml`, ligado em `~/.config/starship.toml`, com um `format` de topo explícito (só entram os módulos que lá estão) e o `custom.dirty` para o ` *`. O `.zshrc` faz `starship init zsh` e só depois carrega o `~/.env`. O `INSTRUCTOR=1` troca o `PS1` por `$ ` e não é tocado. Os testes do prompt (`tests/profile.sh`) chamam `starship prompt` diretamente, com `--status`, e comparam o texto sem cores.

Tudo o que está abaixo foi experimentado com o starship 1.28 numa config de rascunho antes desta proposta: os módulos aparecem só quando se aplicam e a saída fica em ASCII em todos os estados.

## Goals / Non-Goals

**Goals:**
- Os elementos novos aparecem só quando têm algo para dizer; o caso normal só muda no caminho.
- Nenhum processo extra por prompt além dos que o starship já lança para o git.
- Testável com `starship prompt --status/--cmd-duration/--jobs`, sem um terminal real.

**Non-Goals:**
- Marca de container, personalização por servidor (`STARSHIP_CONFIG`), segunda linha, hora, runtimes (Node/Python).
- Mudar a instalação da config: a config nova chega pelo `update` (os ficheiros são symlinks para o clone). O instalador só ganha a pergunta do ambiente.

## Decisions

**`format` de topo.**
```
\[$username@$hostname${env_var.SERVER_SHELL_ENV_PROD}${env_var.SERVER_SHELL_ENV_OTHER}\] $directory( $git_branch${custom.dirty}$git_status$git_state[\)](bold blue)) $status$cmd_duration$jobs$character
```
O `format` continua explícito (como hoje): um módulo novo do starship num upgrade não aparece sozinho.

**Ambiente: duas variáveis derivadas, dois `env_var`.** O estilo de um `env_var` é fixo, não depende do valor. O `.zshrc`, logo a seguir a carregar o `~/.env`, lê o `SERVER_SHELL_ENV` e exporta uma de duas variáveis internas já em maiúsculas: `_SERVER_SHELL_ENV_PROD` (valor `prod`/`production`, sem distinguir maiúsculas) ou `_SERVER_SHELL_ENV_OTHER` (o resto); cada uma tem a sua secção `[env_var.*]` (`variable = '_SERVER_SHELL_ENV_…'`), a vermelho e bold ou a amarelo, com `format = ' [$env_value]($style)'`. Fica tudo em zsh (`${(U)…}`, `case`), sem processos.
- Alternativa rejeitada: `custom.*` com `when` a testar o valor — lança um processo em cada prompt.
- A derivação corre uma vez no arranque: mudar o `SERVER_SHELL_ENV` a meio da sessão só se vê numa shell nova (`exec zsh`). Vale para o `~/.env` em geral.

**Caminho: `fish_style_pwd_dir_length = 1`** com o `truncation_length = 1` e o `truncate_to_repo = false` atuais: os diretórios cortados aparecem com 1 letra (`/v/log`, `~/w/l/server-shell`, `/` e `~` inteiros).

**Feedback.**
- `status`: `disabled = false`, `format = '[\[$status\]]($style) '`, vermelho. Mostra só com exit ≠ 0 (por omissão). O `$` vermelho do `character` mantém-se.
- `cmd_duration`: `min_time = 5000`, `format = 'took [$duration]($style) '` (o `$duration` do starship é ASCII: `6s`, `1m5s`).
- `jobs`: `symbol = '%'`, `number_threshold = 1`, `format = '[$symbol$number]($style) '` → `%1`.

**Git.**
- `git_status` só com ahead/behind: `format = '( $ahead_behind)'`, `ahead = '+$count'`, `behind = '-$count'`, `diverged = '+$ahead_count -$behind_count'`, `up_to_date = ''`. Os outros símbolos não entram no `format`, por isso o ` *` continua a vir do `custom.dirty` (um símbolo só, como hoje).
- `git_state`: `format = ' [$state( $progress_current/$progress_total)]($style)'`, amarelo. Os nomes do starship (`MERGING`, `REBASING`, `CHERRY-PICKING`, `BISECTING`, …) já são ASCII.
- Ordem dentro dos parênteses: branch, ` *`, ahead/behind, estado — `(main * +2 -1 REBASING 2/5)`.

**Ambiente na instalação (`bin/server-shell`).**
- `--env NOME` no `cmd_install`; sem flag, `SERVER_SHELL_ENV` (a flag ganha, como `--profile`). Não entra no `given`: não esconde o menu de componentes.
- O nome valida-se no `validate`, antes de instalar seja o que for: `case` contra `*[!A-Za-z0-9._-]*` → `die`. Como o `~/.env` é carregado pelo zsh, isto impede que um valor injete código.
- A pergunta é o último passo do `install`, depois de tudo instalado e antes do `done`: um install que falhe a meio não escreve no `~/.env`. O fim do input (Ctrl-D) conta como "nenhum".
- Os testes em pty que já davam respostas (menu, `chsh`, omz, grupo docker) passam a responder também Enter a esta pergunta. A ideia de que o fim do input bastava não se confirmou: com o input do `script(1)` esgotado, a leitura de `/dev/tty` fica bloqueada (o `lifecycle.sh` em Ubuntu 24.04 e o `docker.sh` em Debian 13 penduraram), por isso os testes não dependem do EOF. No `docker.sh` nem a resposta explícita chega: o `sudo` do `usermod` (com `use_pty`) consome o que já estava escrito no terminal. Por isso as HOMEs desses casos já levam `SERVER_SHELL_ENV` no `~/.env`, e a pergunta não aparece. Usa `/dev/tty` como o `migrate_omz`, com `SERVER_SHELL_NO_TTY` e `--yes` a desligá-la, mas com EOF = nenhum (sem `die`, porque já está tudo instalado). Não corre com `--installed-only` (`update`).
- "Já definido" é `grep -q '^\(export \)\{0,1\}SERVER_SHELL_ENV='` no `~/.env`.
- Upsert `env_upsert NOME`: se o ficheiro não existe, `umask 077` e cria. Senão, um `grep -v` para um temporário tira as linhas `SERVER_SHELL_ENV=`/`export SERVER_SHELL_ENV=`, acrescenta `SERVER_SHELL_ENV=NOME` e faz `cat` de volta para o ficheiro. O `cat >` mantém o inode, o modo e um possível symlink. Não há backup nem linha no estado: o `~/.env` é do utilizador e o `uninstall` não lhe toca. Uma 2.ª corrida com o mesmo valor deixa o conteúdo igual.

**Testes.** Em `tests/profile.sh`, os casos atuais passam a esperar o caminho fish (`/v/log`; o repo de teste vai para um caminho fixo, para o texto esperado não depender do `mktemp`). Casos novos: `SERVER_SHELL_ENV` (prod, staging, vazio) via `zsh -i` para passar pela derivação do `.zshrc` e um `~/.env` temporário; `--status=130`, `--cmd-duration=6000`/`3000` e `--jobs=1` no `starship prompt`; ahead/behind com um clone local e commits nos dois lados; `MERGING` com um merge em conflito. Todos verificam só ASCII. Em `tests/selection.sh`, os cenários do requisito "Ambiente do servidor na instalação" (sem terminal) e os de "Pergunta do ambiente" (no pty do `tty_run`).

## Risks / Trade-offs

- [O texto do prompt muda (`log` → `/v/log`)] → scripts ou hábitos que dependam dele notam; é o único elemento que muda no caso normal. Fica no README.
- [`git_status` lança mais um `git` por prompt dentro de repos] → o starship tem `command_timeout` (500 ms por omissão) e o `custom.dirty` já faz o mesmo; em repos enormes pode pesar. Sem mitigação extra nesta change.
- [Ahead/behind usa a informação do último `fetch`] → não faz fetch; mostra o estado local do upstream, como o `git status`.
- [Variáveis internas no ambiente] → `_SERVER_SHELL_ENV_PROD`/`_OTHER` ficam exportadas para os processos filhos; inofensivo, prefixo `_SERVER_SHELL_` evita colisões.
