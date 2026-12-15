## Why

Os perfis `server` e `dev` existem desde a change `component-selection`, mas instalam o mesmo que o `minimal`, porque o starship é o único componente selecionável. A Fase 2 do roadmap pede ~30 ferramentas (CLI modernas, perfil `server`, opcionais e "Extra"). Há duas dificuldades:
- no Ubuntu 24.04, o apt fica abaixo do necessário (por exemplo, fzf 0.44 quando o `fzf --zsh` pede ≥ 0.48);
- 12 dos 23 projetos não publicam checksums nas releases.

Por isso, é preciso um mecanismo único que escolha a origem de cada ferramenta e verifique tudo o que é descarregado. Esta é a última change da Fase 2 e fica numa só change, por decisão do utilizador.

## What Changes

- **Catálogo de ferramentas:** uma linha por ferramenta, com perfis, pacote apt e versão mínima, pacote brew, release fixada (URL por arquitetura, caminho do binário, sha256 x86_64/aarch64) e descrição. Cada linha é um componente selecionável como os de `components/`.
- **Origem de cada ferramenta:**
  - macOS: brew;
  - Debian/Ubuntu com privilégios: apt, se o pacote existe e chega à versão mínima;
  - caso contrário: a release fixada em `~/.local/bin`, com o sha256 verificado.
  - O `yq` nunca vem do apt (o pacote com esse nome é outra ferramenta).
- **Ferramentas já presentes:** contam como instaladas só se a versão chegar à mínima. Um fzf 0.44 do apt leva a release para `~/.local/bin`, que está à frente no `PATH`.
- **Sem binário possível** (sem privilégios e sem release estática, como tmux, mosh, mtr e trash-cli; download falhado; zip sem `unzip`): o componente é saltado com aviso e listado no fim. O exit é 0 e o componente não fica no estado.
- **Nomes do Debian:** symlinks `fd` → `fdfind` e `bat` → `batcat` em `~/.local/bin`.
- **`DEPENDS`:** um componente pode depender de outro (o fzf-tab depende do fzf). A seleção inclui as dependências, e `--without` de uma dependência de algo selecionado dá erro.
- **Componentes opcionais:** não pertencem a nenhum perfil, mas aparecem no menu desmarcados e entram com `--with`.
- **Ferramentas:** fzf, ripgrep, fd, bat, eza, zoxide, btop e jq, para as CLI; delta, ncdu, lnav, lazydocker e tmux, do perfil `server`; lazygit (dev); e, como opcionais, atuin, gh, mosh, dust, duf, yazi, yq, sd, tealdeer, xh, doggo, mtr, hyperfine, dive e trash-cli.
- **starship:** passa a ser uma linha do catálogo. O `components/starship.sh` fica só com a config (ligar o `starship.toml`). Muda uma coisa: um checksum errado passa a saltar o starship em vez de terminar com erro.
- **Plugins** `fzf-tab` (depende do fzf) e `zsh-history-substring-search`, nos perfis `server` e `dev`. O bundle do antidote divide-se em antes e depois do `compinit`: o fzf-tab tem de carregar depois dele e antes do autosuggestions e do syntax-highlighting, que passam também para o 2.º bundle.
- **tmux:** `profile/tmux.conf`, com o clipboard por OSC52, ligado em `~/.tmux.conf`.
- **delta:** o instalador acrescenta `include.path` para `profile/delta.gitconfig` ao `~/.gitconfig`, uma só vez, e regista-o no estado. **É o 1.º ficheiro do utilizador em que o instalador escreve.**
- **`.zshrc`:** só nomes novos, cada um só quando a ferramenta existe: `fzf --zsh`, `zoxide init zsh` (`z`), `atuin init zsh`, e os aliases `ll`/`la`/`lt` com o eza. Não redefine `ls`, `cat`, `find`, `grep` nem `cd`.
- **`tools/pin <nome> <versão>`:** um script de manutenção que descarrega as duas arquiteturas e imprime a linha do catálogo com os sha256.
- **README:** perfis, ferramentas, regra de origem, saltados e o include no `~/.gitconfig`.

## Capabilities

### New Capabilities

- `tool-catalog`: como as ferramentas do catálogo são instaladas: origem por sistema, versão mínima, release com sha256 fixado, nomes do Debian, componentes saltados, e o script de pin.

### Modified Capabilities

- `component-selection`:
  - os perfis passam a ter conteúdo diferente;
  - há componentes opcionais e dependências;
  - o cenário do menu deixa de assumir que o starship é o número 1.
- `shell-installer`:
  - o `~/.tmux.conf` é ligado por symlink;
  - o `~/.gitconfig` passa a poder receber o include do delta e mais nada.
- `shell-profile`:
  - plugins opcionais carregados depois do `compinit`;
  - integração das ferramentas no `.zshrc`.
- `install-validation`: o CI instala o perfil `server` com e sem privilégios, e no macOS.

## Open Questions

Nenhuma. As decisões de explore (uma só change, sha256 fixado com pin script, avisa e salta, só nomes novos no `.zshrc`, include no `~/.gitconfig`, gh como as outras ferramentas, atuin sem sync) estão em `design.md`.

## Impact

- **Código novo:** `lib/catalog.sh` (motor), `catalog.txt` (dados), `tools/pin`, `components/tmux.sh` e `components/delta.sh` (só config), `components/fzf-tab.sh` e `components/history-substring-search.sh` (só metadados), `profile/tmux.conf`, `profile/delta.gitconfig` e `profile/zsh_plugins_post.txt`.
- **Código alterado:** `bin/server-shell` (lista com o catálogo, `DEPENDS`, saltados, `configure_*`, 2.º bundle), `components/starship.sh` (só config), `profile/zsh_plugins.txt` e `profile/.zshrc`. O `Dockerfile` dá `unzip` e `bzip2` à imagem `nosudo`.
- **Testes:**
  - novo `tests/catalog.sh` (formato do catálogo; instalação do perfil `server` com e sem privilégios; saltados; Ubuntu 24.04 com fzf da release);
  - alterados `tests/idempotence.sh`, `tests/profile.sh`, `tests/selection.sh`, `tests/bootstrap.sh` e `tests/macos.sh` (perfil `server`).
- **CI:** `.github/workflows/ci.yml`. O CI fica mais lento e mais dependente da rede, porque cada distro descarrega ~25 releases sem privilégios.
- **Docs:** `README.md`, `CLAUDE.md` e `docs/ROADMAP.md`.
- **Dependências:** nenhuma nova no instalador. O `unzip` só é usado se existir.
