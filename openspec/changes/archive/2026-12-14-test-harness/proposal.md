# Proposal

## Why

A Fase 1 do `docs/ROADMAP.md` vai reescrever o instalador por inteiro: bootstrap, `lib/common.sh` e componentes. Hoje não há CI, e o único teste é uma imagem `node:24-alpine`. Essa imagem corre numa distro que sai do âmbito e não verifica nada além de "o build passou". Antes da reescrita é preciso um harness que corra o instalador **atual** nas distros-alvo. Só assim se apanham regressões da change `modular-installer`.

## What Changes

- **BREAKING (teste local):** o `Dockerfile` troca `node:24-alpine` por `debian:13-slim` e deixa de configurar o yarn. O Alpine deixa de ser testado.
- O `Dockerfile` passa a aceitar `ARG BASE` (`debian:13-slim` por defeito, `ubuntu:24.04` e `ubuntu:26.04`), para testes locais e para o CI. Isto substitui o `docker/ubuntu.Dockerfile` do roadmap (ver design.md, decisão 1).
- Novo `tests/idempotence.sh` (POSIX), que corre dentro da imagem e verifica a 2.ª corrida do instalador.
- As imagens continuam a instalar a partir da working tree (`REPO_RAW=file://…`) e não do `master` no GitHub.
- Novo workflow de GitHub Actions com estes passos:
  - `sh -n` e `shellcheck -s sh` em `tools/install.sh` e `tests/*.sh`;
  - `zsh -n` nos ficheiros de `profile/`;
  - matriz Debian 13 / Ubuntu 24.04 / Ubuntu 26.04 que corre o instalador **duas vezes** no mesmo container e verifica o resultado.
- Correção em `tools/install.sh` dos 3 avisos SC2086 (linhas 8, 11 e 20): `${ZSH_CUSTOM:-~/.oh-my-zsh}` passa a `"${ZSH_CUSTOM:-$HOME/.oh-my-zsh}/…"`. Pôr só aspas partia o `~`, por isso o `~` passa a `$HOME`. O comportamento não muda.
- O `CLAUDE.md` (secção "Validação") passa a referir os novos Dockerfiles e o CI, e deixa de mencionar o Alpine.

## Capabilities

### New Capabilities
- `install-validation`: o que o repositório garante verificar automaticamente sobre o instalador. Inclui as distros testadas, as verificações estáticas e o critério de "instalação bem-sucedida e idempotente". A `modular-installer` e as fases seguintes vão estendê-la (macOS na Fase 2, Debian 14 na Fase 5).

### Modified Capabilities
- (nenhuma: ainda não existem specs)

## Decisões

| # | Questão | Decisão |
|---|---------|---------|
| 1 | Critério de idempotência | Exit 0 nas duas corridas e `zsh -i -c exit` sem erro. O `~/.zshrc`, o tema e a lista de plugins ficam iguais aos da 1.ª corrida. Backups `~/.zshrc-<ts>` extra são tolerados por agora e a `modular-installer` aperta este critério. |
| 2 | Avisos de `setlocale` | Nesta change o CI **não** falha com stderr no arranque do zsh. A spec documenta isto, e a `modular-installer` liga o check na mesma task em que corrige o locale. |
| 3 | Shellcheck | É bloqueante desde já. Os 3 avisos SC2086 corrigem-se nesta change. |
| 4 | Ubuntu 22.04 | Fica fora da matriz, que é Debian 13, Ubuntu 24.04 e Ubuntu 26.04. |

## Impact

- **Ficheiros:**
  - alterados: `Dockerfile`, `tools/install.sh` (3 linhas de quoting), `CLAUDE.md`;
  - novos: `tests/idempotence.sh` e `.github/workflows/ci.yml`.
- **Dependências:** nenhuma no runtime do instalador. O CI usa imagens oficiais `debian`/`ubuntu` e o `shellcheck` do runner.
- **Fora de âmbito:** o runner macOS (Fase 2), a reescrita do instalador (`modular-installer`) e a correção do locale (`modular-installer`).
