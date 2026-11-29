#!/bin/sh
# Offline behaviour tests for the postCreate Vibe seeding (seed-vibe.sh).
#
# The seeding source here is a fabricated checkout of the baked release: in
# this repo the source postCreate passes is $PI_PACKAGE, the my-agent-setup
# release the image clones, so the real installer is not on this repo's root
# and the suite stands in for it with a stub implementing the exact --vibe
# surface seed-vibe.sh relies on (links the skills, writes the managed routing
# block, links the plugin). The real installer is pinned by my-agent-setup's
# own scripts/test.sh; the stub keeps this vendored suite offline, and
# everything else is the real code path postCreate runs.
#
# The cases pin the idempotency discipline postCreate relies on: the named
# volume survives rebuilds, so a re-run against an already-seeded volume must
# land byte-identical files and never clobber a choice made inside the
# container - a switched active_model stays, a trust entry added by hand
# stays, and a trust file edited out of the single-line form Vibe writes is
# warned about, not silently rewritten.
#
# Every case seeds a fresh HOME (fresh_home) except the idempotency case,
# which is the re-run.
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0 HUP INT TERM

repo="$tmp/repo"
home="$tmp/home"
vibe="$home/.vibe"
mkdir -p "$repo/scripts" "$repo/vibe-plugin" "$home"

