# Design

## Context

O `ci.yml` tem três jobs: `lint`, a matriz Docker (`base: debian:13-slim, ubuntu:24.04, ubuntu:26.04`) e o `macos`, e só corre em `push`/`pull_request`. A decisão entre apt e release está no `apt_ok` de `lib/catalog.sh`: pacote ≠ `-`, candidato com privilégios e `dpkg --compare-versions` contra a mínima. O `tools/pin` já é um comando de manutenção que faz `source` de `lib/common.sh` e `lib/catalog.sh`. Em 2026-12-15, o `debian:testing-slim` tem `ID=debian`, `VERSION_CODENAME=forky` e não tem `VERSION_ID`. O `detect_os` só olha para o `ID`, por isso o instalador já corre lá.

## Goals / Non-Goals

**Goals:**
- Uma só definição dos jobs, partilhada pelas corridas de push e pelas agendadas.
- O relatório decide a origem com o mesmo código do instalador.

**Non-Goals:**
- Abrir issues ou PRs automáticos, ou escrever no `catalog.txt`.
- Detetar versões novas das releases (isso é o `tools/pin`) ou LTS novos de runtimes (o Node passa a ter um calendário anual previsível).
- Ajustar os testes por distro para o forky. As expectativas dos testes ramificam por `$ID:$VERSION_ID`; por exemplo, o `tests/neovim.sh` espera release fora do Ubuntu 26.04, mas o forky tem o neovim 0.12 no apt. Essas falhas no job `debian:testing` são precisamente o sinal que se procura. São corrigidas na change que promove o Debian 14 à matriz.

## Decisions

### Triggers no próprio `ci.yml`, sem workflow novo
O `on:` ganha `schedule: - cron: '0 6 1 * *'` e `workflow_dispatch:`. A lista de distros vem de uma expressão:

```yaml
base: ${{ fromJSON((github.event_name == 'schedule' || github.event_name == 'workflow_dispatch') && '["debian:13-slim","ubuntu:24.04","ubuntu:26.04","debian:testing-slim"]' || '["debian:13-slim","ubuntu:24.04","ubuntu:26.04"]') }}
continue-on-error: ${{ matrix.base == 'debian:testing-slim' }}
```

*Alternativa considerada:* um `drift.yml` que chama o `ci.yml` com `workflow_call` e um input de distros extra. Daria dois ficheiros e um input só para isto. A expressão mantém tudo num só sítio, ao custo de uma linha comprida. Também se considerou um `drift.yml` com os passos copiados, mas os dois ficheiros acabariam por divergir.

As imagens são sempre as mais recentes, porque o runner não tem cache de imagens entre corridas: o `docker build` faz pull da tag. Não há nada a fazer.

### Verificação da distro com `VERSION_ID` ausente
O passo "image is the requested distro" compara `$ID:${VERSION_ID:-testing}` com `${BASE%-slim}`. Assim, o `debian:testing-slim` dá `debian:testing`. É uma expansão por defeito e não um caso especial no YAML.

### `tools/apt-report`: reutiliza `apt_ok`
Faz `source` de `lib/common.sh` e `lib/catalog.sh` como o `tools/pin`, e para cada `cat_names`:
- `cat_load`;
- o candidato vem de `apt-cache policy "$c_apt"`;
- a origem é `apt` se `apt_ok`, senão `release`;
- a razão é uma de: `apt < min`, `no apt package`, `not in catalog`.

Para `c_apt = -`, se `pkg_available "$name"`, a coluna de nota diz `apt has <name> <candidato>: review`. É o caso do `yq` no forky, cujo pacote pode ser outro programa e por isso pede revisão humana.

A saída é uma tabela markdown no stdout, com a distro (`PRETTY_NAME`) como título. O exit é 0 sempre que lê o catálogo, e o comando falha (`die`) fora de Debian/Ubuntu ou sem privilégios, porque sem eles o `pkg_available` dá sempre falso e o relatório seria falso.

O `apt_update_once` (que já é chamado pelo `pkg_available`) atualiza as listas do apt, mas não instala nada. *Alternativa considerada:* reimplementar a comparação no script. Foi descartada porque o relatório poderia divergir do que o instalador faz.

### Passo no job da matriz
Um passo `if: github.event_name == 'schedule' || github.event_name == 'workflow_dispatch'` corre o `docker run --rm --entrypoint sh server-shell:nosudo /src/tools/apt-report >> "$GITHUB_STEP_SUMMARY"`. Usa a imagem `nosudo` como root, a mesma do `tests/catalog.sh`. Fica antes dos testes, para que o relatório apareça mesmo quando um teste falha (com `if: always()`, mais a condição do evento).

### Testes no `tests/catalog.sh`
Um catálogo falso com 4 linhas cobre os cenários da spec. Os pacotes são reais e existem em todas as distros:

| Linha | Pacote apt | Mínima | Origem esperada |
|-------|-----------|--------|-----------------|
| `aptok` | `bash` | sem mínima | apt |
| `aptold` | `bash` | `999` | release (`apt < min`) |
| `nopkg` | `server-shell-no-such-pkg` | | release (`no apt package`) |
| `bash` | `-` | | release, com nota "apt has bash" |

Mais um cenário de "nada muda": o `catalog.txt` e o `dpkg -l` ficam iguais.

O `lib/catalog.sh` fixa `CATALOG="$ROOT/catalog.txt"`, por isso o teste usa o `repo_copy` com o `catalog.txt` substituído, como o teste do `tools/pin`. Não se acrescenta uma variável de override.

## Risks / Trade-offs

- **[Ruído mensal do forky até ao lançamento]** → É aceite (decisão do explore). O job fica `continue-on-error` e as falhas são o checklist da futura change do Debian 14.
- **[Falha só no testing não envia email]** → O GitHub só avisa quando o workflow falha. Quem mantém o repo tem de abrir a corrida mensal, e o summary do relatório já obriga a isso.
- **[Job `macos` mensal sem runner]** → É o mesmo comportamento do push: é cancelado e volta a correr só esse job.
- **[`cron` do GitHub desativado ao fim de 60 dias sem atividade no repo]** → O GitHub desativa workflows agendados em repos inativos e avisa por email. Basta reativar. Fica documentado no README, junto ao `apt-report`.

## Migration Plan

Não há migração: é só CI e um comando de manutenção. Se for preciso reverter, basta tirar os triggers e o passo do `ci.yml`.
