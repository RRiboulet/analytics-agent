FROM mcr.microsoft.com/devcontainers/python:1-3.13-bookworm

RUN rm -f /etc/apt/sources.list.d/yarn.list

RUN apt-get update && export DEBIAN_FRONTEND=noninteractive \
    && curl -fsSL https://deb.nodesource.com/setup_lts.x | bash - \
    && apt-get install -y nodejs

# uv serves two masters here: the project's Python toolchain (postCreate runs
# `uv sync` against Python 3.13) and the Mistral Vibe CLI below, which ships
# through uv. The official installer runs with the directory it would
# otherwise take from $HOME relocated onto /usr/local/bin, so the vscode user
# the container actually runs as finds it on the default PATH (this build runs
# as root; the installer's ~/.local/bin default would leave uv under /root);
# UV_NO_MODIFY_PATH keeps the installer from editing shell profiles - the
# base image already has /usr/local/bin on every PATH.
RUN curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/local/bin UV_NO_MODIFY_PATH=1 sh

# The agent CLIs this container installs are resolved at build time, not
# hardcoded here. devcontainer.json's initializeCommand runs
# .devcontainer/resolve-agent-versions.sh on the host before the build, which
# reads .devcontainer/pi-cli.version ("latest" tracks npm's dist-tags.latest,
# an exact pin stays offline) and writes .devcontainer/pi-cli.resolved - the
# record this layer copies and installs. Copying the version file next to the
# record makes a change on either side - a moved pin or a moved "latest" -
# invalidate this cached layer on the next rebuild.
# The version-policy gate every install layer runs first:
# assert-agent-version-record.sh fails the build when an exact pin no longer
# matches the record it is about to install from (a "latest" policy may differ
# from its record; a missing or empty file fails loudly instead of comparing
# to nothing). Offline coverage: .devcontainer/assert-agent-version-record.test.sh.
COPY .devcontainer/assert-agent-version-record.sh /tmp/agent-versions/assert-agent-version-record.sh
COPY .devcontainer/pi-cli.version .devcontainer/pi-cli.resolved /tmp/agent-versions/pi-cli/
RUN version="$(cat /tmp/agent-versions/pi-cli/pi-cli.resolved)" \
    && /tmp/agent-versions/assert-agent-version-record.sh pi-cli /tmp/agent-versions/pi-cli \
    && npm cache clean --force \
    && npm install -g --no-audit --no-fund "@earendil-works/pi-coding-agent@$version" \
    && pi --version \
    && test "$(pi --version)" = "$version"

# The Mistral Vibe CLI is installed the same recorded-resolution way, from the
# same kit run of resolve-agent-versions.sh: .devcontainer/mistral-vibe.version
# ("latest" queries PyPI's package document, an exact pin stays offline) gives
# .devcontainer/mistral-vibe.resolved, copied next to its version file so a
# change on either side invalidates this cached layer too.
#
# The tool environment and the managed Python uv fetches are relocated into
# /opt/uv (UV_TOOL_DIR / UV_PYTHON_INSTALL_DIR) so they survive this layer
# world-readable under /opt rather than under /root, invisible to the vscode
# user; the vibe shim lands on /usr/local/bin, already on every PATH.
# `--python 3.14` is the Vibe-documented install form (it keeps uv off Python
# versions the dependencies ship no wheels for yet); uv fetches that
# interpreter itself, so the project's own Python 3.13 toolchain is untouched.
COPY .devcontainer/mistral-vibe.version .devcontainer/mistral-vibe.resolved /tmp/agent-versions/mistral-vibe/
RUN version="$(cat /tmp/agent-versions/mistral-vibe/mistral-vibe.resolved)" \
    && /tmp/agent-versions/assert-agent-version-record.sh mistral-vibe /tmp/agent-versions/mistral-vibe \
    && UV_TOOL_DIR=/opt/uv/tools UV_TOOL_BIN_DIR=/usr/local/bin UV_PYTHON_INSTALL_DIR=/opt/uv/python \
       uv tool install --python 3.14 "mistral-vibe==$version" \
    && vibe --version \
    && test "$(vibe --version)" = "vibe $version"

# The shared pi package (extensions + skills), baked at the recorded release.
# my-agent-setup.version ("latest" tracks the newest stable vX.Y.Z
# release tag, an exact tag stays offline) resolves to my-agent-setup.resolved
# - the tag this layer clones, at a stable real path (no symlink, no per-tag
# directory): one release per image, so a checkout can address the baked copy
# without knowing which tag it carries. The layer asserts the clone carries
# what seeding needs (the installer; the optional Vibe plugin, when a release
# ships one, is detected at seed time, not pinned here) and
# stamps the clone (.pi-agent-setup-tag), the record postCreate verifies
# against the same .resolved file so a stale image (record moved, image not
# rebuilt) fails there rather than silently loading the previous release. The
# clone lives outside $AGENT_DIR on purpose: a named volume mounted at ~/.pi
# copies the image's content only when the volume is empty, so a package
# baked there would freeze at the first container's copy.
COPY .devcontainer/my-agent-setup.version .devcontainer/my-agent-setup.resolved /tmp/agent-versions/my-agent-setup/
RUN tag="$(cat /tmp/agent-versions/my-agent-setup/my-agent-setup.resolved)" \
    && /tmp/agent-versions/assert-agent-version-record.sh my-agent-setup /tmp/agent-versions/my-agent-setup \
    && printf '%s\n' "$tag" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$' \
    && mkdir -p /opt/pi-packages \
    && git clone --depth 1 --branch "$tag" \
         https://github.com/RRiboulet/my-agent-setup.git \
         "/opt/pi-packages/my-agent-setup" \
    && for path in package.json scripts/install.sh skills instructions/AGENTS.md; do \
         test -e "/opt/pi-packages/my-agent-setup/$path" \
           || { echo "my-agent-setup $tag: missing required path: $path" >&2; exit 1; }; \
       done \
    && printf '%s\n' "$tag" > /opt/pi-packages/my-agent-setup/.pi-agent-setup-tag \
    && rm -rf /tmp/agent-versions/my-agent-setup

# This container's Vibe state is a private named volume (docker-compose.yml),
# the same discipline /home/vscode/.pi follows below: the directory exists in
# the image so a first-run volume copies it, and arrives root-owned the same
# way - postCreate repairs the ownership before anything writes into it.
RUN mkdir -p /home/vscode/.vibe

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

RUN mkdir -p /home/vscode/.pi/agent

WORKDIR /workspace

# Shell aliases
COPY .devcontainer/shell/aliases.zsh /home/vscode/.aliases.zsh

RUN cat <<'EOF' >> /home/vscode/.zshrc
source /home/vscode/.aliases.zsh
EOF

RUN chown vscode:vscode \
    /home/vscode/.aliases.zsh \
    /home/vscode/.zshrc

# Git aliases
RUN git config --system alias.st status \
    && git config --system alias.co checkout \
    && git config --system alias.br branch \
    && git config --system alias.last 'log -1 HEAD --stat' \
    && git config --system alias.lg 'log --oneline --decorate --graph -20'

# NOTE: do not pre-build the project venv here. Compose bind-mounts the repo
# over /workspace (`..:/workspace` in docker-compose.yml), which shadows
# anything an image layer writes under /workspace. A build-time `uv venv &&
# uv sync` would therefore be discarded and silently repeated at runtime by
# postCreate. The venv is created by postCreate.sh, in the mounted workspace.
