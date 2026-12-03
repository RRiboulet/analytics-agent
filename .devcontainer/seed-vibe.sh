#!/bin/sh
# Seed a Vibe home (VIBE_HOME) from the baked my-agent-setup release,
# idempotently.
#
# postCreate.sh runs this on every container create, and the named volume it
# seeds survives rebuilds, so every step below must be a no-op on a volume that
# is already seeded - never clobber a choice made inside the container:
#
#   - scripts/install.sh --user links the skills into ~/.agents/skills and
#     --instructions writes the managed routing block into ~/.vibe/AGENTS.md
#     (upstream's --vibe mode retired with the v3.x releases). Re-running
#     refreshes the block in place and leaves correct links alone.
#   - when the release ships a vibe-plugin/ (optional; upstream dropped it in
#     v3.x, so the kit detects it here instead of pinning it at build time),
#     it is linked as vibe-plugin/ -> ~/.vibe/plugins/my-agent-vibe, the
#     destination layout v2.2.1's installer used. A release without one just
#     seeds config only, loudly.
#   - config.toml gains the parent default, active_model = "zai-glm-5-3",
#     only when the key is absent: model selection stays with whoever uses this
#     container, the same rule pi's settings template has ("a rebuild never
#     overwrites a setting made in here").
#   - trusted_folders.toml gains /workspace in `trusted`, preserving every
#     other entry, so Vibe does not ask to trust the one folder this container
#     exists to work on.
#
# Credentials are deliberately absent from all of it (spec
# 2026-11-29, R5): Vibe reads provider keys from the process environment -
# MISTRAL_API_KEY arrives through devcontainer.json - so this script never
# seeds, reads or touches $VIBE_HOME/.env.
#
# Usage: seed-vibe.sh <pi-package> <vibe-dir>
#   <pi-package> the baked /opt/pi-packages/my-agent-setup release postCreate
#                passes as $PI_PACKAGE (skills, routing snippet and, when the
#                release ships one, the vibe-plugin source)
#   <vibe-dir>   the Vibe home to seed ($VIBE_HOME in this container)
set -eu

if [ "$#" -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
	echo "usage: $0 <repo> <vibe-dir>" >&2
	exit 2
fi
repo=$1
vibe_dir=$2

fail() { printf 'seed-vibe: %s\n' "$*" >&2; exit 1; }
warn() { printf 'seed-vibe: %s\n' "$*" >&2; }

# install.sh seeds the skills under $HOME (its --user convention) while this
# script seeds the vibe dir postCreate passes it, and the routing block and
# optional plugin land inside that vibe dir. In this container the vibe dir is
# $HOME/.vibe; if they ever diverge, the seeding would silently split across
# two homes - half the state on the volume, half lost with the container - so
# refuse loudly instead.
if [ "$vibe_dir" != "$HOME/.vibe" ]; then
	fail "$vibe_dir is not \$HOME/.vibe, where the routing block and plugin must live next to the seeded config; refusing to split the setup"
fi

bash "$repo/scripts/install.sh" --user --instructions "$vibe_dir/AGENTS.md"

# --- optional vibe-plugin: install it only when the release ships one ---------
# Upstream's --vibe mode carried this (vibe-plugin/ linked into
# ~/.vibe/plugins/my-agent-vibe); the current release dropped the plugin, so
# the kit detects it here rather than failing the build on a path upstream no
# longer guarantees. A plugin this seed linked stays; anything else already
# sitting at the destination is left alone with a warning.
plugin_dst_dir="$vibe_dir/plugins"
plugin_dst="$plugin_dst_dir/my-agent-vibe"
if [ -f "$repo/vibe-plugin/plugin.json" ]; then
	mkdir -p "$plugin_dst_dir"
	if [ -L "$plugin_dst" ] && [ "$(readlink "$plugin_dst")" = "$repo/vibe-plugin" ]; then
		printf 'seed-vibe: the vibe-plugin is already linked to %s\n' "$plugin_dst"
	elif [ -e "$plugin_dst" ] || [ -L "$plugin_dst" ]; then
		warn "$plugin_dst exists and was not installed from this repo; leaving it (replace it by hand if you want a different one)"
	else
		ln -s "$repo/vibe-plugin" "$plugin_dst"
		printf 'seed-vibe: linked the vibe-plugin to %s\n' "$plugin_dst"
	fi
else
	# Migrate a link an earlier seed layout made before an upgrade to a
	# plugin-less release: it now dangles into a clone path that is gone,
	# so remove it. Only a symlink into one of the roots this kit's own
	# seeders ever used counts as ours - this script's own "$repo/vibe-plugin"
	# and the two historical baked-release roots v2.2.1's installer
	# allowlists as stale-managed (/agent-setup-vibe and
	# /opt/agent-setup-vibe, where the src.tar-era kit baked the tree,
	# with the plugin either at the tree root or inside the
	# my-agent-setup checkout). Anything else at the destination - a real
	# directory, a link pointing anywhere else - is not ours to touch.
	if [ -L "$plugin_dst" ]; then
		case "$(readlink "$plugin_dst")" in
			"$repo/vibe-plugin" | \
			/agent-setup-vibe/vibe-plugin | \
			/opt/agent-setup-vibe/vibe-plugin | \
			/opt/agent-setup-vibe/my-agent-setup/vibe-plugin)
				rm -f "$plugin_dst"
				printf 'seed-vibe: removed the stale my-agent-vibe link (this release ships no vibe-plugin)\n'
				;;
			*)
				warn "$plugin_dst exists and was not installed from this repo; leaving it"
				;;
		esac
	elif [ -e "$plugin_dst" ]; then
		warn "$plugin_dst exists and was not installed from this repo; leaving it"
	fi
	tag=$(cat "$repo/.pi-agent-setup-tag" 2>/dev/null || true)
	printf 'seed-vibe: my-agent-setup %s: release ships no vibe-plugin; seeding config only\n' "${tag:-unknown}"