# A minimal but real source checkout, shaped like the baked release the image
# clones: a stub scripts/install.sh (see the header), two fabricated skills
# and a fingerprintable plugin manifest. install.sh resolves the checkout
# from its own location, so the copy seeds from the fabricated source.
cat > "$repo/scripts/install.sh" <<'EOF'
#!/bin/sh
# Stand-in for my-agent-setup's scripts/install.sh --vibe: links the skills
# into ~/.agents/skills, writes the managed routing block into ~/.vibe/
# AGENTS.md, links the plugin into ~/.vibe/plugins/my-agent-vibe - the exact
# surface seed-vibe.sh relies on. The real installer is pinned by
# my-agent-setup's own test suite.
set -eu
repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
[ -d "$repo/skills" ] || { echo "stub install: no skills directory" >&2; exit 1; }
mkdir -p "$HOME/.agents/skills" "$HOME/.vibe/plugins"
for skill in "$repo"/skills/*; do
	ln -sfn "$skill" "$HOME/.agents/skills/$(basename "$skill")"
done
agents="$HOME/.vibe/AGENTS.md"
if ! grep -qxF '<!-- agent-skills:begin -->' "$agents" 2>/dev/null; then
	printf '\n<!-- agent-skills:begin -->\nrouting\n<!-- agent-skills:end -->\n' >> "$agents"
fi
ln -sfn "$repo/vibe-plugin" "$HOME/.vibe/plugins/my-agent-vibe"
EOF
chmod +x "$repo/scripts/install.sh"
for name in alpha beta; do
	mkdir -p "$repo/skills/$name"
	printf -- '---\nname: %s\ndescription: "x"\n---\nbody\n' "$name" \
		> "$repo/skills/$name/SKILL.md"
done
printf '%s\n' '{"name": "my-agent-vibe"}' > "$repo/vibe-plugin/plugin.json"

fresh_home() {
	rm -rf "$home"
	mkdir -p "$home"
}

seed() {
	HOME="$home" sh "$root/.devcontainer/seed-vibe.sh" "$repo" "$vibe"
}

# snapshot <file> / unchanged <file> - byte-identity across a re-run.
snapshot() { cp "$1" "$tmp/snap-$(basename "$1")"; }
unchanged() {
	cmp -s "$tmp/snap-$(basename "$1")" "$1" || {
		echo "a re-run changed $1" >&2
		exit 1
	}
}

# 1. A fresh volume seeds everything: the skills, the routing block, the
# plugin link, the parent default and trust for the workspace.
seed
[ -f "$home/.agents/skills/alpha/SKILL.md" ] || {
	echo 'the seeded skills do not resolve' >&2
	exit 1
}
[ -f "$home/.agents/skills/beta/SKILL.md" ] || {
	echo 'the seeded skills do not resolve' >&2
	exit 1
}
agents="$vibe/AGENTS.md"
[ -f "$agents" ] || { echo 'the routing snippet was not seeded' >&2; exit 1; }
[ "$(grep -cxF '<!-- agent-skills:begin -->' "$agents")" = "1" ] || {
	echo 'the routing block was not written exactly once' >&2
	exit 1
}
[ -f "$vibe/plugins/my-agent-vibe/plugin.json" ] || {
	echo 'the plugin was not seeded' >&2
	exit 1
}
[ "$(cat "$vibe/config.toml")" = 'active_model = "zai-glm-5-3"' ] || {
	echo 'config.toml was not seeded with the parent default' >&2
	exit 1
}
[ "$(cat "$vibe/trusted_folders.toml")" = 'trusted = ["/workspace"]
untrusted = []' ] || {
	echo 'trusted_folders.toml was not seeded with /workspace' >&2
	exit 1
}

# 2. Idempotency: a second run against the seeded volume lands byte-identical
# files - the discipline that makes postCreate safe on every rebuild.
for f in "$vibe/config.toml" "$vibe/trusted_folders.toml" "$agents"; do
	snapshot "$f"
done
seed
for f in "$vibe/config.toml" "$vibe/trusted_folders.toml" "$agents"; do
	unchanged "$f"
done

# 3. config.toml gains the parent default without clobbering: other keys and
# tables survive, and the key lands at the root - line one, before any table
# header, where a bare TOML key is a root key.
fresh_home
mkdir -p "$vibe"
printf 'theme = "auto"\n\n[session_logging]\nenabled = true\n' > "$vibe/config.toml"
seed
[ "$(head -n 1 "$vibe/config.toml")" = 'active_model = "zai-glm-5-3"' ] || {
	echo 'the parent default did not land as a root-level key' >&2
	exit 1
}
[ "$(grep -c '^[[:space:]]*active_model[[:space:]]*=' "$vibe/config.toml")" = "1" ] || {
	echo 'the seeded config does not hold exactly one active_model' >&2
	exit 1
}
grep -qxF 'theme = "auto"' "$vibe/config.toml" || {
	echo 'the seed clobbered an existing config key' >&2
	exit 1
}
grep -qxF '[session_logging]' "$vibe/config.toml" || {
	echo 'the seed clobbered an existing config table' >&2
	exit 1
}

# 4. An existing pin - a model switched inside the container - is a choice,
# not a gap: the seed must not touch it.
fresh_home
mkdir -p "$vibe"
printf 'active_model = "mistral-large-4-0"\ntheme = "auto"\n' > "$vibe/config.toml"
snapshot "$vibe/config.toml"
seed
unchanged "$vibe/config.toml"

# 5. Trust merges into the array Vibe itself writes: /workspace is added,
# every other entry and the untrusted list survive.
fresh_home
mkdir -p "$vibe"
printf 'trusted = ["/other"]\nuntrusted = ["/tmp"]\n' > "$vibe/trusted_folders.toml"
seed
[ "$(grep -E '^[[:space:]]*trusted[[:space:]]*=' "$vibe/trusted_folders.toml")" \
	= 'trusted = ["/workspace", "/other"]' ] || {
	echo 'the trust seed did not merge into the existing array' >&2
	exit 1
}
grep -qxF 'untrusted = ["/tmp"]' "$vibe/trusted_folders.toml" || {
	echo 'the trust seed clobbered the untrusted list' >&2
	exit 1
}

# 6. A volume that already trusts /workspace is left byte-identical.
fresh_home
mkdir -p "$vibe"
printf 'trusted = ["/workspace", "/a"]\nuntrusted = []\n' > "$vibe/trusted_folders.toml"
snapshot "$vibe/trusted_folders.toml"
seed
unchanged "$vibe/trusted_folders.toml"

# 7. A trust file edited away from the single-line form Vibe writes fails
# loudly - a warning, the file untouched, the seed still succeeding: trust is
# a convenience, and a sed that guessed wrong would corrupt a trust decision.
fresh_home
mkdir -p "$vibe"
printf 'trusted = [\n  "/a",\n]\nuntrusted = []\n' > "$vibe/trusted_folders.toml"
snapshot "$vibe/trusted_folders.toml"
seed 2>"$tmp/err"
grep -q 'by hand' "$tmp/err" || {
	echo 'a hand-edited trust file was not reported loudly' >&2
	exit 1
}
unchanged "$vibe/trusted_folders.toml"

# 8. A vibe dir that is not $HOME/.vibe is refused: install.sh --vibe seeds
# $HOME/.vibe, so seeding anywhere else would split the setup across two
# homes. The usage form fails the same way, and neither may write anything.
fresh_home
if HOME="$home" sh "$root/.devcontainer/seed-vibe.sh" \
	"$repo" "$tmp/elsewhere" >"$tmp/out" 2>"$tmp/err"; then
	echo 'seed-vibe accepted a vibe dir that is not $HOME/.vibe' >&2
	exit 1
fi
grep -q 'not .HOME/.vibe' "$tmp/err" || {
	echo 'the diverged-dir failure did not name the two directories' >&2
	exit 1
}
if HOME="$home" sh "$root/.devcontainer/seed-vibe.sh" \
	>"$tmp/out" 2>"$tmp/err"; then
	echo 'seed-vibe accepted a missing vibe-dir argument' >&2
	exit 1
fi
[ ! -e "$home/.vibe" ] || {
	echo 'the refused runs still seeded $HOME/.vibe' >&2
	exit 1
}

# 9. A failing install.sh aborts the seed: postCreate treats the skill set and
# plugin as required, and the config/trust steps must not run half-seeded
# behind an installer that died.
rm -rf "$repo/skills"
if seed >"$tmp/out" 2>"$tmp/err"; then
	echo 'seed-vibe unexpectedly ran past a failed installer' >&2
	exit 1
fi
[ ! -e "$vibe/config.toml" ] || {
	echo 'the seeding ran on past a failed installer' >&2
	exit 1
}

printf 'seed-vibe: fresh, idempotency, clobber-never, trust-merge and failure cases passed\n'
