# Design

## Context

- `tools/install.sh` não verifica dependências: assume que `git`, `curl` e `zsh` já existem. Também descarrega o oh-my-zsh e os plugins do GitHub. O `Dockerfile` atual (`node:24-alpine`) instala essas dependências e corre o script uma vez no `docker build`, com `REPO_RAW=file:///tmp/server-shell`.
- O Debian e o Ubuntu usam ambos `apt`, e as dependências do instalador têm os mesmos nomes nas três versões da matriz.
- As imagens `debian:13-slim`, `ubuntu:24.04` e `ubuntu:26.04` existem no Docker Hub (verificado com `docker manifest inspect`).
- O motivo e as decisões de âmbito estão no proposal.md. O comportamento exigido está em `specs/install-validation/spec.md`.

## Goals / Non-Goals

**Goals:**
- O CI e o teste local correm a mesma imagem e a mesma verificação, para cumprir o requisito "Reprodução local".
- O mínimo de ficheiros novos.

**Non-Goals:**
- Cache de camadas Docker no CI. Só se acrescenta se o tempo do job incomodar.
- Mock da rede: o instalador atual vai ao GitHub e o teste também.
- Checks de stderr e de locale, que entram na `modular-installer`.

## Decisions

### 1. Um só `Dockerfile` com `ARG BASE`, em vez de `docker/ubuntu.Dockerfile`

```
ARG BASE=debian:13-slim
FROM ${BASE}
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates git curl zsh && rm -rf /var/lib/apt/lists/*
COPY tools profile tests -> /tmp/server-shell/...
RUN REPO_RAW=file:///tmp/server-shell sh /tmp/server-shell/tools/install.sh
```

As três distros diferem só na imagem base, e um segundo Dockerfile seria 100% duplicado. Por isso, `docker build --build-arg BASE=ubuntu:24.04 .` substitui o ficheiro extra.
- **Alternativa:** `docker/ubuntu.Dockerfile`, como no roadmap. Fica rejeitada por duplicação. Volta a fazer sentido quando uma distro precisar de passos de preparação diferentes, por exemplo o macOS, que não é Docker, ou outro gestor de pacotes.
- **Notas:**
  - O `ca-certificates` é obrigatório no `-slim`, porque sem ele o `curl` não consegue falar HTTPS com o GitHub.
  - O `yarn config` e o `the_silver_searcher` saem: não são dependências do instalador.
  - O `ENTRYPOINT ["/bin/zsh"]` e o `usermod -s /bin/zsh root` mantêm-se, para que `docker:run` continue a abrir um shell. No Debian/Ubuntu, o `usermod` vem no pacote `passwd`, que já está na imagem base.
  - O `package.json` não muda: o caminho do Dockerfile e a tag são os mesmos.

### 2. A verificação de idempotência é um script POSIX que corre dentro da imagem

Fica em `tests/idempotence.sh`, e a imagem já traz a 1.ª corrida feita pelo `docker build`. O script faz o seguinte:
0. confirma que a 1.ª corrida deixou `~/.oh-my-zsh/oh-my-zsh.sh`, o tema e os 2 plugins. Isto é preciso porque o `zsh -i -c exit` sai com exit 0 mesmo sem o `oh-my-zsh.sh`: o `source` falha mas o shell não. E o `install.sh`, sem `set -e`, acaba com o exit do último `curl`. Sem este passo, um clone falhado do omz passava o CI;
1. `zsh -i -c exit` termina com exit 0;
2. guarda um snapshot: o `cksum` de `~/.zshrc`, o `cksum` do tema e o `ls` de `$ZSH_CUSTOM/plugins`;
3. corre o instalador outra vez (`REPO_RAW=file:///tmp/server-shell sh /tmp/server-shell/tools/install.sh`) e exige exit 0;
4. repete o passo 1 e o snapshot, e faz `diff` com o snapshot anterior. Se houver diferenças, imprime-as e sai com exit 1.

