# Proposal

## Why

O instalador só sabe instalar. Para atualizar, é preciso correr o bootstrap outra vez. Mas uma corrida sem flags aplica de novo o perfil `minimal`, por isso volta a instalar o starship a quem o excluiu. Além disso, nunca atualiza um binário de release quando a versão fixada muda.

Desinstalar é feito à mão (ver README). O ficheiro de estado não diz de onde veio cada ferramenta nem qual era o shell anterior, por isso não há forma segura de reverter. As máquinas com a instalação antiga (oh-my-zsh) também não têm caminho de migração. É a Fase 3 do `docs/ROADMAP.md`.

## What Changes

- **Estado com origem.** Cada componente passa a ficar registado com a origem: `present` (já existia), `apt`, `brew` ou `release`. O estado regista também o shell de login anterior, quando o instalador corre `chsh`, e os ficheiros que gera (clone do antidote, bundles, symlinks `fd`/`bat`). Uma linha antiga, sem origem, conta como `present`.
- **`server-shell update`.** Faz `git pull --ff-only` no clone e volta a aplicar **só o que está instalado**, sem perguntas. Nunca acrescenta ferramentas novas de um perfil. Uma ferramenta de origem `release`, numa versão diferente da fixada no catálogo, é reinstalada.
- **`server-shell uninstall [nome]`.** Remove só o que o instalador criou: binários de release em `~/.local/bin`, symlinks, bundles, o clone do antidote e o `include.path` do delta. Para os pacotes apt/brew, imprime o comando para os remover.
  - Repõe o backup **mais antigo** de cada ficheiro; os outros ficam no disco e são listados.
  - Recusa remover um componente de que outro instalado depende.
  - Sem nome, remove tudo, repõe o shell anterior (pergunta num terminal, senão imprime o `chsh`) e apaga no fim o clone e o estado.
- **`server-shell list`.** Mostra os componentes selecionáveis, se estão instalados, a origem e a versão.
- **`server-shell doctor`.** Verifica os symlinks do estado, as versões mínimas das ferramentas instaladas, o locale e o shell de login.
- **CLI no PATH.** O `install` liga `~/.local/bin/server-shell` ao `bin/server-shell` do clone.
- **Migração do oh-my-zsh.** Se existir `~/.oh-my-zsh`, o `install` move-o para `~/.oh-my-zsh-<epoch>` e regista-o como backup, que o `uninstall` repõe.
  - Num terminal, pergunta antes.
  - Com `--yes`, move sem perguntar.
  - Sem terminal e sem `--yes`, ou no `update`, não mexe e imprime um aviso.
  - **BREAKING:** até agora, o `~/.oh-my-zsh` nunca era tocado.
- **Perfil por defeito.** Sem `--profile`, o perfil `minimal` só se aplica na 1.ª instalação. Com uma instalação existente, uma corrida sem `--profile` não acrescenta os componentes de nenhum perfil. O menu continua a perguntar o perfil.
- **BREAKING:** `bin/server-shell update` deixa de ser um subcomando desconhecido.

## Capabilities

### New Capabilities
- `lifecycle`: comandos que gerem uma instalação existente: `update`, `uninstall`, `list`, `doctor` e o CLI no PATH.

### Modified Capabilities
- `shell-installer`: muda o subcomando desconhecido no cenário do CLI; o estado passa a ter origem, shell anterior e ficheiros gerados; o `~/.oh-my-zsh` passa a poder ser movido para backup (migração); o `~/.local/bin/server-shell` é ligado.
- `component-selection`: o perfil `minimal` por defeito só se aplica sem instalação anterior.
- `tool-catalog`: uma ferramenta instalada por release numa versão diferente da fixada é reinstalada.
- `install-validation`: o CI corre os cenários de ciclo de vida (update, uninstall, migração) nas três distros e no macOS.

## Impact

- **Código:** `bin/server-shell` (subcomandos novos), `lib/common.sh` (formato do estado, reposição de backups), `lib/catalog.sh` (origem e versão fixada), `components/zsh.sh` (regista o shell anterior), `components/antidote.sh` (regista os ficheiros gerados), `components/delta.sh` (remoção do include).
- **Testes:** um `tests/lifecycle.sh` novo; `tests/idempotence.sh` e `tests/macos.sh` ajustados ao novo formato do estado; `.github/workflows/ci.yml`.
- **Docs:** `README.md` (secções Update e Uninstall, CLI no PATH, migração) e `docs/ROADMAP.md` (Fase 3).
- **Compatibilidade:** os estados escritos por versões anteriores continuam a ser lidos (linha sem origem = `present`).
