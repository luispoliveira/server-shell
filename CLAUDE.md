# server-shell

Setup de shell (zsh + oh-my-zsh + tema próprio) para servidores e containers. O objetivo é evoluí-lo para servir **diferentes servidores** (distros, users root/não-root, containers) com uma instalação de um só comando.

Fork de `beeman/server-shell`; o `origin` é `luispoliveira/server-shell`.

## Estrutura

- `tools/install.sh`: instalador, corre via `sh -c "$(curl -fsSL …/tools/install.sh)"`. Instala oh-my-zsh, os plugins `zsh-autosuggestions` e `zsh-syntax-highlighting`, e descarrega `.zshrc` e o tema.
- `profile/.zshrc`: config zsh (plugins, locale, `~/.env` opcional, aliases git `us-*`, `instructor`, `rename-master`).
- `profile/luispoliveira.zsh-theme`: prompt `[user@host] dir (git) 🐳docker $`.
- `Dockerfile`: imagem de teste (`ARG BASE`, por defeito `debian:13-slim`) que corre o instalador a partir da cópia local.
- `tests/idempotence.sh`: confirma que a instalação ficou completa, corre o instalador uma 2.ª vez dentro da imagem e falha se a config mudar.
- `.github/workflows/ci.yml`: shellcheck e matriz Debian 13 / Ubuntu 24.04 / Ubuntu 26.04 em cada push e PR.
- `package.json`: só tem scripts `docker:*`, sem dependências.

## Regras

- O instalador é **POSIX `sh`** (corre antes de haver zsh): nada de bashisms. Os ficheiros em `profile/` são zsh.
- Tem de ser **idempotente**: correr duas vezes não pode duplicar plugins nem perder a config do utilizador (faz backup antes de sobrescrever).
- Deve funcionar sem `sudo`/root e em imagens mínimas Debian/Ubuntu (`-slim`); o Alpine está fora de âmbito. Verifica se as dependências (`git`, `curl`, `zsh`) existem e falha com uma mensagem clara.
- A origem dos ficheiros de `profile/` é a variável `REPO_RAW` em `tools/install.sh` (por defeito o `master` do fork). Não espalhes URLs do repo por outros sítios. As mudanças só chegam aos servidores depois do push para `master`.
- Nunca pôr segredos no repo: valores específicos de cada servidor vão para `~/.env` (já é carregado pelo `.zshrc`) ou para um ficheiro local que não esteja no git.
- O prompt tem de continuar legível em terminais sem cores e sem fontes com emoji.

## Validação

Corre antes de dares uma mudança por concluída:

```sh
sh -n tools/install.sh                                  # sintaxe POSIX
for f in tools/install.sh tests/*.sh; do sh -n "$f" || exit 1; done   # sintaxe POSIX dos testes
shellcheck -s sh tools/install.sh tests/*.sh           # bloqueante no CI
zsh -n profile/.zshrc profile/luispoliveira.zsh-theme   # sintaxe zsh
docker build . -t server-shell:test                     # BASE=debian:13-slim por defeito
docker build --build-arg BASE=ubuntu:24.04 . -t server-shell:test   # ou ubuntu:26.04
docker run --rm --entrypoint sh server-shell:test -c '. /etc/os-release; echo $ID:$VERSION_ID'   # distro certa (ex. debian:13)
docker run --rm --entrypoint sh server-shell:test -c 'cmp ~/.zshrc /tmp/server-shell/profile/.zshrc && zsh -i -c exit'   # usa a working tree
docker run --rm --entrypoint sh server-shell:test /tmp/server-shell/tests/idempotence.sh   # instalação completa + 2.ª corrida idempotente
docker run --rm -it server-shell:test                   # shell interativo para inspecionar
```

O `Dockerfile` copia `tools/`, `profile/` e `tests/` e instala com `REPO_RAW=file://…`, por isso testa a working tree e não o que está no GitHub. O CI (`.github/workflows/ci.yml`) corre estes mesmos comandos nas três distros.

## Git

Os commits seguem Conventional Commits em inglês (`feat:`, `fix:`, …), como no histórico. Branch principal: `master`.

## Roadmap

O plano está em `docs/ROADMAP.md`. Quando uma change fica implementada (todas as tasks feitas), atualiza o roadmap no mesmo commit ou no seguinte:
- marca com `[x]` os itens da fase que a change cumpriu e acrescenta `` _(change `<nome>`)_ ``;
- se a implementação divergiu do texto do item (ex. outro ficheiro, outra abordagem), reescreve o item para descrever o que foi feito e porquê, numa linha;
- itens só parcialmente cumpridos ficam `[ ]`, com o que falta.

## OpenSpec Explore & Propose

When running OpenSpec explore or propose mode (the `openspec-explore` and `openspec-propose` skills), ask every clarifying question through the **`AskUserQuestion`** tool — never as plain text in the reply. Keep the skill's one-focused-question default; group related questions only when they unlock the same decision (max 4 per call), offer 2–4 concrete options each, and put the recommended option first with `(Recommended)`. Open-ended discussion and findings stay in normal text; only the questions go through the tool.

## OpenSpec Apply

When running OpenSpec apply mode (the `openspec-apply-change` skill, "openspec apply"), before implementing the first task ask through the **`AskUserQuestion`** tool whether to launch multiple agents or not. Ask once per apply run, not once per task. Base the options on `tasks.md`:
- **Single session**: implement every task sequentially in this session. Recommended when the tasks share files or depend on each other, or when there are only a few tasks.
- **Multiple agents in parallel**: one subagent per independent task group. Tasks that touch the same files or depend on each other stay in the same agent. Each agent keeps the SDD order (tests first) and the BLOCKED rule. Recommended only when there are 2+ groups that are truly independent. Name the groups in the option description.

After the agents finish, review their changes together, run build / lint / type-check / tests on the whole working tree, and only then mark the tasks done in `tasks.md`.