Os backups `~/.zshrc-*` não entram no snapshot. O stderr do zsh não é avaliado (spec, "Instalação bem-sucedida").
- **Alternativa:** pôr o check como passos YAML no workflow. Fica rejeitada porque não se pode correr localmente, e isso viola o requisito "Reprodução local".
- **Alternativa:** correr o check no `RUN` do Dockerfile. Fica rejeitada porque mistura a imagem interativa com o teste, e o build falha sem mostrar o diff de forma legível.
- **Notas:**
  - A comparação usa só `cksum`, `ls` e `diff`, que são POSIX e existem no slim.
  - Comando local: `docker build . -t server-shell:test && docker run --rm --entrypoint sh server-shell:test /tmp/server-shell/tests/idempotence.sh`.

### 3. O workflow tem dois jobs

```
lint  (ubuntu-latest, sem container)
  for f in tools/install.sh tests/*.sh; do sh -n "$f" || exit 1; done   # sh -n só aceita 1 script
  shellcheck -s sh tools/install.sh tests/*.sh      # já vem no runner
install (needs: lint, matrix: debian:13-slim | ubuntu:24.04 | ubuntu:26.04, fail-fast: false)
  docker build --build-arg BASE=$matrix -t t .
  test "$(docker run --rm --entrypoint sh t -c '. /etc/os-release; echo $ID:$VERSION_ID')" = "${BASE%-slim}"
  docker run --rm --entrypoint sh t -c 'cmp ~/.zshrc /tmp/server-shell/profile/.zshrc && zsh -i -c exit'
  docker run --rm --entrypoint zsh t -n /tmp/server-shell/profile/.zshrc /tmp/server-shell/profile/luispoliveira.zsh-theme
  docker run --rm --entrypoint sh t /tmp/server-shell/tests/idempotence.sh
```

- **A imagem tem de ser a distro pedida.** Um `--build-arg` que o Dockerfile não declara é ignorado sem erro (o Dockerfile antigo construía Alpine com `BASE=debian:13-slim` e os outros checks passavam). Comparar `/etc/os-release` com `${BASE%-slim}` garante que cada job testa a sua distro (spec, "Matriz de distros-alvo").
- **A imagem tem de usar a working tree.** O `cmp` entre o `~/.zshrc` instalado e o `profile/.zshrc` copiado prova o requisito "Testa a working tree".
- O `zsh -n` corre dentro da imagem e não no runner, para não ter de instalar zsh no runner. Corre nas três distros: é redundante, mas custa pouco e evita uma condição no YAML.
- `fail-fast: false`: quando falha, quer-se ver quais distros falham, não só a primeira.
- **Triggers:** `push` e `pull_request`. Com isto, os pushes diretos para o `master` também são verificados.
- **Alternativa:** `container:` jobs do GitHub Actions, sem Dockerfile. Fica rejeitada porque o local e o CI passariam a correr setups diferentes.

### 4. Correção do shellcheck em `tools/install.sh`

Três expansões passam de `${ZSH_CUSTOM:-~/.oh-my-zsh}/…` para `"${ZSH_CUSTOM:-$HOME/.oh-my-zsh}/…"`. O `~` não expande dentro de aspas, por isso tem de passar a `$HOME`. Os caminhos resultantes ficam iguais.

## Risks / Trade-offs

- **[CI depende do GitHub, do raw do omz e dos repos dos plugins.]** Uma falha de rede dá um falso vermelho. Mitigação: re-run manual. O instalador novo (`modular-installer`) vai continuar a usar a rede, por isso não vale a pena fazer mock.
- **[`ubuntu:26.04` muda com o tempo.]** A tag móvel recebe updates e pode partir sem mudança no repo. Aceite: é exatamente o que se quer detetar. O workflow mensal da Fase 5 trata disto de forma explícita.
- **[O instalador do omz, na 2.ª corrida, sai com erro dentro do `sh -c`.]** Hoje esse erro é engolido e o script termina com o exit do último `curl`. Se a 1.ª implementação do check mostrar exit ≠ 0 na 2.ª corrida, isso contradiz o pressuposto do proposal (decisão 1): a task pára e reporta, não se contorna.
- **[Snapshot por `ls` dos plugins.]** Só deteta diretórios a mais ou a menos, não mudanças dentro de um plugin. É suficiente para o critério decidido.

## Migration Plan

Não há deploy. O `docker:build`/`docker:run` local muda de base, de Alpine para Debian, e pode ser preciso fazer `docker image rm luispoliveira/server-shell:latest` para não confundir com a imagem antiga. Para reverter, basta fazer revert do commit.
