#!/usr/bin/env bash
set -euo pipefail

REPO=/workspace
AGENT_DIR=/home/vscode/.pi/agent
# Vibe's state dir, the private volume docker-compose.yml mounts at
# ~/.vibe. VIBE_HOME arrives through containerEnv; the fallback keeps a
# direct `docker compose up` runnable.
VIBE_DIR="${VIBE_HOME:-/home/vscode/.vibe}"

# The private volumes' mount points can arrive root-owned on a first run (a
# named volume copies the image's content, ownership included, only while it
# is empty - the image creates ~/.vibe root-owned for exactly that first-run
# copy), and a bind mount can arrive owned by a host uid that does not match
# vscode. Repair all of them before anything below writes into them; with
# `set -e`, a failed write would abort the rest of postCreate (git identity,
# clipboard, project setup).
sudo chown -R vscode:vscode /home/vscode/.pi "$VIBE_DIR" "$REPO"

# --- zsh + Powerlevel10k ---
# The common-utils feature creates ~/.zshrc before postCreate runs.
touch ~/.zshrc
grep -qxF 'source /home/vscode/.aliases.zsh' ~/.zshrc || echo 'source /home/vscode/.aliases.zsh' >> ~/.zshrc
grep -qxF 'source /home/vscode/powerlevel10k/powerlevel10k.zsh-theme' ~/.zshrc || echo 'source /home/vscode/powerlevel10k/powerlevel10k.zsh-theme' >> ~/.zshrc
grep -qxF '[[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh' ~/.zshrc || echo '[[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh' >> ~/.zshrc

# Install the repo's checked-in p10k config.
cp /workspace/.devcontainer/shell/p10k.zsh /home/vscode/.p10k.zsh

# Install the repo's tmux config (used by pi's tmux-backed subagents).
cp /workspace/.devcontainer/shell/tmux.conf /home/vscode/.tmux.conf

# Copy the custom theme for pi and select it WITHOUT clobbering the rest of the
# user's settings: /home/vscode/.pi is a persistent volume and postCreate runs
# on every recreate, so truncating settings.json would discard personal
# packages, model prefs and tool choices each time.
mkdir -p /home/vscode/.pi/agent/themes
cp /workspace/.devcontainer/pi/themes/kokomi-theme.json /home/vscode/.pi/agent/themes/kokomi-theme.json

SETTINGS=/home/vscode/.pi/agent/settings.json
if [ -f "$SETTINGS" ] && command -v jq >/dev/null 2>&1; then
  jq --arg t kokomi-theme '.theme = $t' "$SETTINGS" > "$SETTINGS.tmp" \
    && mv "$SETTINGS.tmp" "$SETTINGS" \
    || echo '{"theme": "kokomi-theme"}' > "$SETTINGS"
else
  echo '{"theme": "kokomi-theme"}' > "$SETTINGS"
fi

# --- review-triage policy ---
# The policy lives on the private volume, not in the image or the clone, so a
# fresh volume — which is what another host gets — would otherwise start from
# the extension's built-in defaults. Seed this checkout's policy when the volume
# has none, and never overwrite it: from then on the file belongs to whoever runs
# the container, and a rebuild must not undo their edit. Validated with jq first
# and installed through a temp file, so a malformed template fails here instead
# of leaving pi with a policy it cannot parse.
REVIEW_TRIAGE="$AGENT_DIR/review-triage.json"
if [ ! -f "$REVIEW_TRIAGE" ]; then
  if command -v jq >/dev/null 2>&1 \
    && jq -e . "$REPO/.devcontainer/pi/review-triage.json" >/dev/null 2>&1 \
    && jq . "$REPO/.devcontainer/pi/review-triage.json" > "$REVIEW_TRIAGE.tmp" \
    && [ -s "$REVIEW_TRIAGE.tmp" ]; then
    mv "$REVIEW_TRIAGE.tmp" "$REVIEW_TRIAGE"
  else
    rm -f "$REVIEW_TRIAGE.tmp"
    echo "postCreate: could not install $REPO/.devcontainer/pi/review-triage.json into $AGENT_DIR" >&2
    exit 1
  fi
fi

# --- shared pi state: credentials and model catalogs -------------------------
# The host's initializeCommand ran setup-shared-pi-state.sh first: it made
# ~/.pi/shared-agent-state the single source of truth for auth.json,
# models-store.json and models.json (seeding the catalog from this repo's
# .devcontainer/pi/models.json only where the host had no independent claim)
# and compose bind-mounts that directory at /shared-pi-state. Link this
# container's private agent dir to it: credentials and catalogs stay shared
# across projects, sessions, settings, trust and review-triage stay private.
# A regular file already in the volume is backed up (.pre-shared-*), never
# silently replaced, and the link flow is idempotent - postCreate runs on
# every recreate.
bash "$REPO/.devcontainer/link-shared-pi-state.sh"

