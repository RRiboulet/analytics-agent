#!/bin/sh
# Fail when the vendored agent kit's wiring drifts: the version files, the
# Dockerfile layers that consume their records, and postCreate's stamp checks
# must agree. This is the cheap, offline gate; building the image is
# `devc rebuild analytics-agent`'s job on the VM, and the resolver's and the
# seeding's behaviour is pinned by their own sh suites
# (resolve-agent-versions.test.sh, seed-vibe.test.sh).
#
# Offline by design: comparing the recorded wiring is enough. Fetching the
# newest upstream releases would make this workflow red on someone else's
# release schedule.
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
devc="$root/.devcontainer"
dockerfile="$devc/Dockerfile"
post_create="$devc/postCreate.sh"
compose="$devc/docker-compose.yml"
devc_json="$devc/devcontainer.json"
resolver="$devc/resolve-agent-versions.sh"
seed_vibe="$devc/seed-vibe.sh"
setup_shared="$devc/setup-shared-pi-state.sh"
link_shared="$devc/link-shared-pi-state.sh"

fail() {
	printf 'check-agent-versions: %s\n' "$*" >&2
	exit 1
}

[ -f "$dockerfile" ] || fail "missing $dockerfile"
[ -f "$post_create" ] || fail "missing $post_create"
[ -f "$compose" ] || fail "missing $compose"
[ -f "$devc_json" ] || fail "missing $devc_json"
[ -f "$resolver" ] || fail "missing $resolver"
[ -f "$seed_vibe" ] || fail "missing $seed_vibe"
[ -f "$setup_shared" ] || fail "missing $setup_shared"
[ -f "$link_shared" ] || fail "missing $link_shared"

# --- version files: one line each, a valid value for its subject -------------
for subject in pi-cli mistral-vibe my-agent-setup; do
	file="$devc/$subject.version"
	[ -f "$file" ] || fail "missing $file"
	want=$(tr -d '[:space:]' < "$file")
	case $subject in
	my-agent-setup)
		case "$want" in
		latest) ;;
		v[0-9]*.[0-9]*.[0-9]*) ;;
		*) fail "invalid pin '$want' in $file (expected 'latest' or a stable vX.Y.Z release tag)" ;;
		esac
		;;
	*)
		case "$want" in
		latest) ;;
		[0-9]*.[0-9]*.[0-9]*) ;;
		*) fail "invalid pin '$want' in $file (expected 'latest' or an X.Y.Z version)" ;;
		esac
		;;
	esac
done

# The release-only kit has no fourth subject: the vibe-side source retired
# with the src.tar layer the moment the my-agent-setup release carried the
# Vibe work. Any leftover version file for it means a checkout half-migrated.
if [ -f "$devc/agent-setup-vibe.version" ]; then
	fail "agent-setup-vibe.version is retired; the release carries the Vibe work"
fi
if [ -f "$devc/agent-setup-vibe.src.tar" ]; then
	fail "agent-setup-vibe.src.tar is retired; the release carries the Vibe work"
fi

# --- the resolver knows exactly the three subjects ----------------------------
grep -Fq 'subjects="pi-cli mistral-vibe my-agent-setup"' "$resolver" ||
	fail "resolver does not resolve the three subjects"
if grep -Eq 'agent-setup-vibe' "$resolver"; then
	fail "resolver still resolves the retired agent-setup-vibe subject"
fi

# --- Dockerfile: every layer consumes its version file next to its record ----
for subject in pi-cli mistral-vibe my-agent-setup; do
	grep -Fq "COPY .devcontainer/$subject.version .devcontainer/$subject.resolved" "$dockerfile" ||
		fail "Dockerfile does not copy $subject.version next to $subject.resolved"
	grep -Fq "cat /tmp/agent-versions/$subject/$subject.resolved" "$dockerfile" ||
		fail "Dockerfile does not install from $subject.resolved"
done

