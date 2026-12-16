## Why

O prompt `[user@host] dir (branch *) $` é mínimo, mas esconde o que mais importa a quem anda por vários servidores: em que ambiente está (staging e produção parecem iguais), o que fez o último comando (o `$` vermelho não diz o código, nem quanto tempo demorou, nem se ficou algo em background), em que estado está o git (rebase/merge a meio, commits por enviar) e onde está de facto (`log` tanto é `/var/log` como `~/app/log`).

## What Changes

- **Ambiente do servidor:** uma variável `SERVER_SHELL_ENV` no `~/.env` (texto livre) aparece em maiúsculas dentro dos parênteses retos, depois do host: `[deploy@web01 PROD]`. `prod`/`production` (sem distinguir maiúsculas) a vermelho e bold; qualquer outro valor a amarelo. Sem a variável, nada muda.
- **Ambiente na instalação:** quando o `~/.env` ainda não tem `SERVER_SHELL_ENV`, o `install` num terminal pergunta o ambiente no fim (`1) nenhum 2) prod 3) staging 4) dev 5) outro`) e faz upsert da linha no `~/.env`. Sem terminal, `--env <nome>` ou a env var `SERVER_SHELL_ENV` (a flag ganha) fazem o upsert sempre. O `update` e o `--yes` nunca perguntam; o `uninstall` não mexe no `~/.env`.
- **Caminho ao estilo fish:** os diretórios pais ficam com 1 letra e o último inteiro (`/v/log`, `~/w/l/server-shell`). **BREAKING** para quem dependa do texto do prompt: `log` passa a `/v/log`.
- **Feedback do último comando**, cada um só quando há algo a dizer, antes do `$`: `[130]` com exit ≠ 0, `took 12s` quando o comando demorou 5 s ou mais, `%1` com jobs em background.
- **Git dentro dos parênteses:** ahead/behind do upstream em ASCII (`+2`, `-1`, `+2 -1`) e o estado de uma operação a meio (`MERGING`, `REBASING 2/5`): `(main * +2 -1 REBASING 2/5)`.
- O caso normal fica `[user@host] /v/log (branch *) $`, sempre só ASCII; o `$` vermelho depois de um erro e o `INSTRUCTOR=1` ficam como estão.
- README documenta o `SERVER_SHELL_ENV` e os novos elementos.

## Capabilities

### New Capabilities

_(nenhuma)_

### Modified Capabilities

- `shell-profile`: o requisito "Prompt" passa a ter o caminho ao estilo fish e a parte git alargada; novos requisitos para a etiqueta de ambiente e para o feedback do último comando.
- `component-selection`: novo requisito para a pergunta do ambiente no `install` e para a flag `--env`/env var `SERVER_SHELL_ENV`.

## Open Questions

Nenhuma bloqueia a change. Decididas no explore:

- Etiqueta de ambiente: texto livre, `prod`/`production` a vermelho e bold, o resto a amarelo.
- Caminho: estilo fish.
- Feedback e git: os defaults propostos no explore (`[N]` com exit ≠ 0, limite de 5 s, `%N` com jobs > 0, `REBASING n/m`/`MERGING` e `+N -N` dentro dos parênteses), aceites ao pedir esta proposta.

- Ambiente na instalação (pedido durante o apply): menu `nenhum/prod/staging/dev/outro`; `--env` e `SERVER_SHELL_ENV` sem terminal, a flag ganha; pergunta só quando o `~/.env` não tem o valor, upsert sempre com flag/env var; o `uninstall` não mexe no `~/.env`.

Assumidas (mantêm o comportamento atual, sem funcionalidade nova): o nome `SERVER_SHELL_ENV` segue o prefixo `SERVER_SHELL_*`; dentro de um repo o caminho continua a partir da raiz do sistema/`~` (`truncate_to_repo = false`, como hoje).

Fora de âmbito: marca de container e personalização do prompt por servidor (`STARSHIP_CONFIG`).

## Impact

- `profile/starship.toml`: `format` com os módulos novos (`env_var`, `git_status`, `git_state`, `status`, `cmd_duration`, `jobs`) e `fish_style_pwd_dir_length`.
- `profile/.zshrc`: a seguir ao `~/.env`, deriva do `SERVER_SHELL_ENV` as variáveis internas que o starship lê.
- `tests/profile.sh`: os textos esperados do prompt passam ao caminho fish; casos novos para ambiente, feedback e git.
- `README.md`, `openspec/specs/shell-profile/spec.md` (no archive) e `docs/ROADMAP.md`.
- `bin/server-shell`: flag `--env`, validação do valor, pergunta no fim do `install` e upsert no `~/.env`; `tests/selection.sh` com os cenários novos.
- Sem dependências novas; o `update` traz a config nova (o `starship.toml` e o `.zshrc` são symlinks para o clone).
