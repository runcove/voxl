#!/bin/bash
# test-viewer.sh <distro>: in a clean container that has only the viewer's runtime packages.
. "$(dirname "$0")/lib.sh"
read_pins /pins.env
pick_distro "$1"
tar -xzf "/out/voxl-$DISTRO-amd64.tar.gz" -C /tmp
bin=/tmp/voxl-$DISTRO-amd64/voxl
libs="$(ldd "$bin")"
for l in libopus.so libpulse-simple.so libx264.so; do grep -q "$l" <<< "$libs" || die "the viewer does not link $l"; done
if grep 'not found' <<< "$libs"; then die "the viewer is missing a library"; fi
said="$("$bin" --version)"
[[ "$said" == "voxl $VOXL_VERSION" ]] || die "voxl --version said: $said"
echo "viewer in a clean $DISTRO: $said, $(wc -l <<< "$libs") libraries, all there"
