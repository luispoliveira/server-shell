# Roadmap: server-shell 2026–2027

Proposta de evolução do instalador. Hoje o instalador é fixo: instala sempre oh-my-zsh, dois plugins, `.zshrc` e o tema. O objetivo é passar a um instalador **modular**, em que escolhes o que é instalado, que corre em **Debian/Ubuntu e macOS** e que também sabe atualizar e desinstalar.

## Decisões tomadas

| Tema | Decisão |
|------|---------|
| Sistemas | Debian/Ubuntu (apt) e macOS (Homebrew). O Alpine sai do âmbito. |
| Escolha | Menu interativo quando há terminal, e flags/env vars para Docker, cloud-init e scripts. |
| Componentes | Shell + prompt, CLI modernas, dev runtimes, editor + tmux. |
| Permissões | Usa `sudo` quando existe. Sem `sudo`, instala binários em `~/.local/bin`. |
| Shell | zsh + **antidote** (plugins) + **starship** (prompt). O oh-my-zsh sai. |
| Ciclo de vida | Install, update, uninstall e overrides locais por servidor. |
| Testes | GitHub Actions: shellcheck, matriz Debian/Ubuntu em containers e runner macOS. |

## Contexto 2026–2027

O que mudou, ou vai mudar, e afeta o instalador:

- **Distros suportadas.** As versões-alvo são Ubuntu 24.04 LTS, Ubuntu 26.04 LTS e Debian 13 (trixie).
  - O Ubuntu 22.04 sai do suporte standard em abril de 2027, por isso fica em best-effort até lá.
  - O Debian 12 já saiu do suporte regular, e o Debian 14 (forky) deve chegar em 2027.
  - No macOS, as versões-alvo são as duas últimas, só com Homebrew. Isto cobre Apple Silicon (`/opt/homebrew`) e Intel (`/usr/local`).
- **Pacotes do apt desatualizados.** Alguns pacotes do apt são antigos demais para o que queremos usar:
  - O `fzf --zsh` precisa de fzf ≥ 0.48, mas o Ubuntu 24.04 tem a 0.44.
  - Os plugins atuais de Neovim (LazyVim) pedem Neovim ≥ 0.11, mas o Ubuntu 24.04 tem a 0.9.
  - O instalador tem de verificar a versão disponível e, se for antiga, descarregar o binário da release no GitHub.
- **Nomes diferentes no Debian/Ubuntu.** O `bat` instala-se como `batcat` e o `fd` como `fdfind`. É preciso criar symlinks em `~/.local/bin`.
- **Runtimes.**
  - **Node:** o 20 já está em EOL; o 22 chega a EOL em abril de 2027; o 24 está em manutenção e o 26 é o LTS ativo desde outubro de 2026 (EOL em abril de 2029). A partir do 27 sai uma major por ano e todas passam a LTS em outubro. O default deve ser o LTS mais recente, via mise.
  - **PHP:** o 8.1 já está em EOL e o 8.2 deixa de ter correções de segurança no fim de 2026. Os defaults devem ser o 8.4/8.5.
  - **Python:** o 3.10 chega a EOL em outubro de 2026; o 3.15 saiu em outubro de 2026.
- **Locale.** O `.zshrc` atual força `LC_ALL=en_US.UTF-8`. Em imagens Debian/Ubuntu mínimas esse locale não está gerado. O zsh arranca sem avisos (verificado em Debian 13, Ubuntu 24.04 e 26.04), mas o `LC_ALL` fica a apontar para um locale que não existe, e outros programas podem avisar ou cair para `C`. A correção é usar `C.UTF-8` quando `en_US.UTF-8` não existir.
- **`curl | sh`.** O stdin é o pipe do `curl`, por isso o menu tem de ler de `/dev/tty`. Além disso, todo o script deve ficar dentro de uma função `main` chamada na última linha, para que um download incompleto não execute metade do script.
- **oh-my-zsh.** Para usar 3 plugins, carrega centenas de ficheiros. O antidote gera um bundle estático e o arranque fica bem mais rápido. O starship funciona igual em zsh e bash, em Linux e macOS.

