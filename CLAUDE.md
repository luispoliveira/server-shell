# server-shell

Setup de shell (zsh + oh-my-zsh + tema próprio) para servidores e containers. O objetivo é evoluí-lo para servir **diferentes servidores** (distros, users root/não-root, containers) com uma instalação de um só comando.

Fork de `beeman/server-shell`; o `origin` é `luispoliveira/server-shell`.

## Estrutura

- `tools/install.sh`: instalador, corre via `sh -c "$(curl -fsSL …/tools/install.sh)"`. Instala oh-my-zsh, os plugins `zsh-autosuggestions` e `zsh-syntax-highlighting`, e descarrega `.zshrc` e o tema.
- `profile/.zshrc`: config zsh (plugins, locale, `~/.env` opcional, aliases git `us-*`, `instructor`, `rename-master`).
- `profile/luispoliveira.zsh-theme`: prompt `[user@host] dir (git) 🐳docker $`.
- `Dockerfile`: imagem de teste (`node:24-alpine`) que corre o instalador a partir da cópia local.
- `package.json`: só tem scripts `docker:*`, sem dependências.

## Regras

- O instalador é **POSIX `sh`** (corre antes de haver zsh): nada de bashisms. Os ficheiros em `profile/` são zsh.
- Tem de ser **idempotente**: correr duas vezes não pode duplicar plugins nem perder a config do utilizador (faz backup antes de sobrescrever).
- Deve funcionar sem `sudo`/root e em imagens mínimas (Alpine/BusyBox, Debian/Ubuntu). Verifica se as dependências (`git`, `curl`, `zsh`) existem e falha com uma mensagem clara.
- A origem dos ficheiros de `profile/` é a variável `REPO_RAW` em `tools/install.sh` (por defeito o `master` do fork). Não espalhes URLs do repo por outros sítios. As mudanças só chegam aos servidores depois do push para `master`.
- Nunca pôr segredos no repo: valores específicos de cada servidor vão para `~/.env` (já é carregado pelo `.zshrc`) ou para um ficheiro local que não esteja no git.
- O prompt tem de continuar legível em terminais sem cores e sem fontes com emoji.

## Validação

Corre antes de dares uma mudança por concluída:

```sh
sh -n tools/install.sh                                  # sintaxe POSIX
shellcheck -s sh tools/install.sh                       # se estiver instalado
zsh -n profile/.zshrc profile/luispoliveira.zsh-theme          # sintaxe zsh
docker build . -t server-shell:test && docker run --rm -it server-shell:test   # teste de ponta a ponta
```

O `Dockerfile` copia `tools/` e `profile/` e instala com `REPO_RAW=file://…`, por isso testa a working tree e não o que está no GitHub.

## Git

Os commits seguem Conventional Commits em inglês (`feat:`, `fix:`, …), como no histórico. Branch principal: `master`.