# The host-checkout source-tar layer is retired: no version file, no record,
# no exported tree may appear in the build again.
if grep -Eq 'agent-setup-vibe' "$dockerfile"; then
	fail "Dockerfile still builds the retired agent-setup-vibe source-tar layer"
fi

# The legacy build-arg pin mechanism is gone: a Dockerfile ARG pin would
# resurrect the drift this kit records its way out of. (The .pi-agent-setup-tag
# stamp file inside the clone stays: it is the record postCreate verifies.)
if grep -Eq 'PI_AGENT_VERSION|PI_AGENT_SETUP_TAG' "$dockerfile"; then
	fail "Dockerfile still references the retired PI_AGENT_VERSION/PI_AGENT_SETUP_TAG build-arg pins"
fi

# The release layer clones the resolved release to a stable real path (no
# symlink, no per-tag directory) and asserts the clone can seed Vibe: the
# release carries the installer (a loud for-loop over the required paths).
# The vibe-plugin is optional - upstream dropped it in v3.x and seed-vibe.sh
# detects it at seed time - so it must NOT appear in the build gate.
grep -Fq 'git clone --depth 1 --branch "$tag"' "$dockerfile" ||
	fail "Dockerfile does not clone the recorded release tag"
grep -Fq '"/opt/pi-packages/my-agent-setup"' "$dockerfile" ||
	fail "Dockerfile does not bake the release at the stable real path /opt/pi-packages/my-agent-setup"
grep -Fq 'for path in package.json scripts/install.sh skills instructions/AGENTS.md; do' "$dockerfile" ||
	fail "Dockerfile does not assert the baked release carries package.json, scripts/install.sh, skills and instructions/AGENTS.md"
grep -Fq 'missing required path' "$dockerfile" ||
	fail "Dockerfile's clone gate does not name a missing required path loudly"
if grep -Fq 'vibe-plugin/plugin.json' "$dockerfile"; then
	fail "Dockerfile still pins vibe-plugin/plugin.json, which upstream no longer guarantees"
fi

# --- the version-policy gate: vendored helper, run by every consumer ----------
# The canonical kit's third piece: assert-agent-version-record.sh fails a build
# or a container start when an exact pin no longer matches the record it is
# about to install from (a "latest" policy may drift; a missing or empty file
# fails loudly). Both install layers and postCreate must run it; its own
# offline suite pins the behaviour.
assert_helper="$devc/assert-agent-version-record.sh"
assert_tests="$devc/assert-agent-version-record.test.sh"
[ -f "$assert_helper" ] || fail "missing $assert_helper"
[ -f "$assert_tests" ] || fail "missing $assert_tests"
for subject in pi-cli mistral-vibe my-agent-setup; do
	grep -Fq "COPY .devcontainer/assert-agent-version-record.sh" "$dockerfile" ||
		fail "Dockerfile does not copy the assert-agent-version-record.sh gate"
	grep -Fq "assert-agent-version-record.sh $subject /tmp/agent-versions/$subject" "$dockerfile" ||
		fail "Dockerfile does not run the gate on $subject's version + record pair"
done
grep -Fq 'for subject in pi-cli mistral-vibe my-agent-setup; do' "$post_create" ||
	fail "postCreate does not loop over the three subjects for the version-policy gate"
grep -Fq 'assert-agent-version-record.sh" "$subject" "$REPO/.devcontainer"' "$post_create" ||
	fail "postCreate does not run the version-policy gate on the checkout's records"

# --- the version assertions the layers run -------------------------------------
grep -Fq 'test "$(pi --version)" = "$version"' "$dockerfile" ||
	fail "Dockerfile does not assert the installed pi CLI against its record"
grep -Fq 'test "$(vibe --version)" = "vibe $version"' "$dockerfile" ||
	fail "Dockerfile does not assert the installed Vibe CLI against its record"

# --- postCreate: the stamp check, the shared-state link flow, the seeding -----
grep -Fq 'PI_PACKAGE_TAG_FILE="$PI_PACKAGE/.pi-agent-setup-tag"' "$post_create" ||
	fail "postCreate does not read the baked package stamp"