## Arquitetura proposta

O instalador passa a ser um bootstrap pequeno. Faz clone do repo para `~/.local/share/server-shell` e corre a partir daí, o que deixa o `update` reduzido a `git pull` mais nova execução.

```
tools/install.sh          # bootstrap POSIX: verifica git/curl, clona/atualiza, chama bin/server-shell
bin/server-shell          # CLI: install | update | uninstall | list | doctor
lib/common.sh             # detetar SO/pkg manager, sudo, log, backup, link, estado
components/<nome>.sh      # um ficheiro por componente: install / uninstall / is_installed
profile/                  # zshrc, starship.toml, tmux.conf, nvim/ (ligados por symlink)
```

- **Componentes:** cada componente é um ficheiro com 3 funções, sem framework.
  - A ordem e as dependências são uma linha `DEPENDS="zsh"` no topo do ficheiro.
  - A instalação segue uma ordem fixa: pacote do sistema (apt/brew), depois binário de release se o pacote for antigo ou não existir, depois `~/.local/bin`.
- **Estado:** a lista do que foi instalado e dos backups feitos fica em `~/.local/state/server-shell/`. É isso que o `uninstall` usa para remover e repor.
- **Config:** os ficheiros de config são ligados por symlink a partir do clone, para que o `git pull` os atualize. Os overrides locais são `~/.zshrc.local` e `~/.env`, que o instalador carrega mas nunca escreve.

### Interface

```sh
# interativo (menu com checkboxes via /dev/tty)
sh -c "$(curl -fsSL https://raw.githubusercontent.com/luispoliveira/server-shell/master/tools/install.sh)"

# não interativo
curl -fsSL …/install.sh | sh -s -- --profile server --yes
curl -fsSL …/install.sh | sh -s -- --with starship,fzf,zoxide --without docker
SERVER_SHELL_PROFILE=dev SERVER_SHELL_YES=1 sh install.sh        # para Dockerfile/cloud-init

server-shell update            # git pull + reaplica o que está instalado
server-shell uninstall [nome]  # tudo ou um componente; repõe backups
server-shell list              # componentes, instalados ou não, e versão
server-shell doctor            # verifica PATH, locale, versões mínimas, fontes
```

- **Sem TTY e sem flags:** aplica o perfil `minimal` sem perguntar.
- **Precedência:** flags, depois env vars, depois o menu.

### Perfis e componentes

| Grupo | Componente | Debian/Ubuntu | macOS | minimal | server | dev |
|-------|-----------|---------------|-------|:-:|:-:|:-:|
| Shell | zsh (+ `chsh`) | apt | nativo | ✓ | ✓ | ✓ |
| Shell | antidote + autosuggestions, syntax-highlighting, completions | git | git | ✓ | ✓ | ✓ |
| Shell | starship (config portada do tema atual) | apt onde existe, senão release fixada com sha256 → `~/.local/bin` | brew | ✓ | ✓ | ✓ |
| CLI | fzf | apt se ≥ 0.48, senão release | brew | | ✓ | ✓ |
| CLI | ripgrep, fd, bat, jq | apt (+ symlinks `fd`/`bat`) | brew | | ✓ | ✓ |
| CLI | eza, zoxide, btop | apt (24.04+/Debian 13), senão release | brew | | ✓ | ✓ |
| Dev | mise + Node 26, Python 3.15 | release → `~/.local/bin` | brew | | | ✓ |
| Dev | Docker + compose v2 | pacotes da distro (`docker.io`, + `docker-cli` no Debian 13, + compose v2) | Docker Desktop (nada instalado) | | | ✓ |
| Editor | Neovim ≥ 0.11 + config mínima | apt onde é ≥ 0.11 (Ubuntu 26.04), senão release em árvore → `~/.local/lib/neovim` | brew | | | ✓ |
| Editor | tmux + config (com OSC52 para copiar para o clipboard local via SSH) | apt | brew | | ✓ | ✓ |
| Shell | fzf-tab, zsh-history-substring-search | antidote | antidote | | ✓ | ✓ |
| Shell | atuin (histórico pesquisável, sync opcional com servidor próprio) | release → `~/.local/bin` | brew | | opcional | opcional |
| Git | delta (diffs com cores e lado a lado, ligado no `~/.gitconfig` via include) | apt (`git-delta`) | brew | | ✓ | ✓ |
| Git | lazygit | apt se existir, senão release | brew | | opcional | ✓ |
| Git | gh | apt, senão release (sem o repo apt oficial) | brew | | | opcional |
| Disco | ncdu | apt | brew | | ✓ | ✓ |
| Logs | lnav | apt | brew | | ✓ | ✓ |
| Containers | lazydocker | release | brew | | ✓ | ✓ |
| Remoto | mosh | apt | brew | | opcional | opcional |
| Extra | dust, duf, yazi, yq, sd, tealdeer, xh, doggo, mtr, hyperfine, dive, trash-cli | apt se existir, senão release | brew | | opcional | opcional |

