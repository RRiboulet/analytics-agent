#!/bin/sh
# Fail when the recorded agent-version policy and this checkout drift.
#
# Two subjects, one version file each in .devcontainer (spec
# 2026-12-05-devcontainer-rebuild-hardening.md, D2): pi-cli (the CLI, the
# exact pin this image ships) and my-agent-setup (the pi package release
# tag). This replaces check-pi-agent-setup.sh with the same posture: the
# cheap, offline check that the resolver, Dockerfile, compose and postCreate
# agree; building the image is `devc rebuild analytics-agent`'s job on the
# VM. It validates the wiring, not whichever release happens to be newest
# upstream today, and it additionally pins the R5 parity wiring (the
# system-wide gh credential helper and the locked feature versions).
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
devc="$root/.devcontainer"
dockerfile="$devc/Dockerfile"
post_create="$devc/postCreate.sh"
config="$devc/devcontainer.json"
lock="$devc/devcontainer-lock.json"
compose="$devc/docker-compose.yml"
resolver="$devc/resolve-agent-versions.sh"
gate="$devc/assert-agent-version-record.sh"

fail() {
	printf 'agent-versions: %s\n' "$*" >&2
	exit 1
}

# check_subject <subject> - the version file exists and holds a value the
# resolver accepts. "latest" or an exact pin for every subject; exact pins
# are validated by shape.
check_subject() {
	file="$devc/$1.version"
	[ -f "$file" ] || fail "missing $file"
	want=$(tr -d '[:space:]' < "$file")
	case $1 in
	pi-cli)
		case "$want" in
		latest) ;;
		*) printf '%s\n' "$want" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' ||
			fail "expected 'latest' or an X.Y.Z version in $file, got '$want'" ;;
		esac
		;;
	my-agent-setup)
		case "$want" in
		latest) ;;
		*) printf '%s\n' "$want" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$' ||
			fail "expected 'latest' or a stable vX.Y.Z tag in $file, got '$want'" ;;
		esac
		;;
	*) fail "unknown subject '$1'" ;;
	esac
}

for subject in pi-cli my-agent-setup; do
	check_subject "$subject"
done

[ -f "$resolver" ] || fail "missing $resolver"
[ -f "$gate" ] || fail "missing $gate"

# --- the Dockerfile runs the version-policy gate before installing ---------
grep -Fq 'COPY .devcontainer/assert-agent-version-record.sh /tmp/agent-versions/assert-agent-version-record.sh' "$dockerfile" ||
	fail "Dockerfile does not copy the version-policy gate into the build"
grep -Fq '/tmp/agent-versions/assert-agent-version-record.sh pi-cli /tmp/agent-versions/pi-cli' "$dockerfile" ||
	fail "Dockerfile does not gate the pi-cli policy against its record"
grep -Fq '/tmp/agent-versions/assert-agent-version-record.sh my-agent-setup /tmp' "$dockerfile" ||
	fail "Dockerfile does not gate the my-agent-setup policy against its record"
# The record is required, not guessed: the hardcoded ARG fallback the old
# image resolved from must stay gone.
! grep -Eq 'ARG PI_AGENT_VERSION|PI_AGENT_VERSION=' "$dockerfile" ||
	fail "Dockerfile still hardcodes PI_AGENT_VERSION; the record owns the resolution"
! grep -Fq 'git ls-remote' "$dockerfile" ||
	fail "Dockerfile still resolves a record inside the build; initializeCommand owns the resolution"

# --- the Dockerfile consumes the records -----------------------------------
grep -Fq 'COPY .devcontainer/pi-cli.version .devcontainer/pi-cli.resolved /tmp/agent-versions/pi-cli/' "$dockerfile" ||
	fail "Dockerfile does not copy the pi-cli policy and record"
grep -Fq 'npm install -g --no-audit --no-fund "@earendil-works/pi-coding-agent@$version"' "$dockerfile" ||
	fail "Dockerfile does not install the recorded pi release"
grep -Fq 'test "$(pi --version)" = "$version"' "$dockerfile" ||
	fail "Dockerfile does not assert the installed pi version against the record"

want=$(tr -d '[:space:]' < "$devc/my-agent-setup.version")
grep -Fxq "ARG MY_AGENT_SETUP_TAG=$want" "$dockerfile" ||
	fail "Dockerfile ARG MY_AGENT_SETUP_TAG does not equal $want"
grep -Fq 'COPY .devcontainer/my-agent-setup.* /tmp/' "$dockerfile" ||
	fail "Dockerfile does not copy the policy and resolved release into the build"
grep -Fq 'git clone --depth 1 --branch "${setup_tag}"' "$dockerfile" ||
	fail "Dockerfile does not clone the resolved release"
# Release-only, two subjects: the clone lands on the STABLE real path (not
# a versioned directory behind a symlink), the image asserts the release
# carries the installer, and the stamp lives on that same path.
grep -Fq '"/opt/pi-packages/my-agent-setup" \' "$dockerfile" ||
	fail "Dockerfile does not clone the resolved release to the stable real path /opt/pi-packages/my-agent-setup"
if grep -Eq 'ln -sfn|my-agent-setup-\$\{setup_tag\}"?$' "$dockerfile"; then
	fail "Dockerfile still exposes the release through a versioned clone and a symlink"
