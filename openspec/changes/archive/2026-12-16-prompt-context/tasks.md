# Tasks

## 1. Caminho ao estilo fish

- [x] 1.1 Em `tests/profile.sh`, passar os casos de prompt existentes ao caminho fish (`[root@host] /v/log $ `; repo de teste num caminho fixo, ex. `/srv/app` → `/s/app`) e acrescentar `/` e `~`; verificar que falham contra a config atual (`docker build . -t server-shell:test` + `docker run --rm --entrypoint sh server-shell:test /src/tests/profile.sh`)
- [x] 1.2 Em `profile/starship.toml`, `fish_style_pwd_dir_length = 1` no `[directory]` e o comentário de topo com a nova forma; verificar que os testes de 1.1 passam

## 2. Ambiente do servidor

- [x] 2.1 Em `tests/profile.sh`, casos com `SERVER_SHELL_ENV` num `~/.env` temporário, através de `zsh -i` (para passar pelo `.zshrc`): `prod` → `[root@host PROD]` com vermelho e bold, `Production` → `PRODUCTION` a vermelho e bold, `staging` → `STAGING` a amarelo, vazio/ausente → prompt sem etiqueta; só ASCII em todos; verificar que falham
- [x] 2.2 Em `profile/.zshrc`, a seguir ao `source ~/.env`, derivar `_SERVER_SHELL_ENV_PROD`/`_SERVER_SHELL_ENV_OTHER` (maiúsculas, `prod`/`production` sem distinguir maiúsculas) e exportar só a que se aplica; em `profile/starship.toml`, as duas secções `[env_var.*]` e o `format` de topo do design; verificar que os testes de 2.1 passam e `zsh -n profile/.zshrc`
- [x] 2.3 README, secção Customize: documentar `SERVER_SHELL_ENV` no `~/.env` (exemplo, cores, efeito só numa shell nova); verificar que o exemplo do README dá o prompt descrito no contentor

## 2b. Ambiente na instalação

- [x] 2.4 Em `tests/selection.sh`, os cenários de "Ambiente do servidor na instalação" e "Pergunta do ambiente" (spec `component-selection`): `--env` sem terminal com modo 600, upsert com `export` e outras linhas, env var, a flag ganha, nome inválido sem instalar nada, sem valor nada muda, e no pty `2`, `5`+`cliente-x`, Enter/EOF, já definido, `--yes`; verificar que falham
- [x] 2.5 Em `bin/server-shell`, `--env` no `cmd_install`/`usage`, validação no `validate`, `env_upsert` e a pergunta no fim do `install` como no design; verificar que os testes de 2.4 e o resto de `tests/selection.sh` passam
- [x] 2.6 README: `--env`/`SERVER_SHELL_ENV` na tabela de opções e a pergunta no fim da instalação; verificar que o comando do exemplo grava o `~/.env` no contentor

## 3. Feedback do último comando

- [x] 3.1 Em `tests/profile.sh`, casos com `starship prompt`: `--status=130` termina em `/v/log [130] $ `; `--cmd-duration=6000` contém `took 6s`; `--cmd-duration=3000` não contém `took`; `--jobs=1` contém `%1`; `--jobs=0` sem `%`; só ASCII; verificar que falham
- [x] 3.2 Em `profile/starship.toml`, módulos `status`, `cmd_duration` e `jobs` como no design e no `format`; verificar que os testes de 3.1 e o teste do `$` vermelho passam

## 4. Estado do git

- [x] 4.1 Em `tests/profile.sh`, um repo "upstream" e um clone: 2 commits locais → `(main +2)`; mais 1 no upstream + `fetch` → `(main +2 -1)`; merge em conflito → `(<branch> * MERGING)`; clone em dia → `(main)`; só ASCII; verificar que falham
- [x] 4.2 Em `profile/starship.toml`, `git_status` (só ahead/behind) e `git_state` como no design; verificar que os testes de 4.1 e os de `(main)`/`(main *)` passam

## 5. Spec, roadmap e validação completa

- [x] 5.1 README: o prompt descrito (caminho fish, feedback, git) onde o README o mostra; `docs/ROADMAP.md`: item novo `[x]` com _(change `prompt-context`)_; verificar com `grep` que não sobra `log $` antigo nos docs
- [x] 5.2 Correr a validação do `CLAUDE.md` (sintaxe POSIX, shellcheck 0.9.0, `zsh -n`, build das imagens, `profile.sh`, `idempotence.sh`, arranque offline sem stderr) em Debian 13 e Ubuntu 24.04; verificar que tudo passa
- [x] 5.3 No Mac, `starship prompt` com a config do clone em `/var/log`, num repo e com `SERVER_SHELL_ENV=prod`; verificar que o texto bate com a spec

## Workflow follow-up

- Arquivar a change (`openspec archive prompt-context`), o que atualiza `openspec/specs/shell-profile/spec.md`.