- **Aliases e funções do `.zshrc` atual:** `us-*`, `instructor` e `rename-master` ficam iguais e passam para o perfil base. O indicador docker do prompt sai: dependia do `DOCKER_MACHINE_NAME` (docker-machine, descontinuado) e usava emoji.
- **Opcional:** o componente não entra no perfil, mas aparece no menu e pode ser pedido com `--with`.
- **Componentes "Extra":** são ferramentas avulsas sem config. Cada uma é uma linha num ficheiro de catálogo (nome, pacote apt, pacote brew, repo de release), não um ficheiro em `components/`.

## Fases

### Fase 1: base (dez 2026 – jan 2027)

- [x] O `install.sh` passa a ser bootstrap: `main()` no fim, `set -eu`, verificação de `git`/`curl` com uma mensagem clara. Clona `SERVER_SHELL_REPO` (substitui o `REPO_RAW`) e corre `bin/server-shell install`, um CLI que por agora só tem `install`. _(change `modular-installer`)_
- [x] Criar `lib/common.sh` com: deteção de SO e versão, `sudo` opcional, backup e symlink, ficheiro de estado. O macOS era recusado até à Fase 2 (suportado desde a change `macos`). _(change `modular-installer`)_
- [x] Componentes zsh, antidote, starship. O zsh vem do apt; sem privilégios falha e pede a um administrador; o `chsh` só corre com TTY e depois de perguntar, senão imprime o comando. O antidote é um clone fixado que gera o bundle estático na instalação (carrega `lib/` e os plugins `git`/`docker` do oh-my-zsh sem o framework). O starship vem do apt onde existe, senão da release fixada com sha256 verificado em `~/.local/bin` (nunca `curl | sh`). A config reproduz o tema atual só em ASCII: `[user@host] dir (branch *) $`, user a vermelho e bold quando é root, `$` sempre igual e sem 🐳. _(change `modular-installer`)_
- [x] Corrigir o locale: `en_US.UTF-8` se estiver gerado, senão `C.UTF-8`. _(change `modular-installer`)_
- [x] Suportar `~/.zshrc.local`, carregado no fim do `.zshrc` para poder sobrepor-se a tudo. _(change `modular-installer`)_
- [x] Trocar o `Dockerfile` para `debian:13-slim`, com `ARG BASE` para testar Ubuntu 24.04 e 26.04 no mesmo ficheiro. Substitui o `docker/ubuntu.Dockerfile` previsto, que seria uma cópia. _(change `test-harness`)_
- [x] Criar o CI: shellcheck e uma matriz de containers (Debian 13, Ubuntu 24.04, Ubuntu 26.04) que corre o install duas vezes, para confirmar que é idempotente. Também verifica que a imagem é a distro pedida, que usa a working tree e que a 1.ª instalação ficou completa. _(change `test-harness`)_