fi
grep -Fq 'test -f /opt/pi-packages/my-agent-setup/scripts/install.sh' "$dockerfile" ||
	fail "Dockerfile does not assert the baked release carries scripts/install.sh"
grep -Fq 'printf '\''%s\n'\'' "${setup_tag}" > "/opt/pi-packages/my-agent-setup/.my-agent-setup-tag"' "$dockerfile" ||
	fail "Dockerfile does not stamp the image with the resolved release"
grep -Fxq 'ENV MY_AGENT_SETUP_TAG=${MY_AGENT_SETUP_TAG}' "$dockerfile" ||
	fail "Dockerfile does not export MY_AGENT_SETUP_TAG to the container"
grep -Fxq 'LABEL org.rriboulet.pi-package="${MY_AGENT_SETUP_TAG}"' "$dockerfile" ||
	fail "Dockerfile does not label the image with the release policy"
grep -Fq 'mkdir -p /home/vscode/.pi/agent /home/vscode/.pi/gh' "$dockerfile" ||
	fail "Dockerfile does not pre-create the pi volume's mount point"

# --- R5 parity: the system-wide gh credential helper -----------------------
# The one registration the other three images already carry: plain
# `git push` over https must work in a FRESH container, where ~/.gitconfig
# does not exist and GH_TOKEN arrives from the host environment.
grep -Fq "git config --system credential.https://github.com.helper '!/usr/bin/gh auth git-credential'" "$dockerfile" ||
	fail "Dockerfile does not register the system-wide gh credential helper for github.com"
grep -Fq "git config --system credential.https://gist.github.com.helper '!/usr/bin/gh auth git-credential'" "$dockerfile" ||
	fail "Dockerfile does not register the system-wide gh credential helper for gist.github.com"

# --- devcontainer.json runs the resolver and pins the features -------------
grep -Fq 'resolve-agent-versions.sh' "$config" ||
	fail "devcontainer.json does not resolve the records in initializeCommand"
grep -Fq '"ghcr.io/devcontainers/features/github-cli:1": {' "$config" &&
	grep -Fq '"version": "2.103.2"' "$config" ||
	fail "devcontainer.json does not pin the github-cli feature at the sibling version"

# --- the lock matches the sibling pins (spec A4) ---------------------------
grep -Fq '"version": "2.7.1"' "$lock" ||
	fail "devcontainer-lock.json does not pin common-utils at the sibling version 2.7.1"
grep -Fq '"version": "1.1.3"' "$lock" ||
	fail "devcontainer-lock.json does not pin github-cli at the sibling version 1.1.3"

# --- compose mounts the volume; no host checkout ---------------------------
grep -Fq 'pi-config:/home/vscode/.pi' "$compose" ||
	fail "compose does not mount the private pi volume"
grep -Fq 'name: analytics-agent_devcontainer_pi-config' "$compose" ||
	fail "compose does not name the pi volume explicitly"

# --- postCreate reads the records ------------------------------------------
grep -Fq 'PI_PACKAGE=/opt/pi-packages/my-agent-setup' "$post_create" ||
	fail "postCreate does not declare the baked package path"
grep -Fq 'my-agent-setup.version' "$post_create" ||
	fail "postCreate does not read this checkout's release policy"
grep -Fq 'my-agent-setup.resolved' "$post_create" ||
	fail "postCreate does not compare the baked release with the resolved stamp"
grep -Fq 'pi-cli.resolved' "$post_create" ||
	fail "postCreate does not check pi against its record"
grep -Fq 'for subject in pi-cli my-agent-setup; do' "$post_create" ||
	fail "postCreate does not run the version-policy gate on both subjects"
grep -Fq 'assert-agent-version-record.sh" "$subject" "$REPO/.devcontainer"' "$post_create" ||
	fail "postCreate does not call the version-policy gate on this checkout's records"
# The guarded volume prep runs FIRST, before any other postCreate write
# (spec R3/D3); its exact-match dangling-link pruning replaces the
# hand-rolled loop.
grep -Eq 'prepare-pi-config-volume\.sh"? /home/vscode/\.pi' "$post_create" ||
	fail "postCreate does not run the guarded volume prep"
prep_line=$(grep -nm1 'prepare-pi-config-volume\.sh' "$post_create" | cut -d: -f1)
for block in seed-zsh-p10k.sh merge-theme.sh merge-trust.sh install-osc52-clipboard.sh gh-auth-section.sh; do
	block_line=$(grep -nm1 "$block" "$post_create" | cut -d: -f1)
	[ -n "$block_line" ] || fail "postCreate does not call the vendored $block"
	[ "$prep_line" -lt "$block_line" ] || fail "$block runs before the guarded volume prep"
done
! grep -Fq '/shared-pi-state' "$post_create" ||
	fail "postCreate still hand-rolls the dangling-link guard; the canonical prep owns it"

sh "$root/.devcontainer/resolve-agent-versions.test.sh"
sh "$root/.devcontainer/assert-agent-version-record.test.sh"

printf 'agent-versions policy: resolver, Dockerfile, compose, devcontainer.json and postCreate agree\n'
