# Proposal

## Why

Na corrida manual do CI de 2026-12-15 (run 49618296754), o job `debian:testing` parou no `tests/bootstrap.sh:166` com `VERSION_ID: parameter not set`. O forky não tem `VERSION_ID` no `/etc/os-release`, e os testes correm com `set -u`. Como o passo falha, os testes seguintes do job não correm, e a corrida mensal só mostra a primeira diferença do Debian 14 em vez de todas.

## What Changes

- `tests/bootstrap.sh`, `tests/neovim.sh` e `tests/docker.sh`: logo depois de ler o `/etc/os-release`, passam a definir `VERSION_ID=${VERSION_ID:-testing}`. É o mesmo valor por defeito da verificação da distro no `ci.yml`.
- **Debian 13, Ubuntu 24.04 e 26.04:** o comportamento não muda, porque têm `VERSION_ID`.
- **Forky:** os testes correm até ao fim. As expectativas que dependem da distro (por exemplo, o neovim do apt) podem continuar a falhar, e esse é o sinal que o job mensal procura.

## Capabilities

### New Capabilities

(nenhuma)

### Modified Capabilities

(nenhuma: só os testes mudam, e o requisito "Debian testing não bloqueante" de `install-validation` já pede as mesmas verificações das outras distros. `skip_specs: true`.)

## Impact

- **Ficheiros:** `tests/bootstrap.sh`, `tests/neovim.sh` e `tests/docker.sh`.
- **Instalador e CI:** nenhuma mudança no instalador nem no `ci.yml`.
- **Perguntas em aberto:** nenhuma.