grep -Fq '.devcontainer/my-agent-setup.resolved' "$post_create" ||
	fail "postCreate does not compare the baked tag with the recorded my-agent-setup release"
if grep -Eq 'agent-setup-vibe|AGENT_SETUP_VIBE' "$post_create"; then
	fail "postCreate still wires the retired agent-setup-vibe source"
fi
# The retired shared-state handling is gone: no dangling-link migration, and
# the repo model file is seeded on the host by setup-shared-pi-state.sh, so
# postCreate neither merges models.json nor removes dangling links.
if grep -Eq 'removed dangling shared-state link|models-store.json models.json' "$post_create"; then
	fail "postCreate still carries the retired shared-state migration or models merge"
fi
grep -Fq 'bash "$REPO/.devcontainer/link-shared-pi-state.sh"' "$post_create" ||
	fail "postCreate does not link the shared pi state"
grep -Fq 'bash "$REPO/.devcontainer/seed-vibe.sh" "$PI_PACKAGE" "$VIBE_DIR"' "$post_create" ||
	fail "postCreate does not seed Vibe from the baked release"

# --- compose: the private Vibe volume and the shared pi state mount ----------
grep -Fq 'vibe-config:/home/vscode/.vibe' "$compose" ||
	fail "docker-compose.yml does not mount the vibe-config volume at ~/.vibe"
grep -Fq 'name: analytics-agent-vibe-config' "$compose" ||
	fail "docker-compose.yml does not name the vibe-config volume explicitly"
grep -Fq '${PI_SHARED_STATE_DIR:-${HOME}/.pi/shared-agent-state}:/shared-pi-state:rw' "$compose" ||
	fail "docker-compose.yml does not mount the PI_SHARED_STATE_DIR override (default ~/.pi/shared-agent-state) at /shared-pi-state"
grep -Fq 'shared_dir="${PI_SHARED_STATE_DIR:-' "$setup_shared" ||
	fail "setup-shared-pi-state.sh does not honour the PI_SHARED_STATE_DIR override"
grep -Fq 'shared_dir="${PI_SHARED_STATE_DIR:-' "$link_shared" ||
	fail "link-shared-pi-state.sh does not honour the PI_SHARED_STATE_DIR override"

# --- devcontainer.json: env, resolver, and the shared-state setup order -------
grep -Fq '"VIBE_HOME": "/home/vscode/.vibe"' "$devc_json" ||
	fail "devcontainer.json does not point VIBE_HOME at the volume"
grep -Fq '"MISTRAL_API_KEY": "${localEnv:MISTRAL_API_KEY}"' "$devc_json" ||
	fail "devcontainer.json does not pass MISTRAL_API_KEY through from the host environment"
init=$(grep -F 'initializeCommand' "$devc_json")
printf '%s\n' "$init" | grep -Fq 'setup-shared-pi-state.sh' ||
	fail "devcontainer.json's initializeCommand does not set up the shared pi state"
printf '%s\n' "$init" | grep -Fq 'resolve-agent-versions.sh' ||
	fail "devcontainer.json's initializeCommand does not run the resolver"
setup_at=$(printf '%s' "$init" | grep -boF 'setup-shared-pi-state.sh' | head -n 1 | cut -d: -f1)
resolve_at=$(printf '%s' "$init" | grep -boF 'resolve-agent-versions.sh' | head -n 1 | cut -d: -f1)
[ -n "$setup_at" ] && [ -n "$resolve_at" ] && [ "$setup_at" -lt "$resolve_at" ] ||
	fail "initializeCommand must run setup-shared-pi-state.sh before resolve-agent-versions.sh"

# The gate's own offline suite: the exact-pin/latest/drift/missing behaviour
# every consumer above relies on.
sh "$assert_tests" || fail "assert-agent-version-record.test.sh failed"

printf 'check-agent-versions: version files, Dockerfile, postCreate, compose and devcontainer.json agree\n'
