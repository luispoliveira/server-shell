# Design

## Context

- O catálogo (`catalog.txt` + `lib/catalog.sh`) já instala uma ferramenta por linha: brew no macOS, apt com privilégios e versão ≥ mínima, senão a release fixada com sha256 em `~/.local/bin`. Um ficheiro `components/<nome>.sh` com `configure_<nome>`/`unconfigure_<nome>` acrescenta config depois da instalação e desfá-la no uninstall (padrão de `starship.sh`, `tmux.sh` e `delta.sh`).
- O `update` é `git pull` seguido de `install --installed-only`, que volta a passar por `install_component` → `configure` para cada componente instalado.
- O `uninstall` de uma ferramenta de release apaga `~/.local/bin/<cmd>` e chama `unconfigure_<nome>`.
- O mise publica, para cada versão, binários raw `mise-v<versão>-linux-x64` e `mise-v<versão>-linux-arm64` (sem arquivo). O `unpack` do catálogo já trata um ficheiro que não é arquivo (copia-o com o nome do comando).

## Goals / Non-Goals

**Goals:**
- Node e Python em versões suportadas, por utilizador, sem root, em Debian/Ubuntu e macOS.
- Versões num ficheiro do repo, que a Fase 5 ("rever defaults") muda numa linha.
- Reutilizar o catálogo e o padrão `configure_*` sem mecanismos novos.

**Non-Goals:**
- PHP (fora do âmbito por decisão do utilizador), Go, Rust ou outros runtimes.
- Versões por projeto (`.mise.toml` em cada repo): isso é uso normal do mise, não papel do instalador.
- Shims do mise para shells não interativos, como scripts por ssh e cron.
- Apagar runtimes no uninstall.

## Decisions

### D1. O mise vem da release do catálogo, nunca do apt

Linha no catálogo com `apt=-`, `brew=mise`, URL do binário raw (`…/v{version}/mise-v{version}-linux-{arch}`), arquiteturas `x64,arm64` e o campo `bin` vazio. A versão e os sha256 vêm do `tools/pin mise <versão>`.

- **Porquê:** funciona igual com e sem root, e a versão é a mesma nas três distros.
- **Alternativas rejeitadas:**
  - repo apt do mise: precisa de root, de uma chave GPG e de um mecanismo `apt_repo` novo, que foi rejeitado também para o Docker;
  - `curl https://mise.run | sh`: proibido pela regra de não correr scripts remotos;
  - o pacote `mise` da distro: não existe em todas e a versão varia.

### D2. A config dos runtimes é um symlink para `profile/mise.toml`

```toml
[tools]
node = "24"
python = "3.14"
```

O ficheiro é ligado com `link_file` em `~/.config/mise/config.toml`, o config global do mise, que o mise aceita sem `mise trust`. Assim, o `git pull` do `update` traz as versões novas, como acontece com o `starship.toml` e o `tmux.conf`.

- **Alternativa rejeitada:** `mise use -g node@24 python@3.14`, que escreve o ficheiro do utilizador e não se atualiza com o `git pull`.
- **Porquê major/minor e não `lts`/`latest`:** decisão do utilizador. A mudança de versão fica visível num commit, e dentro da major ou minor o mise escolhe a última patch disponível.

### D3. O `configure_mise` corre `mise install` e só avisa se falhar

Depois do symlink, o `configure_mise` corre `mise install`. Se este falhar, faz `log "warning: …"` e devolve 0. A falha não passa para o `skipped`: o mise em si ficou instalado.

O `update` volta a passar pelo `configure` (ver Context), por isso tenta de novo sem código extra. Com os runtimes já instalados, `mise install` não faz nada e não precisa de rede.

O mise é chamado pelo caminho que o `install_tool` deixou: `~/.local/bin/mise` na release, o brew no macOS ou o comando presente. Na primeira instalação, o `PATH` do processo pode ainda não ter `~/.local/bin`.

- **Alternativa rejeitada:** marcar o mise como saltado quando os runtimes falham. Deixaria um binário instalado fora do estado, e o uninstall não o encontraria.

### D4. O `.zshrc` usa `mise activate zsh`

A linha fica no bloco de integração das ferramentas: `(( $+commands[mise] )) && eval "$(mise activate zsh)"`. O `activate` não acede à rede no arranque.

- **Alternativa rejeitada:** os shims (`~/.local/share/mise/shims` no `PATH`), que serviriam também shells não interativos. É um non-goal. Quem precisar pode pôr os shims no `~/.zshrc.local` ou no `~/.profile`.

### D5. O uninstall deixa `~/.local/share/mise`

O `unconfigure_mise` faz `restore` do `~/.config/mise/config.toml` e imprime `~/.local/share/mise`, com a nota de que tem os runtimes. O binário de release já é apagado pelo `remove_component`.

Os runtimes podem ter centenas de MB e pacotes globais (`npm -g`, `pip`) do utilizador. Apagá-los por defeito seria destrutivo e contraria o padrão de imprimir em vez de remover, que o uninstall já segue para os pacotes apt/brew.

### D6. Testes num ficheiro próprio, `tests/mise.sh`

Este ficheiro corre na imagem `nosudo`, que tem o zsh mas nenhuma instalação. Corre primeiro como root (Debian 13, Ubuntu 24.04 e 26.04 pela matriz) e depois como o utilizador `nosudo`, via `su`, como no `tests/catalog.sh`.

O cenário "sem rede para os runtimes" usa um `mise` falso no `PATH`, cujo `install` sai com erro. Assim o teste fica determinístico e não precisa de um container com `--network none`.

O ficheiro é separado do das outras duas changes da Fase 4 para que as três possam ser aplicadas por qualquer ordem.

## Risks / Trade-offs

- **O Python pode precisar de compilação nalguma distro ou arquitetura.** O mise usa, por defeito, binários pré-compilados do Python, mas, se não houver um para a plataforma, compila, e as imagens `-slim` não têm toolchain. → Mitigação: o teste "Runtimes disponíveis" corre nas três distros. Se falhar, a correção (por exemplo, forçar os pré-compilados nas settings do `profile/mise.toml`) entra nesta change antes de a dar por concluída.
- **CI mais lento e mais dependente da rede** (Node + Python por distro, ~100 MB). → Mitigação: só o `tests/mise.sh` instala os runtimes; os outros testes não selecionam o mise.
- **Os runtimes ficam fora do `install` sem terminal até haver rede.** → Mitigação: o aviso diz que o `server-shell update` (ou `mise install`) volta a tentar.
- **Conflito no requisito "Perfis" com as changes `docker` e `neovim`**, que também acrescentam um componente ao `dev`. → Mitigação: quem arquivar a 2.ª ou a 3.ª change junta ao texto do delta o que as anteriores já acrescentaram (task de fecho).
- **Releases do mise frequentes** (versão por data). → Mitigação: a versão fixada só muda com `tools/pin`. Não há atualização automática, como nas outras ferramentas.
