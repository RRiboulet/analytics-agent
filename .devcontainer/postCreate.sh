#!/usr/bin/env bash
set -euo pipefail

REPO=/workspace
DEV="$REPO/.devcontainer"
AGENT_DIR=/home/vscode/.pi/agent

# --- guarded pi-config volume preparation, FIRST (spec R3/D3) ---
# The private volume's mount point can arrive root-owned on a first run, and a
# bind mount can arrive owned by a host uid that does not match vscode. This
# canonical step repairs ownership before anything below writes into the
# volume, prunes ONLY the dangling symlinks whose target is byte-for-byte a
# shared-state path (the retired experiment's links — the exact-match guard
# this repo introduced for kit issue #241, now canonical: a live link or a
# link to anywhere else is never touched), and seeds create-if-missing
# atomically under umask 077. A second run converges without changes.
bash "$DEV/prepare-pi-config-volume.sh" /home/vscode/.pi

# A reused private volume can retain a previous host UID after remapping.
CODEX_DIR=/home/vscode/.codex
if [ ! -O "$CODEX_DIR" ]; then
  sudo chown -R --no-dereference "$(id -u):$(id -g)" "$CODEX_DIR"
fi
chmod 700 "$CODEX_DIR"

# The workspace bind mount is not the prep script's subject; only pay for the
# recursive chown when the checkout is not already writable.
if [ ! -w "$REPO" ]; then
  sudo chown -R vscode:vscode "$REPO"
fi

# --- zsh + Powerlevel10k + tmux (canonical block) ---
# Appends the three zsh/Powerlevel10k lines exactly once and installs the
# repo's checked-in shell/p10k.zsh and shell/tmux.conf (the tmux config is
# used by pi's tmux-backed subagents).
bash "$DEV/seed-zsh-p10k.sh" "$DEV"

# --- theme merge (canonical block) ---
# Copy the custom theme for pi and select it WITHOUT clobbering the rest of
# the user's settings: /home/vscode/.pi is a persistent volume and postCreate
# runs on every recreate, so truncating settings.json would discard personal
# packages, model prefs and tool choices each time.
bash "$DEV/merge-theme.sh" "$DEV/pi/themes/kokomi-theme.json" "$AGENT_DIR"

# --- review-triage policy ---
# The policy lives on the private volume, not in the image or the clone, so a
# fresh volume — which is what another host gets — would otherwise start from
# the extension's built-in defaults. Seed this checkout's policy when the
# volume has none, and never overwrite it: from then on the file belongs to
# whoever runs the container, and a rebuild must not undo their edit.
# Validated with jq first and installed through a temp file, so a malformed
# template fails here instead of leaving pi with a policy it cannot parse.
REVIEW_TRIAGE="$AGENT_DIR/review-triage.json"
if [ ! -f "$REVIEW_TRIAGE" ]; then
  if command -v jq >/dev/null 2>&1 \
    && jq -e . "$DEV/pi/review-triage.json" >/dev/null 2>&1 \
    && jq . "$DEV/pi/review-triage.json" > "$REVIEW_TRIAGE.tmp" \
    && [ -s "$REVIEW_TRIAGE.tmp" ]; then
    mv "$REVIEW_TRIAGE.tmp" "$REVIEW_TRIAGE"
  else
    rm -f "$REVIEW_TRIAGE.tmp"
    echo "postCreate: could not install $DEV/pi/review-triage.json into $AGENT_DIR" >&2
    exit 1
  fi
fi

# Copy the local model config for pi, merging providers so a personal provider
# already in the volume is kept rather than replaced. If the existing file is
# not mergeable (invalid JSON), leave it alone and say so rather than silently
# replacing it with the repo's.
MODELS="$AGENT_DIR/models.json"
if [ -f "$MODELS" ] && command -v jq >/dev/null 2>&1; then
  if jq -s '.[0] as $cur | .[1] as $repo | $cur * $repo | .providers = (($cur.providers // {}) * ($repo.providers // {}))' \
    "$MODELS" "$DEV/pi/models.json" > "$MODELS.tmp"; then
    mv "$MODELS.tmp" "$MODELS"
  else
    rm -f "$MODELS.tmp"
    echo "postCreate: $MODELS is not mergeable; leaving it unchanged" >&2
  fi
else
  cp "$DEV/pi/models.json" "$MODELS"
fi

