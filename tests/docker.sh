#!/bin/sh
# shellcheck disable=SC2016 # checks go to eval in single quotes on purpose (expanded there)
# Docker (spec: docker): distro packages only, compose v2, the docker group with consent,
# what uninstall prints. Runs as root in the "nosudo" image (zsh, nothing installed yet);
# needs the network (apt). Never starts dockerd: only the client is checked.
#   docker run --rm --entrypoint sh server-shell:nosudo /src/tests/docker.sh
set -u

SRC="${SERVER_SHELL_SRC:-/src}"
# shellcheck source=tests/helpers.sh
. "$SRC/tests/helpers.sh"
TMP=$(mktemp -d)
chmod 755 "$TMP"
trap 'rm -rf "$TMP"' EXIT
CLI="$SRC/bin/server-shell"
# shellcheck source=/dev/null
. /etc/os-release
VERSION_ID=${VERSION_ID:-testing} # debian:testing has none, and set -u would abort

# st H: the state of H; dline H KIND: the docker line of that kind (fields after the 2nd)
st() { cat "$1/.local/state/server-shell/state" 2>/dev/null; }
dline() { st "$1" | awk -F'\t' -v k="$2" '$1 == k && $2 == "docker" { print $3 }'; }
in_group() { id -nG "$1" | tr ' ' '\n' | grep -qx docker; }
compose_v2() { docker compose version 2>/dev/null | grep -Eq 'version v?2\.'; }
aptdirs() { ls -A /etc/apt/sources.list.d /etc/apt/keyrings 2>/dev/null; }

# apt-get that logs its arguments, then runs the real one
mkdir -p "$TMP/aptlog"
printf '#!/bin/sh\necho "$*" >> %s/apt.log\nexec /usr/bin/apt-get "$@"\n' "$TMP" > "$TMP/aptlog/apt-get"
chmod 755 "$TMP/aptlog/apt-get"
# apt-get install calls for a docker package (a 1st install also brings the minimal profile)
apt_installs() { grep -c '^install.*docker' "$TMP/apt.log" 2>/dev/null; }

# tty_as USER HOME INPUT ARGS: server-shell ARGS as USER in a pty fed INPUT
tty_as() {
  f=$(mktemp); chmod 755 "$f"
  printf 'cd %s && HOME=%s sh %s %s\n' "$2" "$2" "$CLI" "$4" > "$f"
  # a question that never gets its answer fails the check instead of hanging the test
  printf '%b' "$3" | timeout 600 su "$1" -s /bin/sh -c "script -qec 'sh $f' /dev/null"
}

# --- 1. nosudo, no docker: skipped -----------------------------------------------

h=$(seeded_home nosudo)
out=$(as_nosudo "$h" "sh $CLI install --with docker" 2>&1); rc=$?
check "nosudo --with docker: exit 0" [ "$rc" -eq 0 ]
check "nosudo: docker listed as skipped with the reason" out_has "docker: no package without root or sudo"
check "nosudo: no component docker in the state" eval '! st "$h" | grep -q "^component	docker	"'

# --- 2. docker already there (fake, compose working): present, nothing installed ---

mkdir -p "$TMP/fake"
printf '#!/bin/sh\ncase "$1" in --version) echo "Docker version 99.0.0, build fake" ;; compose) echo "Docker Compose version v2.99.0" ;; esac\n' > "$TMP/fake/docker"
chmod 755 "$TMP/fake/docker"
hp=$(seeded_home root)
: > "$TMP/apt.log"
out=$(HOME=$hp PATH="$TMP/fake:$TMP/aptlog:$PATH" sh "$CLI" install --with docker 2>&1); rc=$?
check "present: exit 0" [ "$rc" -eq 0 ]
check "present: origin present" [ "$(dline "$hp" component)" = present ]
check "present: no apt-get install" [ "$(apt_installs)" -eq 0 ]
check "present, compose working: no compose package recorded" [ -z "$(dline "$hp" package)" ]

# --- 3. root: docker.io and compose v2 from the distro ---------------------------

before=$(aptdirs)
h=$(seeded_home root)
out=$(HOME=$h sh "$CLI" install --with docker 2>&1); rc=$?
check "root --with docker: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "root: docker command" command -v docker
check "root: origin apt" [ "$(dline "$h" component)" = apt ]
check "root: nothing new in sources.list.d or keyrings" [ "$(aptdirs)" = "$before" ]
check "root: docker compose version is v2" compose_v2
pkgs=$(dline "$h" package | tr '\n' ' ')
case "$ID:$VERSION_ID" in
  # Debian's docker.io is the daemon only: the CLI comes from docker-cli
  debian:*) want=docker-compose wantall="docker-cli docker-compose " ;;
  *) want=docker-compose-v2 wantall="docker-compose-v2 " ;;
esac
check "root, $ID $VERSION_ID: packages recorded: $wantall(got: $pkgs)" [ "$pkgs" = "$wantall" ]
[ "$ID:$VERSION_ID" != ubuntu:24.04 ] ||
  check "root, ubuntu 24.04: docker-compose (v1) not installed" sh -c '! dpkg -s docker-compose >/dev/null 2>&1'
check "root: no question or command about the group" eval '! out_has "docker group"'

