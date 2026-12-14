# Tasks

Pré-requisito: a change `test-harness` está arquivada (proposal, "Pré-requisitos"). Todos os testes correm dentro da imagem de teste (`docker build --build-arg BASE=… .`) e repetem-se nas 3 bases antes de cada task de implementação ser dada como feita.

## 1. Imagem de teste, bootstrap e CLI

- [x] 1.1 Reescrever o `Dockerfile` e criar o `.dockerignore`, como na decisão 10 do design: sem zsh, `COPY . /src`, `git init` mais commit da working tree, utilizador `nosudo`, `SERVER_SHELL_REPO=/src sh /src/tools/install.sh`. Verificação: com o instalador antigo, o build falha no `RUN` do install, porque o instalador antigo não instala o zsh nem conhece `SERVER_SHELL_REPO`. Assim fica demonstrado que a imagem exige o instalador novo
- [x] 1.2 Teste primeiro: escrever em `tests/bootstrap.sh` os cenários "Download truncado", "Falta o git", "Clone com alterações locais", "Subcomando desconhecido" e "macOS" (com um `uname` stub). Cada cenário usa um `HOME` temporário. Confirmar que falham contra o `tools/install.sh` atual
- [x] 1.3 Implementar o `tools/install.sh` (bootstrap: `set -eu`, `main` na última linha, verificação de `git`/`curl`, clone ou `pull --ff-only`, exec do `bin/server-shell install`), o `bin/server-shell` (subcomando `install`, uso e exit ≠ 0 para o resto) e o `lib/common.sh` (`log`/`die`, `detect_os`, `priv`, `pkg_available`, `pkg_install`). Verificação: os cenários da 1.2 passam nas 3 bases, e o `shellcheck -s sh` passa sem avisos nos 3 ficheiros

## 2. Symlinks, backups e estado

- [x] 2.1 Teste primeiro: acrescentar ao `tests/bootstrap.sh` os cenários ".zshrc existente", "Symlink já correto", "Registo de backup", "oh-my-zsh de uma instalação antiga" (`~/.oh-my-zsh`, `~/.env` e `~/.zshrc.local` ficam byte a byte iguais) e "Reinstalação" (sem backups novos, estado igual). Confirmar que falham
- [x] 2.2 Implementar o `link_file` e o `state_add` no `lib/common.sh` (decisão 6), e a ligação de `~/.zshrc` e `~/.config/starship.toml` no `install`. Verificação: os cenários da 2.1 passam nas 3 bases

## 3. Componente zsh

- [x] 3.1 Teste primeiro: acrescentar ao `tests/bootstrap.sh` os cenários "zsh em falta sem privilégios" (`PATH` sem `zsh` e sem `sudo`, como `nosudo`), "Utilizador sem sudo" (nenhum `apt-get` é executado: um stub de `apt-get` no `PATH` regista chamadas), "Sem TTY" (o output contém `chsh -s`) e "Já é zsh". O cenário "zsh em falta como root" é coberto pelo build da imagem, que não tem zsh. Confirmar que falham
- [x] 3.2 Implementar o `components/zsh.sh` (`install_zsh`: apt com privilégios; `die` sem privilégios; `chsh` só com TTY, como na decisão 7). Verificação: os cenários da 3.1 passam e o build instala o zsh nas 3 bases

## 4. antidote, plugins e arranque do zsh

- [x] 4.1 Teste primeiro: escrever em `tests/profile.sh` os cenários "Aliases git do oh-my-zsh" (`gst`), "Sem oh-my-zsh como framework", "Arranque numa imagem slim" (exit 0 e stderr vazio) e "Histórico persistente" (`HISTFILE` definido, `SAVEHIST` > 0, `share_history` ativo). No CI, `docker run --network none … zsh -i -c exit` com o stderr vazio cobre o cenário "Arranque sem rede". Confirmar que falham
- [x] 4.2 Implementar o `components/antidote.sh` (clone fixado e bundle na instalação), o `profile/zsh_plugins.txt` e a parte do `profile/.zshrc` que carrega o bundle e o `compinit` (decisões 4 e 8). Fixar a tag do antidote na última release estável. Verificação: os cenários da 4.1 passam nas 3 bases, incluindo sem rede

## 5. starship e prompt

