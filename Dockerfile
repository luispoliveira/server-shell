# Test image; pick the distro with --build-arg BASE=ubuntu:24.04 (default Debian 13)
ARG BASE=debian:13-slim
FROM ${BASE}

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates git curl zsh \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace

# Install from the local checkout so the image tests the working tree, not what is on GitHub
COPY tools /tmp/server-shell/tools
COPY profile /tmp/server-shell/profile
COPY tests /tmp/server-shell/tests
RUN REPO_RAW=file:///tmp/server-shell sh /tmp/server-shell/tools/install.sh

RUN usermod -s /bin/zsh root

ENTRYPOINT ["/bin/zsh"]
