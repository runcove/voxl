#!/bin/bash
# build.sh <distro> <work folder> <out folder>: builds, packs and tests both programs for one distribution.
# The same here and in the workflow. Needs podman, and nothing else. Both folders must not exist or be empty.
# JOBS: how many compile jobs at once (default: every processor). PINS: another pins file, to try a change.
# NETWORK: the podman network of the steps that download (default: podman's own; "host" where that one has no way out).
. "$(dirname "$0")/lib.sh"
[[ $# == 3 ]] || die "usage: build.sh <distro> <work folder> <out folder>"
here="$(cd "$(dirname "$0")" && pwd)"
pins="$(realpath "${PINS:-$here/pins.env}")"
read_pins "$pins"
pick_distro "$1"
[[ "$(uname -m)" == x86_64 ]] || die "only x86-64 is built"
for d in "$2" "$3"; do
    mkdir -p "$d"
    [[ -z "$(ls -A "$d")" ]] || die "$d is not empty"
done
work="$(cd "$2" && pwd)" out="$(cd "$3" && pwd)"
mkdir "$work/sources" "$work/build" "$work/context"
# The compile's user is another than the one who runs this.
chmod 0777 "$work/build"

args=() net=()
[[ -z "${NETWORK:-}" ]] || net=(--network "$NETWORK")
for n in BASE ARCHIVE_DATE X264 XORG_VERSION RUST_DATE RUST_VERSION RUSTC_SHA256 CARGO_SHA256 RUST_STD_SHA256; do args+=(--build-arg "$n=${!n}"); done
declare -A image
for t in viewer test build; do
    echo "== container: $t"
    podman build -q "${net[@]}" --format docker --iidfile "$work/$t.id" --target "$t" "${args[@]}" -f "$here/Containerfile" "$work/context" > "$work/$t.log" 2>&1 \
        || { tail -n 30 "$work/$t.log" >&2; die "the container $t cannot be built"; }
    image[$t]="$(cat "$work/$t.id")"
done
run() { # <podman options...>
    podman run --rm --init --security-opt label=disable --security-opt no-new-privileges -v "$here:/release:ro" -v "$pins:/pins.env:ro" "$@"
}
nobody=(--network none --user 65534:65534 --cap-drop all)

echo "== fetch and check the sources"
run "${net[@]}" -v "$work/sources:/sources" "${image[build]}" /release/fetch.sh "$DISTRO"
echo "== compile, without a network"
run "${nobody[@]}" -v "$work/sources:/sources:ro" -v "$work/build:/work" "${image[build]}" /release/compile.sh "$DISTRO" "${JOBS:-$(nproc)}"
echo "== pack"
run --network none -v "$work/sources:/sources:ro" -v "$work/build:/work:ro" -v "$out:/out" "${image[build]}" /release/pack.sh "$DISTRO"
echo "== test"
run "${nobody[@]}" -v "$out:/out:ro" "${image[viewer]}" /release/test-viewer.sh "$DISTRO"
run "${nobody[@]}" -v "$out:/out:ro" "${image[test]}" /release/test-both.sh "$DISTRO"
(cd "$out" && sha256sum -- *)