# 2nd run: no apt-get install, state the same
sum=$(st "$h" | cksum)
: > "$TMP/apt.log"
out=$(HOME=$h PATH="$TMP/aptlog:$PATH" sh "$CLI" install --with docker 2>&1); rc=$?
check "2nd run: exit 0" [ "$rc" -eq 0 ]
check "2nd run: no apt-get install" [ "$(apt_installs)" -eq 0 ]
check "2nd run: state the same" [ "$(st "$h" | cksum)" = "$sum" ]

# --- 4. the docker group, for a user with sudo ------------------------------------

# from scratch: the user's run installs docker from apt again
# shellcheck disable=SC2086 # one word per package
apt-get purge -y -qq docker.io $pkgs >/dev/null 2>&1
apt-get install -y -qq --no-install-recommends sudo >/dev/null 2>&1
for u in dev dev2; do
  useradd -m -s "$(command -v zsh)" "$u"
  echo "$u ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/$u"
done

# with_env HOME OWNER: SERVER_SHELL_ENV already in ~/.env, so the install does not ask it.
# The sudo of usermod would eat a typed-ahead answer meant for that question, and in a pty
# the read would then wait forever; the environment question has its own tests (selection.sh)
with_env() { printf 'SERVER_SHELL_ENV=dev\n' > "$1/.env"; chown "$2" "$1/.env"; }

hd=$(seeded_home dev); with_env "$hd" dev
out=$(tty_as dev "$hd" 'y\n' "install --with docker" 2>&1); rc=$?
check "answer y: exit 0" [ "$rc" -eq 0 ]
[ "$rc" -eq 0 ] || printf '%s\n' "$out"
check "answer y: asked, with the root warning" eval 'out_has "add dev to the docker group" && out_has "root"'
check "answer y: dev in the docker group" in_group dev
check "answer y: state has group docker dev" [ "$(dline "$hd" group)" = dev ]
check "answer y: says to log in again" out_has "log out and back in"
check "answer y: origin apt" [ "$(dline "$hd" component)" = apt ]

h2=$(seeded_home dev2); with_env "$h2" dev2
out=$(tty_as dev2 "$h2" '\n' "install --with docker" 2>&1)
check "Enter: dev2 not in the group" eval '! in_group dev2'
check "Enter: no group in the state" [ -z "$(dline "$h2" group)" ]

for how in "SERVER_SHELL_NO_TTY=1 sh $CLI install --with docker" "sh $CLI install --with docker --yes"; do
  case "$how" in *--yes) l=--yes ;; *) l="no terminal" ;; esac
  h2=$(seeded_home dev2)
  out=$(su dev2 -s /bin/sh -c "cd $h2 && HOME=$h2 $how" 2>&1)
  check "$l: dev2 not in the group" eval '! in_group dev2'
  check "$l: prints the usermod command and the warning" eval 'out_has "usermod -aG docker dev2" && out_has "root"'
  check "$l: no group in the state" [ -z "$(dline "$h2" group)" ]
done

h3=$(seeded_home dev); with_env "$h3" dev
out=$(tty_as dev "$h3" '\n' "install --with docker" 2>&1)
check "already in the group: no question or command" eval '! out_has "docker group"'

# --- 5. uninstall ------------------------------------------------------------------

out=$(su dev -s /bin/sh -c "cd $hd && HOME=$hd sh $CLI uninstall docker" 2>&1); rc=$?
check "uninstall docker: exit 0" [ "$rc" -eq 0 ]
check "uninstall docker: packages left installed" sh -c 'dpkg -s docker.io >/dev/null 2>&1'
for p in $wantall; do
  check "uninstall docker: apt-get remove has $p" eval 'printf "%s\n" "$out" | grep "apt-get remove" | grep -qw -- "$p"'
done
check "uninstall docker: apt-get remove with docker.io and $want" eval 'printf "%s\n" "$out" | grep "apt-get remove" | grep -q "docker.io.*$want"'
check "uninstall docker: gpasswd -d dev docker" out_has "gpasswd -d dev docker"
check "uninstall docker: dev still in the group" in_group dev
check "uninstall docker: no docker lines left in the state" eval '[ -z "$(st "$hd" | awk -F"\t" "\$2 == \"docker\"")" ]'

out=$(HOME=$hp PATH="$TMP/fake:$PATH" sh "$CLI" uninstall docker 2>&1); rc=$?
check "uninstall present: exit 0" [ "$rc" -eq 0 ]
check "uninstall present: no apt-get remove" eval '! out_has "apt-get remove"'
check "uninstall present: docker gone from the state" [ -z "$(dline "$hp" component)" ]

# full uninstall: the package and group lines too
printf 'package\tdocker\t%s\ngroup\tdocker\tdev2\n' "$want" >> "$h2/.local/state/server-shell/state"
out=$(HOME=$h2 SERVER_SHELL_NO_TTY=1 sh "$CLI" uninstall 2>&1); rc=$?
check "full uninstall: exit 0" [ "$rc" -eq 0 ]
check "full uninstall: apt-get remove with $want" eval 'printf "%s\n" "$out" | grep "apt-get remove" | grep -q "$want"'
check "full uninstall: gpasswd -d dev2 docker" out_has "gpasswd -d dev2 docker"

if [ "$FAILS" -eq 0 ]; then echo "OK: docker"; else echo "FAILED: $FAILS"; exit 1; fi