fi

# --- config.toml: the parent default, without clobbering ----------------------
config="$vibe_dir/config.toml"
if ! grep -qE '^[[:space:]]*active_model[[:space:]]*=' "$config" 2>/dev/null; then
	# Prepend, never append: a bare key is a root-level key only before the
	# first table header, and a line appended after e.g. [session_logging]
	# would land inside that table instead. Written through a temp file and
	# renamed, like postCreate's other config writes, so a 0-byte file can
	# never land here.
	if [ -f "$config" ]; then
		{ printf 'active_model = "zai-glm-5-3"\n\n'; cat "$config"; } > "$config.tmp"
	else
		printf 'active_model = "zai-glm-5-3"\n' > "$config.tmp"
	fi
	mv -f "$config.tmp" "$config"
fi

# --- trusted_folders.toml: trust /workspace, keep every other entry -----------
# The file holds two top-level arrays, `trusted` and `untrusted`, in the
# single-line form Vibe itself writes (read from a host's
# ~/.vibe/trusted_folders.toml). Anything hand-edited away from that form is
# left untouched with a warning: a sed that guessed wrong would corrupt a
# trust decision, which is worse than asking whoever runs this to add one
# line by hand. A missing file is created in Vibe's own empty-file shape.
trust="$vibe_dir/trusted_folders.toml"
if [ ! -f "$trust" ]; then
	printf 'trusted = ["/workspace"]\nuntrusted = []\n' > "$trust.tmp"
	mv -f "$trust.tmp" "$trust"
elif grep -qE '^[[:space:]]*trusted[[:space:]]*=.*"/workspace"' "$trust"; then
	: # already trusted; a re-run must not touch the file
elif grep -qE '^[[:space:]]*trusted[[:space:]]*=[[:space:]]*\[\][[:space:]]*$' "$trust"; then
	sed 's|^\([[:space:]]*trusted[[:space:]]*=[[:space:]]*\)\[\]$|\1["/workspace"]|' "$trust" > "$trust.tmp"
	mv -f "$trust.tmp" "$trust"
elif grep -qE '^[[:space:]]*trusted[[:space:]]*=[[:space:]]*\[.+\][[:space:]]*$' "$trust"; then
	sed 's|^\([[:space:]]*trusted[[:space:]]*=[[:space:]]*\[\)\(.*\)\]\([[:space:]]*\)$|\1"/workspace", \2]|' "$trust" > "$trust.tmp"
	mv -f "$trust.tmp" "$trust"
else
	warn "$trust is not in the single-line trusted-array form Vibe writes; trust /workspace by hand (or with /trusted-folders)"
fi

printf 'seed-vibe: %s seeded\n' "$vibe_dir"
