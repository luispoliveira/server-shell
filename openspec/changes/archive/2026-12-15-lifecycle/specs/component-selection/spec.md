# Spec Delta

## MODIFIED Requirements

### Requirement: Seleção por flags
O `install` SHALL aceitar `--profile <nome>`, `--with <a,b>`, `--without <a,b>` e `--yes`. A seleção SHALL ser os componentes do perfil (sem `--profile`, o do requisito Perfil por defeito), mais os de `--with`, menos os de `--without`. `--with` e `--without` aceitam nomes separados por vírgulas (um valor vazio é uma lista vazia) e podem repetir-se. Uma opção desconhecida, ou sem valor, SHALL mostrar o uso e terminar com exit ≠ 0.

#### Scenario: Excluir um componente
- **WHEN** se corre `server-shell install --without starship` numa máquina sem starship
- **THEN** ficam instalados os componentes base e o starship não é instalado

#### Scenario: Componente desconhecido
- **WHEN** se corre `server-shell install --with foo`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, e a mensagem nomeia `foo` e lista os componentes selecionáveis

#### Scenario: Mesmo nome em with e without
- **WHEN** se corre `server-shell install --with starship --without starship`
- **THEN** termina com exit ≠ 0, antes de alterar ficheiros, e a mensagem nomeia `starship`

#### Scenario: Opção desconhecida
- **WHEN** se corre `server-shell install --foo`
- **THEN** o uso é mostrado e o exit é ≠ 0, sem alterar nada


### Requirement: Escolha do modo
O menu SHALL aparecer só quando há terminal (`/dev/tty` legível) e não foi dada nenhuma flag nem env var de seleção (`--profile`, `--with`, `--without`, `--yes` ou as env vars equivalentes). Sem terminal e sem flags/env vars, o instalador SHALL aplicar o perfil `minimal` sem perguntar quando não há instalação registada. Quando há, SHALL só reaplicar os componentes instalados.

#### Scenario: Sem terminal e sem opções
- **WHEN** o `install` corre sem terminal e sem flags nem env vars, numa máquina sem instalação
- **THEN** aplica o perfil `minimal` e não lê de `/dev/tty`

#### Scenario: Terminal com flags
- **WHEN** o `install` corre num terminal com `--profile server`
- **THEN** o menu não aparece

#### Scenario: Bootstrap repetido sem terminal
- **WHEN** a instalação foi feita com `--without starship` e o bootstrap corre de novo sem terminal e sem opções
- **THEN** o starship continua por instalar

## ADDED Requirements

### Requirement: Perfil por defeito
Sem `--profile`, o perfil SHALL ser o `minimal` quando não há instalação registada no estado. Quando há, SHALL ser nenhum: a corrida só acrescenta os componentes de `--with`.

#### Scenario: --with sobre uma instalação sem starship
- **WHEN** a instalação foi feita com `--without starship` e se corre `server-shell install --with dust`
- **THEN** o dust é instalado e o starship não
