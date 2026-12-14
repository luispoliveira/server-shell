# Design

## Context

Hoje o `cmd_install` em `bin/server-shell` faz `source` de `components/zsh.sh`, `antidote.sh` e `starship.sh` por ordem fixa e liga o `.zshrc` e o `starship.toml`. O `tools/install.sh` faz `exec sh … install` sem argumentos. O estado (`~/.local/state/server-shell/state`) só regista `backup` e `link`. Já existe uma pergunta via `/dev/tty` (o `chsh`, em `components/zsh.sh`) com o teste `(exec </dev/tty) 2>/dev/null`. O `.zshrc` faz `source ~/.zsh_plugins.zsh` sem guarda e guarda o starship com `$+commands[starship]`.

Esta é a 1.ª de 3 changes da Fase 2; as outras são `macos` e `cli-catalog`. Motivação: ver proposal.md.

## Goals / Non-Goals

**Goals:**
- Resolver a seleção (perfil + with − without) a partir das flags, das env vars ou do menu, antes de instalar qualquer coisa.
- Metadados dos componentes declarados no próprio ficheiro, para a change `cli-catalog` só ter de acrescentar ficheiros e linhas de catálogo.

**Non-Goals:**
- `DEPENDS` e ordenação por dependências: nenhum componente selecionável desta change depende de outro. A 1.ª dependência real (fzf-tab → fzf) chega na change `cli-catalog`, e o `DEPENDS` vem com ela.
- Catálogo de ferramentas, componentes novos, macOS e qualquer forma de remoção.

## Decisions

### D1. Componentes base fora da seleção
O zsh, o antidote e o `.zshrc` instalam-se sempre. O `.zshrc` faz `source` do bundle do antidote sem guarda, e um server-shell sem zsh não faz sentido. Torná-los selecionáveis obrigaria a guardas no `.zshrc` e a uma regra "obrigatório" sem utilidade.
*Alternativa:* uma flag `REQUIRED` por componente, com `--without zsh` a dar erro próprio. Dá mais código para o mesmo resultado; com a regra escolhida, `zsh` é simplesmente um nome desconhecido na seleção.

### D2. Metadados no cabeçalho de cada componente
Cada componente selecionável declara, numa linha própria no topo do `components/<nome>.sh`:
```sh
PROFILES="minimal server dev"
DESCRIPTION="prompt [user@host] dir (branch *)"
```
O `bin/server-shell` lê estas linhas com `sed` sem fazer `source` do ficheiro, para que os metadados de um componente não sobrescrevam os de outro. Os selecionáveis são os ficheiros com `PROFILES`, por ordem alfabética, que é também a numeração do menu. Os base (`zsh.sh`, `antidote.sh`) não têm `PROFILES` e são instalados pela lista `BASE="zsh antidote"` do CLI, que fixa a ordem (a alfabética poria o antidote antes do zsh). A instalação faz `source` do ficheiro e chama `install_<nome>`, como hoje.
*Alternativas:* `PROFILES="base"` nos ficheiros base, rejeitado porque a ordem continuaria a precisar de uma lista; ou uma tabela central em `bin/server-shell`, rejeitada porque obriga a editar dois sítios por componente. A change `cli-catalog` acrescenta um catálogo para as ferramentas sem ficheiro; o resolver passa então a juntar as duas fontes.

### D3. Ordem de resolução
```
parse flags  -->  aplicar env vars aos campos sem flag  -->  validar nomes/perfil
     |                                                            |
     v                                                            v
houve flag ou env?  --não-->  há /dev/tty?  --sim-->  menu (perfil + toggles)
     | sim                         | não
     v                             v
perfil (def. minimal) + with - without          perfil minimal
     |
     v
seleção final = base + seleção + já instalados (state)  -->  instalar
```
Toda a validação (perfil desconhecido, nome desconhecido, o mesmo nome em with e without) acontece antes da 1.ª instalação, para que um erro não deixe nada a meio. Os componentes já registados no estado entram na corrida (D5), por isso uma 2.ª corrida reaplica-os de forma idempotente.

### D4. Menu em `sh` puro
O menu faz `read -r` de `/dev/tty` e `printf` para `/dev/tty`, sem `whiptail`/`dialog` (que não existem no macOS). As marcas guardam-se numa string de nomes separados por espaços, sem arrays (POSIX). Um EOF em qualquer `read` termina com `die` antes de instalar.

### D5. Corridas só acrescentam
O estado ganha linhas `component\t<nome>`, escritas com o `state_add` existente depois de cada `install_<nome>` terminar sem erro. Assim, um componente instalado mas desmarcado continua instalado e não é removido. No menu aparece como `[x] starship (installed)`; tentar desmarcá-lo mostra `remove it with: server-shell uninstall starship (phase 3)`. As instalações da Fase 1 não têm linhas `component`; a 1.ª corrida da Fase 2 regista-as, porque o `install_*` de algo já instalado retorna 0.

### D6. `--yes` e o `chsh`
O `--yes` exporta `SERVER_SHELL_YES=1`, e o `install_zsh` trata-o como "sem TTY": não pergunta e imprime o comando `chsh`. Nesta change não há mais nenhuma pergunta.

### D7. Teste do menu com pseudo-terminal
Os containers do CI não têm TTY. O `tests/selection.sh` corre o `install` dentro do `script -qec '<cmd>' /dev/null` (util-linux/bsdutils, que já existe em Debian/Ubuntu), que cria um pty. Assim, o `/dev/tty` existe e o input chega por pipe ao `script`. Os cenários de flags e env vars correm sem `script`.

## Risks / Trade-offs

- [O input dado ao `script` por pipe pode chegar antes de o menu o ler, ou perder-se] → cada cenário verifica o estado final (componentes instalados), não o texto exato do ecrã; se o `script` se mostrar frágil, alimentar as linhas com um pequeno atraso no pipe.
- [Os perfis são iguais até à change `cli-catalog`] → aceitável; os testes de perfil verificam só o mecanismo (perfil válido/inválido).
- [`sed` sobre o cabeçalho: um `PROFILES=` mal formatado faz o componente desaparecer em silêncio] → o `tests/selection.sh` verifica que o `starship` aparece na lista de selecionáveis.

## Migration Plan

Nada a migrar à mão. Uma máquina da Fase 1 que corre o bootstrap sem opções e sem terminal fica igual (perfil `minimal` = o que já tinha) e ganha as linhas `component` no estado.