# --- pi package from the image (record-driven) ---
# The image clones RRiboulet/my-agent-setup at the release resolved from
# .devcontainer/my-agent-setup.version (initializeCommand writes
# my-agent-setup.resolved) and stamps it on the clone's STABLE real path.
# This container only declares that baked copy in its own agent settings; it
# never fetches the package. A stale image (policy bumped, image not
# rebuilt) fails here rather than silently loading the previous release.
PI_PACKAGE=/opt/pi-packages/my-agent-setup
PI_PACKAGE_TAG_FILE="$PI_PACKAGE/.my-agent-setup-tag"
EXPECTED_TAG="$(tr -d '[:space:]' < "$DEV/my-agent-setup.version")"
if [ "$EXPECTED_TAG" = latest ]; then
  RESOLVED_FILE="$DEV/my-agent-setup.resolved"
  if [ ! -f "$RESOLVED_FILE" ]; then
    echo "postCreate: missing $RESOLVED_FILE; rebuild through devcontainer so initializeCommand resolves latest" >&2
    exit 1
  fi
  EXPECTED_TAG="$(tr -d '[:space:]' < "$RESOLVED_FILE")"
fi
if [ ! -d "$PI_PACKAGE" ] || [ ! -f "$PI_PACKAGE_TAG_FILE" ]; then
  echo "postCreate: missing baked pi package at $PI_PACKAGE; rebuild the image" >&2
  exit 1
fi
ACTUAL_TAG="$(tr -d '[:space:]' < "$PI_PACKAGE_TAG_FILE")"
if [ "$ACTUAL_TAG" != "$EXPECTED_TAG" ]; then
  echo "postCreate: image carries $ACTUAL_TAG but this checkout pins $EXPECTED_TAG; rebuild the image (devc rebuild analytics-agent)" >&2
  exit 1
fi

# --- version-policy gate on the checkout's records ---
# The records must exist: a container built without initializeCommand (a
# direct `docker build` that skipped it) has no resolutions to check against,
# and guessing would hide the drift this block exists to catch. An exact pin
# must equal its record — anything else means the pin moved without
# re-running resolve-agent-versions.sh — while a "latest" policy may differ
# from the record the build froze.
for record in pi-cli my-agent-setup; do
  if [ ! -f "$DEV/${record}.resolved" ]; then
    echo "missing $DEV/${record}.resolved; rebuild through devcontainer so initializeCommand resolves the records" >&2
    exit 1
  fi
done
for subject in pi-cli my-agent-setup; do
  sh "$REPO/.devcontainer/assert-agent-version-record.sh" "$subject" "$REPO/.devcontainer"
done
pi_expected="$(tr -d '[:space:]' < "$DEV/pi-cli.resolved")"
pi_version="$(pi --version)"
if [ "$pi_version" != "$pi_expected" ]; then
  echo "pi ${pi_expected} (pi-cli.resolved) is required; found ${pi_version}; rebuild the image" >&2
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

# --- project trust (canonical block) ---
# Project trust makes /workspace/.pi/settings.json (codemode, tool defaults)
# effective. Merge, never replace: an older volume may trust another path.
bash "$DEV/merge-trust.sh" "$REPO" "$AGENT_DIR"

# --- clipboard (canonical block) ---
# The host injects WAYLAND_DISPLAY and DISPLAY into the container, but neither
# socket exists here. pi's clipboard helper then finds no wl-copy/xclip and
# reports the clipboard as unavailable. Install the OSC 52 shim under all three
# names so whichever it tries works, and the outer terminal owns the clipboard.
bash "$DEV/install-osc52-clipboard.sh" "$DEV/shell/osc52-clipboard"

# --- gh notice (canonical block) ---
# The Dockerfile registered gh as git's system-wide credential helper, so
# plain `git push` over https works in a fresh container; the token arrives
# as GH_TOKEN from the host environment. GH_CONFIG_DIR only holds gh's
# non-secret config on the private volume.
bash "$DEV/gh-auth-section.sh"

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
# --- pi model catalogs (canonical block, warn-only) ---
# The judge the policy names can be newer than the model list pi ships with, so a
# fresh volume does not have it and the judge fails with "not in pi's catalogue"
# until one refresh has run. A container with no network or no provider key must
# still come up usable: hence a warning, not an exit. Passing the policy file
# also checks that the judge the review-triage policy names is actually in the
# refreshed catalog — the only other symptom is triage quietly falling back to
# its most expensive profile.
bash "$DEV/refresh-model-catalog.sh" "$REVIEW_TRIAGE"

echo 'Analytics Agent ready: MCP on http://localhost:8000/mcp, Postgres on the compose network as postgres:5432'