- [x] 5.1 Teste primeiro: acrescentar ao `tests/profile.sh` os cenários "Fora de um repositório", "Repositório com alterações", "Só ASCII", "Root" e "Comando falhado", usando `starship prompt` com o ANSI removido para a forma e com o ANSI para as cores. Acrescentar ao `tests/bootstrap.sh` os cenários "Checksum errado" (carregar `components/starship.sh` e redefinir o sha256) e "Ubuntu 24.04 como root" (`~/.local/bin/starship` existe e o apt não foi usado para o starship). Confirmar que falham
- [x] 5.2 Implementar o `components/starship.sh` (decisão 5; fixar `STARSHIP_VERSION` e os sha256 de `x86_64`/`aarch64` na última release estável) e o `profile/starship.toml` (decisão 9). Ligar o `eval "$(starship init zsh)"` no `.zshrc` e remover o `profile/luispoliveira.zsh-theme`. Verificação: os cenários da 5.1 passam nas 3 bases

## 6. Resto do perfil

- [x] 6.1 Teste primeiro: acrescentar ao `tests/profile.sh` os cenários "Locale en_US em falta" (imagem slim → `C.UTF-8`), "Locale en_US gerado" (instalar `locales` e gerar `en_US.UTF-8` no container → `en_US.UTF-8`), "starship em ~/.local/bin" (PATH), "Override de alias", "Sem ficheiros locais" e "Modo instrutor por variável". Confirmar que falham
- [x] 6.2 Terminar o `profile/.zshrc` pela ordem da decisão 8: locale, PATH, `~/.env`, aliases `us-*`, `instructor`, `rename-master`, `INSTRUCTOR` e `~/.zshrc.local` no fim. Verificação: os cenários da 6.1 passam nas 3 bases e o `zsh -n profile/.zshrc` passa

## 7. Harness de idempotência e CI

- [x] 7.1 Teste primeiro: reescrever o `tests/idempotence.sh` (decisão 10: 1.ª corrida se não houver estado, verificação de ficheiros e symlinks, `~/.zshrc` igual a `/src/profile/.zshrc`, stderr vazio, snapshot, 2.ª corrida e diff). Teste ao teste:
  - confirmar que sai com exit 1 quando se apaga o bundle estático;
  - confirmar que sai com exit 1 quando a 2.ª corrida cria um backup (substituir o symlink do `~/.zshrc` por um ficheiro antes da 2.ª corrida);
  - confirmar que sai com exit 1 quando um `source` em falta escreve no stderr.
- [x] 7.2 Correr o `tests/idempotence.sh` como root e como `nosudo` (`docker run --user nosudo`) nas 3 bases, e confirmar exit 0. Verificação do cenário "Utilizador sem sudo" de `install-validation`: no `nosudo`, o `~/.local/bin/starship` existe
- [x] 7.3 Atualizar o `.github/workflows/ci.yml` (decisão 11: `lint` sobre todos os scripts; `install` com build, verificação da distro, `idempotence.sh` root e `nosudo`, `bootstrap.sh`, `profile.sh`, arranque com `--network none`, e `zsh -n` só no `.zshrc`). Verificação: o `actionlint` passa sem erros e cada passo `run:` é igual a um comando que passou nas tasks anteriores
- [x] 7.4 Correções do verify. Teste primeiro: em `tests/bootstrap.sh`, um marcador no `.git` do clone tem de sobreviver à 2.ª corrida (cenário "Clone existente"); confirmar que falha com um bootstrap que apaga e volta a clonar. Depois: o `install_antidote` só mostra o progresso do `antidote bundle` quando este falha. Verificação: os 3 scripts de teste passam nas 3 bases

## 8. Documentação

- [x] 8.1 Atualizar o `CLAUDE.md`:
  - a estrutura (`bin/`, `lib/`, `components/`, `profile/starship.toml`, `profile/zsh_plugins.txt`, sem o tema);
  - as regras (`SERVER_SHELL_REPO` em vez de `REPO_RAW`; o `install.sh` é só o bootstrap);
  - a validação (comandos dos 3 scripts de teste, `--user nosudo`, `--network none`).

  Verificação: cada comando documentado corre tal como está escrito
- [x] 8.2 Atualizar o `docs/ROADMAP.md`, segundo a regra do `CLAUDE.md`: marcar os 5 itens restantes da Fase 1 com `_(change `modular-installer`)_` e reescrever os que divergiram (por exemplo, o `chsh` só com TTY e o starship por release verificada). Verificação: nenhum item da Fase 1 fica `[ ]` sem dizer o que falta

## Workflow follow-up

- Fazer push e confirmar que o CI fica verde nas 3 distros (root e `nosudo`) antes de arquivar.
- Arquivar a change. Isto exige que a `test-harness` já esteja arquivada (delta MODIFIED de `install-validation`).