# --- version-policy gate ---
# The checkout carries a policy per subject (<subject>.version: "latest" or an
# exact pin) and the record of what this image's build installed
# (<subject>.resolved). An exact policy that no longer matches its record means
# a pin moved without re-running resolve-agent-versions.sh: the CLIs in the
# image and the release the checkout records would disagree, so fail here,
# loudly, instead of seeding from a mixed-release setup. A "latest" policy may
# differ from its record - the record froze one resolution; the registry has
# moved on since. A missing or empty file fails the same way. The Dockerfile's
# install layers already ran the same gate at build time.
# (assert-agent-version-record.sh; covered offline by
# assert-agent-version-record.test.sh.)
for subject in pi-cli mistral-vibe my-agent-setup; do
  bash "$REPO/.devcontainer/assert-agent-version-record.sh" "$subject" "$REPO/.devcontainer"
done

# --- pi package from the image (recorded release) ---
# The image clones RRiboulet/my-agent-setup at the tag recorded in
# .devcontainer/my-agent-setup.resolved - resolve-agent-versions.sh wrote that
# record on the host before the build ("latest" tracks the newest stable
# release tag) and stamped the clone with the same tag. This container only
# declares that baked copy in its own agent settings; it never fetches the
# package. A stale image (record moved, image not rebuilt) fails here rather
# than silently loading the previous release.
PI_PACKAGE=/opt/pi-packages/my-agent-setup
PI_PACKAGE_TAG_FILE="$PI_PACKAGE/.pi-agent-setup-tag"
RESOLVED_SETUP="$REPO/.devcontainer/my-agent-setup.resolved"
if [ ! -f "$RESOLVED_SETUP" ]; then
  echo "postCreate: missing $RESOLVED_SETUP; rebuild through devc so the initialize step resolves the release" >&2
  exit 1
fi
EXPECTED_TAG="$(tr -d '[:space:]' < "$RESOLVED_SETUP")"
if [ ! -d "$PI_PACKAGE" ] || [ ! -f "$PI_PACKAGE_TAG_FILE" ]; then
  echo "postCreate: missing baked pi package at $PI_PACKAGE; rebuild the image" >&2
  exit 1
fi
ACTUAL_TAG="$(tr -d '[:space:]' < "$PI_PACKAGE_TAG_FILE")"
if [ "$ACTUAL_TAG" != "$EXPECTED_TAG" ]; then
  echo "postCreate: image carries $ACTUAL_TAG but this checkout resolves $EXPECTED_TAG; rebuild the image (devc rebuild analytics-agent)" >&2
  exit 1
fi

