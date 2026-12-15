# Spec Delta

## ADDED Requirements

### Requirement: Ciclo de vida testado
O CI SHALL correr, em cada distro da matriz e no runner macOS, os cenários de `update`, `uninstall` por componente, `uninstall` total, `list`, `doctor` e migração do oh-my-zsh. O `uninstall` total SHALL ser verificado contra a máquina de antes da instalação: os ficheiros do utilizador iguais e nenhum ficheiro do server-shell restante.

#### Scenario: uninstall deixa resíduos
- **WHEN** depois do `uninstall` total ainda existe `~/.zsh_plugins.zsh`
- **THEN** o job falha e nomeia o ficheiro

#### Scenario: Ciclo completo
- **WHEN** o job corre install, update, uninstall total e install outra vez
- **THEN** cada passo termina com exit 0 e o zsh interativo arranca sem stderr depois de cada install
