# Spec Delta

## ADDED Requirements

### Requirement: Corrida agendada contra imagens recentes
O CI SHALL correr uma vez por mês, e quando for pedido à mão, os mesmos jobs e verificações que corre em push, contra as imagens mais recentes de cada tag da matriz e no macOS. Uma falha numa distro da matriz ou no macOS SHALL fazer falhar essa corrida, como em push.

#### Scenario: Corrida mensal
- **WHEN** chega o dia 1 de um mês
- **THEN** o workflow do CI corre sem nenhum push, com os jobs de Debian 13, Ubuntu 24.04, Ubuntu 26.04 e macOS

#### Scenario: Corrida manual
- **WHEN** um mantenedor lança o workflow do CI à mão no GitHub
- **THEN** corre com os mesmos jobs da corrida mensal

#### Scenario: Imagem nova parte a instalação
- **WHEN** a imagem mais recente de `ubuntu:24.04` faz falhar a instalação, numa corrida mensal
- **THEN** a corrida falha e o job de Ubuntu 24.04 aparece como falhado

### Requirement: Debian testing não bloqueante
As corridas agendadas e manuais SHALL incluir também um job `debian:testing` com as mesmas verificações das outras distros. Uma falha nesse job SHALL ficar visível no job, mas SHALL NOT fazer falhar a corrida. As corridas de push e PR SHALL NOT incluir o `debian:testing`.

#### Scenario: Falha só no testing
- **WHEN** numa corrida mensal todas as distros da matriz passam e o job `debian:testing` falha
- **THEN** a corrida termina com sucesso e o job `debian:testing` aparece com a falha

#### Scenario: Push sem testing
- **WHEN** o CI corre por um push
- **THEN** não há nenhum job `debian:testing`

#### Scenario: Distro certa no testing
- **WHEN** o job `debian:testing` verifica que a imagem é a distro pedida
- **THEN** a verificação passa numa imagem `debian:testing-slim`, que não tem `VERSION_ID`

### Requirement: Relatório do apt por distro
O repositório SHALL ter um comando de manutenção que, numa distro Debian/Ubuntu com privilégios, lista para cada ferramenta do catálogo o pacote apt, o candidato do apt, a versão mínima, a versão fixada da release e a origem que o instalador escolheria (apt ou release). O comando SHALL NOT alterar o catálogo nem instalar pacotes.

#### Scenario: apt suficiente
- **WHEN** o catálogo tem uma ferramenta com pacote apt cujo candidato é ≥ à versão mínima (ou que não tem mínima)
- **THEN** a linha dessa ferramenta indica a origem apt e o candidato

#### Scenario: apt abaixo da mínima
- **WHEN** o candidato do apt de uma ferramenta é inferior à versão mínima do catálogo
- **THEN** a linha indica a origem release e que o apt está abaixo da mínima

#### Scenario: Pacote inexistente
- **WHEN** o pacote apt de uma ferramenta do catálogo não tem candidato na distro
- **THEN** a linha indica a origem release e que não há pacote apt

#### Scenario: apt novo para uma ferramenta sem pacote no catálogo
- **WHEN** o catálogo não tem pacote apt para uma ferramenta (`-`) e o apt da distro tem um pacote com o nome da ferramenta
- **THEN** a linha indica a origem release e assinala esse pacote, com o candidato, para ser revisto

#### Scenario: Nada muda
- **WHEN** o comando corre
- **THEN** o `catalog.txt` e a lista de pacotes instalados (`dpkg -l`) ficam iguais

### Requirement: Relatório nas corridas agendadas
Nas corridas agendadas e manuais, o CI SHALL publicar o relatório do apt de cada distro Debian/Ubuntu (incluindo o `debian:testing`) no resumo do job dessa distro. As corridas de push e PR SHALL NOT gerar o relatório.

#### Scenario: Relatório visível
- **WHEN** uma corrida mensal termina
- **THEN** o resumo de cada job Debian/Ubuntu tem a tabela do relatório do apt dessa distro

#### Scenario: Push sem relatório
- **WHEN** o CI corre por um push
- **THEN** nenhum job tem o relatório do apt no resumo
