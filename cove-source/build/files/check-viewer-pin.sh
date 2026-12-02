#!/bin/sh
# check-viewer-pin.sh — refuse a desktop viewer pin of the wrong shape or too new to build.
# Usage: check-viewer-pin.sh <version> <sha256> <published> <vendor-sha256> <patch-level>
#        <protocol-key> <cooldown-hours> [now, seconds since the epoch]
# The cooldown is tool_cooldown_hours (cove.toml [images] tool_cooldown), compared to the second.
# The pin is desktop_viewer_* (and voxl_protocol_key) in distros/tier-defaults.yml; provision-desktop-viewer.yml runs this
# before it downloads anything, and tests/test-desktop-viewer.sh runs it with a fixed now.
# Exits 0 when the pin holds, 1 when it does not (with the reason on stderr), 2 on usage.
set -u
[ $# -eq 7 ] || [ $# -eq 8 ] || { echo "usage: check-viewer-pin.sh <version> <sha256> <published> <vendor-sha256> <patch-level> <protocol-key> <cooldown-hours> [now]" >&2; exit 2; }
version=$1 sha=$2 published=$3 vendor=$4 patch=$5 key=$6 hours=$7 now=${8:-$(date -u +%s)}
bad() { echo "check-viewer-pin: $*" >&2; exit 1; }
echo "$version" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+' || bad "the version '$version' is not X.Y.Z"
echo "$sha" | grep -Eqx '[0-9a-f]{64}' || bad "the source tarball's sha256 '$sha' is not 64 lowercase hex digits"
echo "$vendor" | grep -Eqx '[0-9a-f]{64}' || bad "the vendored tree's sha256 '$vendor' is not 64 lowercase hex digits"
echo "$patch" | grep -Eqx '[0-9]+' || bad "the patch level '$patch' is not a whole number"
[ "$key" = "v$version-cove.$patch" ] || bad "the protocol key '$key' is not v$version-cove.$patch"
echo "$hours" | grep -Eqx '[0-9]+' || bad "the cooldown '$hours' is not a whole number of hours"
echo "$published" | grep -Eqx '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z' || bad "the publish time '$published' is not YYYY-MM-DDTHH:MM:SSZ"
pub=$(date -u -d "$published" +%s 2>/dev/null) || bad "the publish time '$published' is not a date"
age=$((now - pub))
[ "$age" -ge $((hours * 3600)) ] || bad "voxl $version was published $published, under $hours hours ago: the build takes releases at least $hours hours old (tool_cooldown_hours)"
echo "voxl $version, published $published ($((age / 3600)) hours ago), protocol key $key"