# User-level declaration, absolute so the path does not depend on where the
# agent dir lives. Remove any older git clone entry first: two entries would
# load the same extensions twice, and pi exits on the duplicate tools.
SETTINGS="$AGENT_DIR/settings.json"
touch "$SETTINGS"
if command -v jq >/dev/null 2>&1; then
  jq --arg pkg "$PI_PACKAGE" '
    .packages = (((.packages // [])
      | map(select((if type == "object" then (.source // "") else . end) | tostring | test("my-agent-setup") | not))) + [$pkg])
  ' "$SETTINGS" > "$SETTINGS.tmp" && [ -s "$SETTINGS.tmp" ] \
    && mv "$SETTINGS.tmp" "$SETTINGS" \
    || { rm -f "$SETTINGS.tmp"; echo "postCreate: could not record $PI_PACKAGE in $SETTINGS" >&2; exit 1; }
else
  echo "postCreate: jq is required to declare the baked pi package" >&2
  exit 1
fi

# Project trust makes /workspace/.pi/settings.json (codemode, tool defaults)
# effective. Merge, never replace: an older volume may trust another path.
TRUST="$AGENT_DIR/trust.json"
if [ -f "$TRUST" ] && ! jq -e . "$TRUST" >/dev/null 2>&1; then
  rm -f "$TRUST"
fi
if [ -f "$TRUST" ]; then
  jq --arg repo "$REPO" '. + {($repo): true}' "$TRUST" > "$TRUST.tmp" && mv "$TRUST.tmp" "$TRUST"
else
  jq -n --arg repo "$REPO" '{($repo): true}' > "$TRUST.tmp" && mv "$TRUST.tmp" "$TRUST"
fi

# --- clipboard ---
# The host injects WAYLAND_DISPLAY and DISPLAY into the container, but neither
# socket exists here. pi's clipboard helper then finds no wl-copy/xclip and
# reports the clipboard as unavailable. Install the OSC 52 shim under all three
# names so whichever it tries works, and the outer terminal owns the clipboard.
sudo install -m 0755 /workspace/.devcontainer/shell/osc52-clipboard /usr/local/bin/osc52-clipboard
for helper in wl-copy xclip xsel; do
  sudo ln -sf /usr/local/bin/osc52-clipboard "/usr/local/bin/$helper"
done

# --- project setup ---
# `.env` holds local secrets (an OpenRouter key, Langfuse keys) and postCreate
# runs on every recreate, so only seed it on first run — never clobber local edits.
if [ ! -f analytics-agent/.env ]; then
  cp analytics-agent/.env.example analytics-agent/.env
fi

cd analytics-agent
uv sync 2>&1 | tail -5

# PostgreSQL is a service of the devcontainer's own compose stack (see
# .devcontainer/docker-compose.yml) and is started by `devcontainer up`; there is
# no Docker daemon in this container to start it with.
#
# Wait for its TCP listener. The entrypoint's temporary init server during the
# Olist load answers on the Unix socket only (`listen_addresses` is empty), so a
# successful TCP connect is the first moment the real server is up — the same
# reasoning the previous `pg_isready -h localhost` probe documented.
PG_READY=
for _ in $(seq 1 60); do
  if bash -c 'exec 3<>/dev/tcp/postgres/5432' 2>/dev/null; then
    PG_READY=1
    break
  fi
  sleep 2
done
if [ -z "$PG_READY" ]; then
  echo 'postCreate: postgres not reachable at postgres:5432 after 120s; on the host run `docker compose -f .devcontainer/docker-compose.yml logs postgres`' >&2
fi
echo
# --- pi model catalogs ---
# The judge the policy names can be newer than the model list pi ships with, so a
# fresh volume does not have it and the judge fails with "not in pi's catalogue"
# until one refresh has run. A container with no network or no provider key must
# still come up usable: hence a warning, not an exit.
MODELS_STORE="$AGENT_DIR/models-store.json"
# A refresh that cannot reach a provider still exits 0 and writes an empty
# catalog, so the exit status alone does not prove the judge is reachable.
# Confirm that the model the policy names is actually in the catalog and say so
# when it is not: the only other symptom is triage quietly falling back to its
# most expensive profile.
JUDGE_PROVIDER="$(jq -r '.judge.provider // empty' "$REVIEW_TRIAGE" 2>/dev/null || true)"
JUDGE_ID="$(jq -r '.judge.model // empty' "$REVIEW_TRIAGE" 2>/dev/null || true)"
if ! pi update --models >/dev/null; then
  echo "postCreate: 'pi update --models' failed; review-triage may not find its judge in the catalog (run it again once this container has network and a provider key)" >&2
elif [ -n "$JUDGE_PROVIDER" ] && [ -n "$JUDGE_ID" ] \
  && ! jq -e --arg p "$JUDGE_PROVIDER" --arg id "$JUDGE_ID" \
    '((.[$p].models) // []) | any(.id == $id)' "$MODELS_STORE" >/dev/null 2>&1; then
  echo "postCreate: the review-triage judge $JUDGE_PROVIDER/$JUDGE_ID is not in the model catalog; supply that provider's key and run 'pi update --models' in this container" >&2
fi

# --- Mistral Vibe ---
# This container runs Vibe beside pi, with the same private-volume discipline
# and one deliberate difference: the Vibe volume never holds credentials. Vibe
# reads provider keys from the process environment - MISTRAL_API_KEY arrives
# through devcontainer.json from the devc env file - so there is no auth file
# to seed, migrate or lose, only config, sessions and trust.
#
# The release-only kit, on the "latest" release: upstream retired the
# installer's --vibe mode and vibe-plugin/ in v3.x, so the baked release at
# $PI_PACKAGE provides the skills and routing snippet (seed-vibe.sh calls
# install.sh --user --instructions), and the vibe-plugin, when a release
# ships one, is detected and linked at seed time instead of pinned by the
# build layer. The stamp was verified against the checkout's
# .devcontainer/my-agent-setup.resolved above - one release serves pi and
# Vibe, so there is no second source and no second stamp. seed-vibe.sh also
# seeds config.toml and trust idempotently - the volume survives rebuilds, so
# a re-run must never clobber a choice made in here. A failure here is fatal,
# not a warning: a container without the skill set is not "partially ready".
bash "$REPO/.devcontainer/seed-vibe.sh" "$PI_PACKAGE" "$VIBE_DIR"

echo 'Analytics Agent ready: MCP on http://localhost:8000/mcp, Postgres on the compose network as postgres:5432'
echo "Mistral Vibe ready. State persists in the private analytics-agent-vibe-config volume; credentials arrive only via the environment."
