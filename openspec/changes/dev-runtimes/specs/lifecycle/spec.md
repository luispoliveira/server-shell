## ADDED Requirements

### Requirement: doctor avisa um clone alterado
O `doctor` SHALL avisar quando o clone tem alterações locais, que fazem o `update` parar, nomeando os ficheiros alterados. O aviso SHALL NOT afetar o exit e o `doctor` SHALL NOT alterar o clone.

#### Scenario: Clone com alterações locais
- **WHEN** o `profile/mise.toml` do clone foi alterado através do symlink (por exemplo, com `mise use -g`) e se corre `server-shell doctor`
- **THEN** o output tem um aviso que nomeia `profile/mise.toml` e diz que o `update` vai parar, o exit é 0 e o ficheiro continua alterado

#### Scenario: Clone limpo
- **WHEN** o clone não tem alterações locais e se corre `server-shell doctor`
- **THEN** o output não tem nenhum aviso sobre o clone
