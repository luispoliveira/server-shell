# Design

## Context

- O catálogo instala uma ferramenta por linha. Uma linha sem `url` não tem release: sem privilégios (e sem o comando presente) é saltada com motivo, que é o caso do tmux, mosh, mtr e trash-cli. Depois de instalar, `configure_<nome>` em `components/<nome>.sh` corre, e no uninstall corre `unconfigure_<nome>`.
- O `remove_component` junta o pacote apt de uma origem `apt` em `pkgs_apt` e o `print_pkgs` imprime um único `apt-get remove` no fim. O `unconfigure_<nome>` corre na mesma shell, por isso pode juntar pacotes a essa lista.
- O padrão de pergunta já existe no `components/zsh.sh` (`chsh`): pergunta só sem `--yes`, sem `SERVER_SHELL_NO_TTY` (posto pelo `update`) e com `/dev/tty`. Nos outros casos imprime o comando.
- Verificado nas imagens em 2026-12-15 (`apt-cache policy`):

  | Distro | `docker.io` | `docker-compose-v2` | `docker-compose` |
  |---|---|---|---|
  | Debian 13 | 26.1.5 | não existe | 2.26.1, instala `/usr/libexec/docker/cli-plugins/docker-compose` |
  | Ubuntu 24.04 | 29.1.3 | 2.40.3 | 1.29.2, em python (não serve) |
  | Ubuntu 26.04 | 29.1.3 | 2.40.3 | não existe |

  No Debian 13 o `docker.io` é só o daemon: o comando `docker` vem do `docker-cli`, que o `docker.io` só recomenda (o instalador usa `--no-install-recommends`). No Ubuntu o `docker.io` traz o CLI e o `docker-cli` não existe. Descoberto na implementação.

## Goals / Non-Goals

**Goals:**
- `docker` e `docker compose` funcionais nas três distros, só com pacotes da distro.
- Nada de privilégios dados sem consentimento explícito: o grupo `docker` é root sem password.
- Um uninstall que imprime em vez de remover, como nos outros pacotes apt.

**Non-Goals:**
- Repo oficial `download.docker.com`, chaves GPG e um `apt_repo` genérico (decisão do utilizador).
- Arrancar, parar ou configurar o `dockerd` (`daemon.json`, rootless, systemd).
- Instalar o Docker no macOS (Docker Desktop, colima, OrbStack, brew): o utilizador usa o Docker Desktop.
- O `~/.docker/bin` do Docker Desktop em modo "user": só o `PATH` conta (o modo por defeito liga o CLI em `/usr/local/bin`).
- `docker-buildx`: o `docker build` funciona sem ele, com o builder clássico.

## Decisions

### D1. Linha do catálogo sem release

A linha é `docker|docker|dev|docker.io||-|…`, sem brew, versão, URL nem sha256. O motor do catálogo já trata tudo:
- `present` quando `docker` existe (no macOS, o do Docker Desktop);
- no macOS sem ele, saltado: o motivo genérico "not in Homebrew" passa a pedir o Docker Desktop para o docker (uma linha no `install_tool`);
- apt com privilégios;
- saltado sem privilégios, com o motivo "no package without root or sudo, and no release".

Não há código novo no motor.

- **Alternativa rejeitada:** um `components/docker.sh` com `install_docker` próprio, que duplicaria a lógica de origem e de estado do catálogo.

### D2. O `configure_docker` instala o CLI e o compose só quando faltam

Primeiro o CLI: no Linux, com privilégios, se não há o comando `docker` depois do `docker.io` e o `pkg_available` encontra o `docker-cli`, instala-o e regista `package docker docker-cli` (Debian 13). Depois o compose:

O `configure_docker` não faz nada no macOS (o Docker Desktop traz o compose e não usa o grupo). No Linux, com privilégios, se `docker compose version` falhar, o compose é instalado assim:
- `docker-compose-v2`, quando o `pkg_available` o encontra;
- senão, `docker-compose`, quando o candidato do `apt-cache policy` é ≥ 2 (`dpkg --compare-versions`);
- senão, `log "warning: no compose v2 package; …"`.

O pacote instalado fica numa linha nova do estado, `package docker <pacote>`.

Se o compose já funciona, porque veio do repo oficial instalado por um admin, porque já foi instalado ou por uma 2.ª corrida, não faz nada. Assim, a 2.ª corrida é idempotente sem consultar o estado.