### Fase 2: escolha (fev – mar 2027)

- [x] Flags `--profile`, `--with`, `--without`, `--yes` e as env vars equivalentes (a flag ganha à env var; uma corrida só acrescenta). zsh e antidote ficam base, fora da seleção, e o starship é o 1.º componente selecionável. _(change `component-selection`)_
- [x] Menu interativo em POSIX `sh` via `/dev/tty`, em dois passos: perfil, depois lista numerada em que escreves os números a ligar/desligar. Não depende de `whiptail`/`dialog`, que não existem no macOS. _(change `component-selection`)_
- [x] Componentes CLI (fzf, rg, fd, bat, eza, zoxide, btop, jq) como linhas de um `catalog.txt` e não um ficheiro cada: brew no macOS, apt se houver privilégios e a versão chegar, senão release com sha256 fixado (`tools/pin` gera as linhas); o que não se instala é saltado e listado, sem abortar. Traz o `DEPENDS` (fzf-tab → fzf) e a integração no `.zshrc` só com nomes novos (`z`, `ll`, Ctrl-R). _(change `cli-catalog`)_
- [x] Plugins fzf-tab e zsh-history-substring-search, num 2.º bundle carregado depois do `compinit` (com o autosuggestions e o syntax-highlighting, pela ordem que estes plugins exigem). _(change `cli-catalog`)_
- [x] Componentes do perfil `server`: delta (ligado ao git por um `include.path` no `~/.gitconfig`), ncdu, lnav, lazydocker. O tmux ganha a config OSC52; sem `sudo` é saltado, porque não tem release estática. _(change `cli-catalog`)_
- [x] Catálogo de componentes "Extra" e opcionais: atuin (sem sync configurado), lazygit (no perfil `dev`), gh (apt ou release, sem o repo apt oficial), mosh, dust, duf, yazi, yq (nunca do apt, que tem outro yq), sd, tealdeer, xh, doggo, mtr, hyperfine, dive, trash-cli. _(change `cli-catalog`)_
- [x] Suporte a macOS com Homebrew (sem brew falha e aponta para brew.sh; nunca como root; zsh do sistema; starship pelo brew; `brew shellenv` no `.zshrc`) e job `macos-latest` no CI a correr o `tests/macos.sh`. Intel fica só na procura do brew, sem job próprio. _(change `macos`)_

### Fase 3: ciclo de vida (abr – mai 2027)

- [x] `server-shell update`, `uninstall [nome]`, `list` e `doctor`. O estado regista a origem de cada ferramenta (`present`/`apt`/`brew`/`release`, e a versão das releases); o uninstall só remove o que o instalador criou e imprime o comando para os pacotes apt/brew, sem os remover; o update só reaplica o instalado, sem perguntas, e reinstala uma release quando a versão fixada muda. _(change `lifecycle`)_
- [x] O uninstall repõe o backup mais antigo do `.zshrc` (e dos outros ficheiros substituídos) e, num terminal, pergunta antes de repor o shell anterior (`chsh`); sem terminal imprime o comando. _(change `lifecycle`)_
- [x] Migração a partir da instalação atual: o `~/.oh-my-zsh` é movido para um backup (num terminal depois de perguntar, ou com `--yes`), em vez de removido, e o uninstall repõe-no junto com o `.zshrc` antigo. _(change `lifecycle`)_

### Fase 4: dev e editor (jun – set 2027)

