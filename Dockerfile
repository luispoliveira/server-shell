FROM node:24-alpine

WORKDIR /workspace

RUN yarn config set cache-folder ~/.yarn

RUN apk add --update --no-cache git tar curl vim zsh the_silver_searcher shadow

# Install from the local checkout so the image tests the working tree, not what is on GitHub
COPY tools /tmp/server-shell/tools
COPY profile /tmp/server-shell/profile
RUN REPO_RAW=file:///tmp/server-shell sh /tmp/server-shell/tools/install.sh

RUN usermod -s /bin/zsh root

ENTRYPOINT ["/bin/zsh"]
