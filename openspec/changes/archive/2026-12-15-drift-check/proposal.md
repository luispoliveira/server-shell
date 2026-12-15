# Proposal

## Why

O CI só corre em push e PR. Se ninguém mexer no repo, ninguém fica a saber quando uma imagem nova parte a instalação (um point release, um pacote apt que muda), nem quando o apt de uma distro já tem uma ferramenta que hoje vem da release. O Debian 14 (forky) também ainda não saiu, mas o `debian:testing` já mostra diferenças, por exemplo o neovim 0.12 e o `yq` 4.x no apt. Esta change cumpre os itens 1 (em parte) e 3 da Fase 5 do roadmap.

## What Changes

- **Corrida mensal do CI:** o workflow `ci` passa a correr também por `schedule` (dia 1 de cada mês) e por `workflow_dispatch`, sempre contra as imagens mais recentes de cada tag.
- **`debian:testing` só nas corridas mensais e manuais:** entra como distro extra, não bloqueante. Uma falha aparece no job, mas não faz falhar o workflow. Passa para a matriz normal quando o Debian 14 sair, numa change à parte.
- **Novo `tools/apt-report`** (manutenção, POSIX `sh`): para cada ferramenta do catálogo, imprime uma tabela markdown com o pacote apt, o candidato, a versão mínima, a versão fixada da release e a origem que o instalador escolheria nessa distro com privilégios. Assinala as ferramentas sem pacote apt no catálogo (`-`) para as quais o apt já tem um pacote com o mesmo nome. Só lê: nunca escreve no catálogo nem instala nada.
- **Relatório nas corridas mensais e manuais:** em cada distro, o CI escreve a saída do `tools/apt-report` no job summary.
- **Verificação da distro:** o passo "image is the requested distro" passa a aceitar o `debian:testing`, que não tem `VERSION_ID`.
- **`docs/ROADMAP.md`:**
  - o item 3 da Fase 5 fica `[x]`;
  - o item 1 é reescrito: o forky já corre no job mensal, falta promovê-lo à matriz quando sair, e o "retirar o Ubuntu 22.04" sai, porque o 22.04 nunca esteve na matriz.
- **`README.md`** (secção de manutenção junto ao `tools/pin`) e **`CLAUDE.md`** (estrutura e validação) passam a documentar o `tools/apt-report`.

## Capabilities

### New Capabilities

(nenhuma)

### Modified Capabilities

- `install-validation`: acrescenta a corrida agendada (incluindo o `debian:testing` não bloqueante) e o relatório do apt por distro. A matriz de push/PR não muda.

## Impact

- **Ficheiros:**
  - `.github/workflows/ci.yml`;
  - `tools/apt-report` (novo);
  - `tests/catalog.sh` (testes do `apt-report`);
  - `README.md`, `CLAUDE.md` e `docs/ROADMAP.md`.
- **Instalador:** nenhuma mudança em `bin/`, `lib/`, `components/` nem no `catalog.txt`. O `apt-report` reutiliza `cat_load`/`apt_ok` de `lib/catalog.sh`, por isso a origem que reporta é a mesma que o instalador escolhe.
- **CI:** uma corrida extra por mês, com as três distros, o forky e o macOS. Os minutos de Mac já são escassos, e um job `macos` sem runner é cancelado como hoje.
- **Notificações:** o GitHub avisa por email quando um workflow agendado falha. Uma falha só no `debian:testing` não faz falhar o workflow, por isso só aparece no job e no summary.
- **Perguntas em aberto:** nenhuma. As decisões (bump manual dos runtimes à parte, o forky só no job mensal, o relatório sem PRs automáticos) foram fechadas no explore de 2026-12-15.
