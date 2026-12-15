FROM mcr.microsoft.com/devcontainers/python:1-3.13-bookworm

RUN rm -f /etc/apt/sources.list.d/yarn.list

RUN apt-get update && export DEBIAN_FRONTEND=noninteractive \
    && curl -fsSL https://deb.nodesource.com/setup_lts.x | bash - \
    && apt-get install -y nodejs

RUN curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/local/bin sh

ENV GH_CONFIG_DIR=/home/vscode/.pi/gh

# The version-policy gate every install layer runs first: it fails the build
# when an exact pin no longer matches the record it is about to install from
# (a pin moved without re-running resolve-agent-versions.sh). Offline
# coverage: .devcontainer/assert-agent-version-record.test.sh (run by
# check-agent-versions.sh and CI).
COPY .devcontainer/assert-agent-version-record.sh /tmp/agent-versions/assert-agent-version-record.sh

# The pi coding agent, from the recorded resolution (spec D2). The old
# hardcoded install-version ARG is gone: pi was pinned only in this
# Dockerfile and invisible to every offline gate. Now
# .devcontainer/pi-cli.version is the policy ("latest" or an exact pin) and
# devcontainer.json's initializeCommand runs the kit's
# resolve-agent-versions.sh before the build, writing
# .devcontainer/pi-cli.resolved - the record this layer copies and installs.
# Copying the version file next to the record makes a change on either side
# invalidate this cached install layer on the next rebuild. A direct `docker
# build` that skips the initialize step has no record to install from and the
# gate below fails it naming the missing file.
COPY .devcontainer/pi-cli.version .devcontainer/pi-cli.resolved /tmp/agent-versions/pi-cli/
RUN version="$(cat /tmp/agent-versions/pi-cli/pi-cli.resolved)" \
    && /tmp/agent-versions/assert-agent-version-record.sh pi-cli /tmp/agent-versions/pi-cli \
    && npm cache clean --force \
    && npm install -g --no-audit --no-fund "@earendil-works/pi-coding-agent@$version" \
    && pi --version \
    && test "$(pi --version)" = "$version"

# The shared pi package (extensions + skills), baked at the release the
# policy resolved. my-agent-setup.version is either an exact stable tag or
# "latest"; the initializeCommand resolver writes my-agent-setup.resolved,
# which makes a new release invalidate this cached clone layer. The clone
# lives outside $AGENT_DIR on purpose: a named volume mounted at ~/.pi copies
# the image's content only when the volume is empty, so a package baked there
# would freeze at the first container's copy. It lands on the STABLE real
# path /opt/pi-packages/my-agent-setup - not the old versioned clone exposed
# through a symlink - so $PI_PACKAGE never changes meaning and no stale
# versioned clone can survive in an old layer.
COPY .devcontainer/my-agent-setup.* /tmp/
ARG MY_AGENT_SETUP_TAG=v3.1.0
RUN test "${MY_AGENT_SETUP_TAG}" = "$(tr -d '\r\n' < /tmp/my-agent-setup.version)" \
    && /tmp/agent-versions/assert-agent-version-record.sh my-agent-setup /tmp \
    && setup_tag="$(tr -d '\r\n' < /tmp/my-agent-setup.resolved)" \
    && printf '%s\n' "${setup_tag}" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$' \
    && mkdir -p /opt/pi-packages \
    && git clone --depth 1 --branch "${setup_tag}" \
         https://github.com/RRiboulet/my-agent-setup.git \
         "/opt/pi-packages/my-agent-setup" \
    && test -f /opt/pi-packages/my-agent-setup/package.json \
    && test -f /opt/pi-packages/my-agent-setup/scripts/install.sh \
    && printf '%s\n' "${setup_tag}" > "/opt/pi-packages/my-agent-setup/.my-agent-setup-tag" \
    && rm -f /tmp/my-agent-setup.version /tmp/my-agent-setup.resolved
ENV MY_AGENT_SETUP_TAG=${MY_AGENT_SETUP_TAG}
LABEL org.rriboulet.pi-package="${MY_AGENT_SETUP_TAG}"

# Tooling for the project: the MCP server on :8000 runs here, and PostgreSQL is a
# service of .devcontainer/docker-compose.yml, so nothing in this image talks to
# a Docker daemon (the docker-in-docker feature is gone along with the dbus,
# init and slirp4netns packages it needed).
# API testing: `http :8000/health` or `http POST :8000/api/foo name=test`
RUN apt-get update && export DEBIAN_FRONTEND=noninteractive \
    && apt-get install -y \
        procps \
        curl \
        httpie \
        jq \
        tmux \
    && rm -rf /var/lib/apt/lists/*

# Powerlevel10k (standalone; no Oh My Zsh required)
RUN git clone --depth=1 https://github.com/romkatv/powerlevel10k.git /home/vscode/powerlevel10k \
    && chown -R vscode:vscode /home/vscode/powerlevel10k

# /home/vscode/.pi is a named volume. Docker copies the image's contents into
# a fresh volume but not the mount point's own ownership, and the gh block
# defaults GH_CONFIG_DIR to /home/vscode/.pi/gh, so create the directories pi
# and gh expect *owned by vscode*.
RUN mkdir -p /home/vscode/.pi/agent /home/vscode/.pi/gh \
    && chown -R vscode:vscode /home/vscode/.pi

WORKDIR /workspace

# Shell aliases
COPY .devcontainer/shell/aliases.zsh /home/vscode/.aliases.zsh

RUN cat <<'EOF' >> /home/vscode/.zshrc
source /home/vscode/.aliases.zsh
EOF

RUN chown vscode:vscode \
    /home/vscode/.aliases.zsh \
    /home/vscode/.zshrc

# gh's credential helper, system-wide, so `git push` over https works in a
# FRESH container. `gh auth setup-git` writes to ~/.gitconfig, which is on the
# container-local overlay and is discarded on rebuild — GH_TOKEN survives in
# the host env but the thing that lets git USE it does not, so push broke
# after every rebuild. The empty-value line first, exactly as gh writes it,
# to shadow the helper vscode-server installs system-wide. This is the R5
# parity fix: the last of the four images without it.
# Git aliases
RUN git config --system credential.https://github.com.helper '' \
    && git config --system credential.https://github.com.helper '!/usr/bin/gh auth git-credential' \
    && git config --system credential.https://gist.github.com.helper '' \
    && git config --system credential.https://gist.github.com.helper '!/usr/bin/gh auth git-credential' \
    && git config --system alias.st status \
    && git config --system alias.co checkout \
    && git config --system alias.br branch \
    && git config --system alias.last 'log -1 HEAD --stat' \
    && git config --system alias.lg 'log --oneline --decorate --graph -20'

# NOTE: do not pre-build the project venv here. Compose bind-mounts the repo
# over /workspace (`..:/workspace` in docker-compose.yml), which shadows
# anything an image layer writes under /workspace. A build-time `uv venv &&
# uv sync` would therefore be discarded and silently repeated at runtime by
# postCreate. The venv is created by postCreate.sh, in the mounted workspace.

# Keep the CLI and skills in the image so a state volume cannot mask updates.
RUN npm install -g --no-audit --no-fund @openai/codex@0.177.4 \
    && test "$(codex --version)" = "codex-cli 0.177.4" \
    && install -d -m 0700 -o vscode -g vscode /home/vscode/.codex
# Pi also reads ~/.agents/skills. Only Codex should load these general skills.
COPY .devcontainer/codex-skills/ /etc/codex/skills/