- **Alternativa rejeitada:** decidir o pacote pela distro (`OS_ID`). A existência do pacote é o que importa, e assim uma distro nova funciona sem mexer no código.
- **Porquê uma linha `package` no estado:** o uninstall só pode imprimir a remoção do que o instalador instalou. Ver no `dpkg` o que está instalado não distingue o que um admin instalou.

### D3. Grupo `docker` com o padrão do `chsh`

O `configure_docker` não faz nada quando `id -u` é 0 ou `id -nG` já inclui `docker`. Nos outros casos, com as mesmas condições do `chsh` (sem `--yes`, sem `SERVER_SHELL_NO_TTY`, com `/dev/tty` e com `has_priv`), pergunta:

```
server-shell: add <user> to the docker group? Members can get root on this machine without a password. [y/N]
```

Com `y`:
- corre `as_root usermod -aG docker <user>`;
- regista no estado a linha `group docker <user>`;
- avisa que o grupo só conta depois de sair e voltar a entrar.

Nos outros casos, imprime o aviso e o comando `sudo usermod -aG docker <user>`.

O `--yes` não acrescenta ao grupo. Um `--yes` em cloud-init não deve dar root a ninguém por efeito colateral, tal como não corre o `chsh`. O mesmo vale para o `update`: o `SERVER_SHELL_NO_TTY` faz com que não pergunte.

### D4. O `unconfigure_docker` só imprime

- Junta a `pkgs_apt` o pacote de cada linha `package docker …`. O `docker.io` já entra pelo `remove_component` quando a origem é `apt`.
- Por cada linha `group docker <user>`, imprime `sudo gpasswd -d <user> docker`.
- Tira as duas linhas do estado com `state_drop`.

Não corre comandos que precisem de root: o uninstall dos pacotes apt já é só impresso.

### D5. Testes em `tests/docker.sh`, na imagem `server-shell:nosudo`, sem o daemon

- Como root, nas três distros: origem `apt`, `docker compose version` v2, o pacote compose certo no estado, sources e keyrings iguais, e uma 2.ª corrida sem `apt-get install`. Para a última, um `apt-get` falso, à frente no `PATH`, regista as chamadas.
- Como `nosudo` (via `su`): saltado com motivo.
- `present`: com um `docker` falso no `PATH`, cujo `compose version` funciona.
- O grupo num terminal: o teste instala o `sudo` e cria um utilizador com `NOPASSWD`. O pty vem do `script`, como no `tests/selection.sh`, e responde `y` e Enter. Sem terminal (`SERVER_SHELL_NO_TTY=1`) e com `--yes`, confirma o comando impresso.
- Uninstall: comandos impressos e estado limpo.

O ficheiro é separado do das outras changes da Fase 4, para que as três possam ser aplicadas por qualquer ordem.

### D6. O apt não lê o terminal

O `apt-get update` e o `apt-get install` (`lib/common.sh`) passam a ler de `/dev/null`. Num terminal, o `apt-get install` do `docker.io` consumia a resposta já escrita para a pergunta do grupo, que ficava à espera para sempre. O apt corre não-interativo de qualquer forma, por isso nada muda para os outros componentes. Descoberto na implementação.

## Risks / Trade-offs

- **O Docker do Debian 13 é mais antigo (26.1).** → É suportado pela distro, com correções de segurança pelo Debian. Quem precisar do mais recente instala o repo oficial à mão e o instalador conta-o como `present`.
- **Os pacotes `docker.io` arrancam o `dockerd` via systemd no postinst.** Em containers sem systemd, o postinst avisa mas termina com sucesso. → Os testes só usam o cliente.
- **O grupo `docker` fica fora com `--yes`.** Quem automatiza tem de acrescentar o utilizador à mão. → O output imprime o comando exato, e o README documenta-o.
- **Novas linhas no estado (`package`, `group`).** Um uninstall total feito por uma versão antiga do instalador ignorava-as. → O instalador e o estado andam juntos no mesmo clone. O `uninstall_all` passa pelo `remove_component` → `unconfigure_docker`, que as trata.
- **Conflito no requisito "Perfis" com as changes `dev-runtimes` e `neovim`.** → Task de fecho: juntar ao delta o que as já arquivadas acrescentaram.
