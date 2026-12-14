## Why

O roadmap quer o mesmo shell em servidores Debian/Ubuntu e no Mac de quem os administra, mas hoje o instalador recusa o macOS logo no `detect_os`. Esta é a 2.ª de 3 changes da Fase 2 (`component-selection`, `macos`, `cli-catalog`). Fica antes do catálogo de ferramentas para que cada ferramenta nova já nasça com a coluna brew, em vez de ser adaptada depois.

## What Changes

- O instalador passa a suportar macOS com Homebrew, em Apple Silicon (`/opt/homebrew`) e Intel (`/usr/local`).
- Sem Homebrew, termina com exit ≠ 0 antes de alterar ficheiros e mostra o comando oficial para o instalar. Nunca o instala por si (regra: nada de scripts remotos).
- No macOS, recusa correr como root (o brew não corre como root).
- Se o brew existe mas não está no `PATH`, o instalador encontra-o em `/opt/homebrew/bin` ou `/usr/local/bin` e usa-o.
- zsh: no macOS usa o `/bin/zsh` do sistema e não instala nada. O shell de login lê-se com `dscl` em vez de `getent`; a pergunta do `chsh` mantém-se igual.
- starship: no macOS instala-se com `brew install starship`.
- `profile/.zshrc`: quando o brew existe num dos dois caminhos e não está no `PATH`, corre o `brew shellenv`, para que as ferramentas do brew (o starship incluído) estejam disponíveis num shell novo.
- CI: um job `macos-latest` corre o novo `tests/macos.sh` (instalação completa numa HOME descartável, 2.ª corrida idempotente, arranque do zsh sem stderr).
- README: o macOS passa para os sistemas suportados, com o requisito do Homebrew.

Fora desta change: ferramentas novas (change `cli-catalog`) e fallback para binários darwin quando não há brew.

## Capabilities

### New Capabilities

Nenhuma.

### Modified Capabilities

- `shell-installer`: os sistemas suportados incluem o macOS; Homebrew obrigatório e recusa como root no macOS; os componentes zsh e starship ganham o caminho macOS.
- `shell-profile`: o `PATH` inclui o Homebrew quando existe e ainda não está no `PATH`.
- `install-validation`: o CI ganha um job macOS, e acrescenta-se a instalação completa e idempotente no macOS.

## Open Questions

Nenhuma. As decisões de explore estão em `design.md`.

## Impact

- `lib/common.sh` (`detect_os` com macOS, procura do brew, shell de login), `components/zsh.sh`, `components/starship.sh`, `profile/.zshrc`.
- `tests/macos.sh` (novo, corre fora do Docker), `tests/bootstrap.sh` (os cenários macOS passam de "não suportado" a "sem Homebrew" e "como root"), `tests/profile.sh` (`brew shellenv`).
- `.github/workflows/ci.yml` (job `macos-latest`), `CLAUDE.md` (regras e validação), `README.md`, `docs/ROADMAP.md`.
- Sem dependências novas. O job macOS usa o Homebrew que já vem no runner.
