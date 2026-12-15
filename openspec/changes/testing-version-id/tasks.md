# Tasks

## 1. VERSION_ID por defeito nos testes

- [x] 1.1 Reproduzir a falha antes da correção:
  - `docker build --build-arg BASE=debian:testing-slim -t server-shell:test .`
  - `docker run --rm --entrypoint sh server-shell:test /src/tests/bootstrap.sh`
  Confirmar que pára com `VERSION_ID: parameter not set`.
- [x] 1.2 Acrescentar `VERSION_ID=${VERSION_ID:-testing}` logo depois de `. /etc/os-release`, em três sítios:
  - `tests/bootstrap.sh:165`;
  - `tests/neovim.sh:16`;
  - `tests/docker.sh:17`.
  Verificar no `debian:testing-slim` que os três testes correm até ao fim, sem erro de `set -u`. Falhas de expectativa por distro são aceites e ficam listadas no relatório.
- [x] 1.3 Verificar que as três distros da matriz continuam verdes:
  - lint (`sh -n`, shellcheck 0.9.0);
  - `tests/bootstrap.sh`, `tests/neovim.sh` e `tests/docker.sh` em Debian 13, Ubuntu 24.04 e Ubuntu 26.04.

## Workflow follow-up

- Arquivar depois do push e de uma corrida manual do CI em que o job `debian:testing` passe do `bootstrap.sh`.
