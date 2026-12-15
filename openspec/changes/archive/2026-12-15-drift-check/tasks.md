# Tasks

## 1. `tools/apt-report`

- [x] 1.1 Escrever primeiro os testes em `tests/catalog.sh`, numa secção `--- tools/apt-report ---`. Usam o `repo_copy` com o catálogo falso de 4 linhas do design (`aptok`, `aptold`, `nopkg`, `bash` com `-`) e verificam:
  - a origem e a razão de cada linha;
  - a nota "apt has bash";
  - o título com o `PRETTY_NAME`;
  - o exit 0;
  - que o `catalog.txt` e o `dpkg -l` ficam iguais.
  Confirmar que falham sem o script: `docker build --target nosudo . -t server-shell:nosudo && docker run --rm --entrypoint sh server-shell:nosudo /src/tests/catalog.sh`.
- [x] 1.2 Escrever o `tools/apt-report` (POSIX `sh`, `set -eu`, `source` de `lib/common.sh` e `lib/catalog.sh`, `detect_os`, `die` sem privilégios e no macOS), com a tabela markdown do design. Verificar que o `tests/catalog.sh` passa em Debian 13, Ubuntu 24.04 e Ubuntu 26.04 (`--build-arg BASE=…`).
- [x] 1.3 Acrescentar o `tools/apt-report` às listas do `sh -n` e do shellcheck: o job `lint` do `ci.yml` e o bloco de validação do `CLAUDE.md`. Verificar com o shellcheck 0.9.0 (`koalaman/shellcheck:v0.9.0`) sem avisos.
- [x] 1.4 Documentar:
  - no `README.md`, junto a "Pin a new tool version": o que o `tools/apt-report` mostra, como correr num container (`docker run … sh /src/tools/apt-report`), que só lê, e que o GitHub desativa o cron em repos inativos;
  - no `CLAUDE.md`: a linha na Estrutura e o comando na Validação.
  Verificar que o comando documentado corre tal como está escrito no `server-shell:nosudo`.

## 2. CI agendado

- [x] 2.1 No `.github/workflows/ci.yml`:
  - acrescentar `schedule` (`0 6 1 * *`) e `workflow_dispatch`;
  - pôr a lista de distros da matriz numa expressão `fromJSON`, com o `debian:testing-slim` só nas corridas agendadas e manuais, e `continue-on-error` só para ele;
  - mudar a verificação da distro para `$ID:${VERSION_ID:-testing}`.
  Verificar localmente que a verificação dá `debian:testing` numa build `--build-arg BASE=debian:testing-slim` e continua a dar `debian:13` na build por defeito.
- [x] 2.2 No `ci.yml`, acrescentar o passo do relatório (`if: always() && (schedule || workflow_dispatch)`), que escreve a saída do `tools/apt-report` no `$GITHUB_STEP_SUMMARY`. Verificar com `docker run --rm --entrypoint sh server-shell:nosudo /src/tools/apt-report` em cada distro: a tabela é markdown válida e no forky aparece a nota do `yq`.
- [x] 2.3 Depois do push, lançar o workflow à mão (`gh workflow run ci -R luispoliveira/server-shell`) e confirmar:
  - existem os 4 jobs Docker e o `macos`;
  - o `debian:testing` não faz falhar a corrida;
  - o summary de cada job tem o relatório;
  - um push normal continua sem o testing e sem o relatório.

## 3. Roadmap

- [x] 3.1 Em `docs/ROADMAP.md`:
  - o item 3 da Fase 5 fica `[x]` com `` _(change `drift-check`)_ ``;
  - o item 1 é reescrito: "o forky corre no job mensal como `debian:testing` (não bloqueante); falta promover o `debian:14-slim` à matriz quando sair". Fica `[ ]` e sem a parte do Ubuntu 22.04, que nunca esteve na matriz.
  Verificar que o texto bate com o que o `ci.yml` faz.

## 4. Integração

- [x] 4.1 Correr a validação completa do `CLAUDE.md` nas três distros. O CI de push tem de ficar verde, com os mesmos 3 jobs Docker de antes.

## Workflow follow-up

- Arquivar a change depois da corrida manual (2.3) e do CI verde.
