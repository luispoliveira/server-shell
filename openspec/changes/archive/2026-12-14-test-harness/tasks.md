# Tasks

## 1. Verificações estáticas

- [x] 1.1 Teste primeiro: correr `shellcheck -s sh tools/install.sh` e confirmar que falha com 3 avisos SC2086 (linhas 8, 11 e 20)
- [x] 1.2 Corrigir as 3 expansões para `"${ZSH_CUSTOM:-$HOME/.oh-my-zsh}/…"` (design, decisão 4). Verificação: `sh -n tools/install.sh` e `shellcheck -s sh tools/install.sh` passam sem avisos

## 2. Imagem de teste multi-distro

- [x] 2.1 Teste primeiro: escrever o comando de verificação da imagem. (a) A distro tem de ser a pedida: `test "$(docker run --rm --entrypoint sh <img> -c '. /etc/os-release; echo $ID:$VERSION_ID')" = "${BASE%-slim}"`. (b) A imagem tem de usar a working tree: `docker run --rm --entrypoint sh <img> -c 'cmp ~/.zshrc /tmp/server-shell/profile/.zshrc && zsh -i -c exit'`. Confirmar que falha com o `Dockerfile` atual em `--build-arg BASE=debian:13-slim`: o `ARG` é ignorado e a imagem continua Alpine, por isso (a) falha
- [x] 2.2 Reescrever o `Dockerfile` com `ARG BASE=debian:13-slim`, as dependências apt (`ca-certificates git curl zsh`), `COPY` de `tools/`, `profile/` e `tests/`, e sem yarn (design, decisão 1). Verificação: o comando da 2.1 passa com `BASE=debian:13-slim`, `ubuntu:24.04` e `ubuntu:26.04`, e `zsh -n` sobre os ficheiros de `profile/` passa dentro da imagem

## 3. Verificação de idempotência

- [x] 3.1 Escrever o `tests/idempotence.sh` em POSIX: snapshot, 2.ª corrida, novo snapshot e diff (design, decisão 2). Teste ao teste: confirmar que sai com exit 1 e mostra o diff quando a 2.ª corrida muda o estado. Para isso, acrescentar uma linha a `/tmp/server-shell/profile/.zshrc` dentro do container antes de correr o script. Verificação final: `shellcheck -s sh tests/idempotence.sh` sem avisos
- [x] 3.2 Correr `docker run --rm --entrypoint sh <img> /tmp/server-shell/tests/idempotence.sh` nas 3 bases e confirmar exit 0. Se a 2.ª corrida do instalador sair com exit ≠ 0, a task PÁRA e reporta: isso contradiz a decisão 1 do proposal e não se contorna
- [x] 3.3 Na verificação, confirmar que a 1.ª corrida deixou `oh-my-zsh.sh`, o tema e os 2 plugins (spec, cenário "Instalação incompleta"). Teste primeiro: com o `oh-my-zsh.sh` apagado, o script antigo saía com exit 0. Verificação: o script novo sai com exit 1 e indica o ficheiro em falta (com o `oh-my-zsh.sh` apagado e com um plugin apagado), e passa nas 3 bases

## 4. CI

- [x] 4.1 Criar `.github/workflows/ci.yml` com o job `lint` (`sh -n` e `shellcheck` sobre `tools/install.sh` e `tests/*.sh`) e o job `install` (matriz das 3 bases, `fail-fast: false`, `docker build`, `zsh -n`, `idempotence.sh`). Triggers: `push` e `pull_request` (design, decisão 3). Verificação: o YAML é válido (`actionlint`, se estiver disponível; senão, um parse de YAML), e cada comando `run:` é igual aos que passaram nas tasks 1.2, 2.2 e 3.2

## 5. Documentação

- [x] 5.1 Atualizar a secção "Validação" do `CLAUDE.md`: comandos `docker build --build-arg BASE=…` e `tests/idempotence.sh`, referência ao CI, sem Alpine. Atualizar também as regras que mencionam Alpine/BusyBox como alvo. Verificação: cada comando documentado corre tal como está escrito

## Workflow follow-up

- O 1.º run real do CI só acontece depois do push, que é feito pelo utilizador. Confirmar que os jobs `lint` e `install` (3 distros) ficam verdes antes de arquivar.
- Arquivar a change depois do CI verde.
