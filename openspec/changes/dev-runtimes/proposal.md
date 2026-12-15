## Why

O perfil `dev` tem hoje só o que o `server` tem e mais o lazygit: falta a primeira peça da Fase 4 do roadmap, que são runtimes de desenvolvimento (Node e Python) em versões suportadas, sem depender do que cada distro traz. No apt, o Ubuntu 24.04 tem Node 18 e Python 3.12; o Node 20 já está em EOL e o Python 3.10 chega a EOL em outubro de 2026. O mise instala e troca versões por utilizador, sem root, e as versões ficam num ficheiro versionado.

Esta é uma das três changes da Fase 4 (`dev-runtimes`, `docker` e `neovim`). O PHP saiu do âmbito por decisão do utilizador.

## What Changes

- **mise no catálogo:** uma linha nova com o binário raw da release do GitHub (sem arquivo), com versão e sha256 fixados por `tools/pin`. No macOS vem do brew. Em Debian/Ubuntu vem sempre da release, mesmo com root: não usa o apt nem o repo apt do mise. Pertence ao perfil `dev`.
- **Versões dos runtimes:** num ficheiro versionado, `profile/mise.toml`, com `node = "24"` e `python = "3.14"` (major/minor fixados, não `lts`/`latest`). O ficheiro é ligado por symlink em `~/.config/mise/config.toml`, com backup do ficheiro anterior.
- **Instalação dos runtimes:** depois de instalar o mise, o instalador corre `mise install`. Se falhar (rede, por exemplo), avisa e continua: o mise fica instalado e o `server-shell update` volta a tentar.
- **`.zshrc`:** ativa o mise (`mise activate zsh`) só quando o comando existe, como as outras ferramentas.
- **Uninstall do mise:** remove o binário da release e o symlink da config, repondo o backup. Os runtimes em `~/.local/share/mise` **não** são apagados: o uninstall imprime o caminho para o utilizador os apagar se quiser.
- **Update:** volta a correr o `mise install`, por isso uma versão nova no `profile/mise.toml` chega com o `git pull`.
- **`doctor`:** avisa quando o clone tem alterações locais, que fazem o `update` parar. O caso típico é um `mise use -g`, que escreve no `profile/mise.toml` do clone através do symlink.
- **README, CLAUDE.md e roadmap:** o PHP passa para "Fora de âmbito"; o item do mise fica marcado.

## Capabilities

### New Capabilities

- `dev-runtimes`: o mise como gestor de runtimes: a config versionada, a instalação dos runtimes, a falha da instalação dos runtimes e o que o uninstall deixa.

### Modified Capabilities

- `component-selection`: o perfil `dev` passa a ter o mise (requisito "Perfis").
- `shell-profile`: o `.zshrc` ativa o mise quando existe (requisito "Integração das ferramentas").
- `lifecycle`: o `doctor` avisa quando o clone tem alterações locais, como as que um `mise use -g` faz no `profile/mise.toml` através do symlink (requisito novo "doctor avisa um clone alterado").

## Open Questions

Nenhuma. As decisões tomadas em explore foram estas:
- PHP fora do âmbito;
- mise pela release do catálogo, sem o repo apt;
- `node = "24"` e `python = "3.14"` fixados;
- o uninstall não apaga os runtimes.

A forma de instalar o Python (binário pré-compilado ou compilação) é a predefinida do mise. Fica verificada por um teste na task 1 e não muda o comportamento especificado.

## Impact

- **Código novo:** `components/mise.sh` (só `configure_mise`/`unconfigure_mise`) e `profile/mise.toml`.
- **Código alterado:** `catalog.txt` (linha do mise) e `profile/.zshrc` (ativação).
- **Testes:**
  - novo `tests/mise.sh`, com origem, config, runtimes, falha do `mise install`, uninstall e update;
  - alterado `tests/profile.sh`, para cobrir a ativação e o arranque sem o mise;
  - alterado `tests/macos.sh`, para cobrir o `--with mise`.
- **CI:** um passo novo em `.github/workflows/ci.yml` para o `tests/mise.sh`. Descarrega Node e Python em cada distro, por isso fica mais lento e mais dependente da rede.
- **Docs:** `README.md`, `CLAUDE.md` e `docs/ROADMAP.md`.
- **Dependências:** nenhuma nova no instalador. Os runtimes vêm do mise, que verifica os próprios downloads.