- [x] mise com Node 24 e Python 3.14, com as versões num `profile/mise.toml` versionado e ligado em `~/.config/mise/config.toml`. O mise vem da release fixada no catálogo (brew no macOS), e não do repo apt do mise, para funcionar igual com e sem root. Uma falha do `mise install` só avisa, e o uninstall deixa `~/.local/share/mise`. _(change `dev-runtimes`)_
- [x] Docker dos pacotes da distro (`docker.io` + compose v2), sem o repo oficial nem chaves GPG; o grupo `docker` só com `y` num terminal (com o aviso de que equivale a root), senão imprime o `usermod`. No macOS não instala nada: conta o Docker Desktop. O uninstall só imprime a remoção dos pacotes e o `gpasswd -d`. _(change `docker`)_
- [x] Neovim ≥ 0.11 com uma config mínima própria (`profile/nvim/init.lua`, só opções e sem plugins, ligada em `~/.config/nvim`). Vem do brew no macOS, do apt só onde é ≥ 0.11 (Ubuntu 26.04), senão da release fixada, que é uma árvore (`bin/`, `lib/`, `share/`) e por isso fica em `~/.local/lib/neovim` com a marca `tree:` no catálogo. O tmux já tinha sido entregue no `cli-catalog`. _(change `neovim`)_

### Fase 5: manutenção (out – dez 2027)

- [ ] Promover o Debian 14 à matriz do CI (`debian:14-slim`) quando sair. Até lá, o forky já corre no job mensal como `debian:testing`, não bloqueante _(change `drift-check`)_. O Ubuntu 22.04 nunca esteve na matriz, por isso não há nada a retirar.
- [x] Rever os defaults de runtimes: o `profile/mise.toml` passa a Node 26 (LTS ativo desde out. 2026) e Python 3.15, ambos com build pré-compilado no mise. Em Debian/Ubuntu, o mise instala o `libatomic1`, de que o Node 26 precisa e que falta nas imagens slim. Um `update` ativa-os e deixa as versões anteriores em `~/.local/share/mise`. _(change `runtimes-bump`)_
- [x] Corrida mensal (e manual) do próprio `ci.yml` contra as imagens mais recentes, com o `debian:testing` não bloqueante, e o `tools/apt-report` no job summary de cada distro: a origem que o instalador escolheria (apt ou release, com o `apt_ok` do instalador) e os pacotes apt novos para ferramentas que o catálogo só tira da release. Só reporta, sem PRs automáticos. _(change `drift-check`)_
- [x] Prompt com mais contexto, só ASCII e cada elemento só quando se aplica: ambiente do servidor (`SERVER_SHELL_ENV` no `~/.env`, `PROD` a vermelho, o resto a amarelo; o `install` pergunta-o no fim ou recebe `--env`), caminho ao estilo fish (`/v/log`), `[exit]`, `took Ns` (≥ 5 s), `%jobs`, e no git `+ahead -behind` e `MERGING`/`REBASING n/m`. _(change `prompt-context`)_

## Fora de âmbito

- **PHP e composer:** saíram da Fase 4 por decisão do utilizador. Via mise, o PHP compila a partir do código-fonte; via Sury/ondrej, precisa de repos apt de terceiros.
- **Alpine, RHEL e outras distros:** a arquitetura por componentes permite acrescentá-las depois, com um backend `apk`/`dnf` em `lib/common.sh`.
- **Hardening de servidor** (ssh, firewall, fail2ban): não é shell. Se for preciso, fica num repo à parte.
- **Releases versionadas com checksum:** para já instala sempre do `master`. Reavaliar quando outras pessoas usarem o instalador.

## Riscos

- **`curl | sh`:** só o bootstrap (`tools/install.sh`) corre assim. Nenhum componente corre scripts remotos: vêm do apt/brew ou de releases com versão e sha256 fixados no `catalog.txt`.
- **`chsh`:** pede a password ao utilizador e em containers não tem efeito. Com `--yes`, o instalador salta o `chsh` e avisa.
- **Fontes:** o starship usa símbolos Nerd Font. Por defeito, a config fica limitada a símbolos ASCII/Unicode básicos, para cumprir a regra do `CLAUDE.md` de o prompt ser legível sem fontes especiais.
