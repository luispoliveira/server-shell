# Test image; pick the distro with --build-arg BASE=ubuntu:24.04 (default Debian 13).
# Stage "base" has no install yet: --target base runs the tests against a clean system.
ARG BASE=debian:13-slim
FROM ${BASE} AS base

# No zsh on purpose: the installer has to install it
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates git curl \
 && rm -rf /var/lib/apt/lists/*

# The bootstrap clones a git repo, so turn the working tree (uncommitted changes included) into one
COPY . /src
RUN git -C /src init -q \
 && git -C /src add -A \
 && git -C /src -c user.name=test -c user.email=test@example.com commit -qm "working tree" \
 && git config --system --add safe.directory /src/.git

# User without sudo, for the unprivileged install
RUN useradd -m -s /bin/sh nosudo

# Stage "nosudo": a server where an admin installed zsh (and unzip and bzip2, to unpack
# releases) and nothing else, for the unprivileged install (docker run --user nosudo, test does the install)
FROM base AS nosudo
RUN apt-get update \
 && apt-get install -y --no-install-recommends zsh unzip bzip2 \
 && rm -rf /var/lib/apt/lists/*

# Default stage: installed as root
FROM base
RUN SERVER_SHELL_REPO=/src sh /src/tools/install.sh --profile server

WORKDIR /root
ENTRYPOINT ["/bin/zsh"]
