#!/bin/bash
# collect-test.sh: gives collect.sh made-up parts, good ones and exchanged ones. Needs jq, and nothing else.
. "$(dirname "$0")/lib.sh"
here="$(cd "$(dirname "$0")" && pwd)"
read_pins "$here/pins.env"
t="$(mktemp -d)"
trap 'rm -rf -- "$t"' EXIT

parts() { # makes new parts, and what the two build jobs say about them
    rm -rf -- "$t/parts" "$t/out"
    local a d p
    for a in "${ARCHES[@]}"; do
        for d in "${DISTROS[@]}"; do
            p="$t/parts/part-$d-$a"
            mkdir -p "$p"
            for n in voxl xvfb; do echo "$n $d $a" > "$p/$n-$d-$a.tar.gz"; echo "release=$RELEASE" > "$p/$n-$d-$a.manifest"; done
            for n in xvfb x264; do echo "$n $d" > "$p/$n-$d-source.tar.gz"; done
            [[ "$d" != "$SOURCE_DISTRO" ]] || echo voxl > "$p/voxl-source.tar.gz"
        done
    done
    amd64="$(say amd64)" arm64="$(say arm64)"
}
say() { # <type>: the outputs of that type's build job
    local d
    for d in "${DISTROS[@]}"; do jq -n --arg name "${d//./-}" --arg sum "$(part_sum "$t/parts/part-$d-$1")" '{($name): $sum}'; done | jq -cs add
}
refused() { # <what> <words of the message>
    if "$here/collect.sh" "$t/parts" "$t/out" "$amd64" "$arm64" > "$t/log" 2>&1; then die "taken: $1"; fi
    grep -qF -- "$2" "$t/log" || { cat "$t/log" >&2; die "refused, but for another reason: $1"; }
    echo "refused: $1"
}

parts
"$here/collect.sh" "$t/parts" "$t/out" "$amd64" "$arm64" > /dev/null
(cd "$t/out" && sha256sum -c --quiet --strict SHA256SUMS)
echo "taken: the builds' own files, $(wc -l < "$t/out/SHA256SUMS")"

parts; echo other > "$t/parts/part-debian-13-amd64/voxl-debian-13-amd64.tar.gz"
refused "an exchanged amd64 file" "part-debian-13-amd64 is not what its build made"
parts; echo other > "$t/parts/part-debian-13-amd64/voxl-debian-13-amd64.tar.gz"; arm64="$(jq -c --arg s "$(part_sum "$t/parts/part-debian-13-amd64")" '. + {"debian-13": $s, "amd64": $s}' <<< "$arm64")"
refused "an exchanged amd64 file, and the arm64 job says its checksum" "part-debian-13-amd64 is not what its build made"
parts; mv "$t/parts/part-debian-12-amd64/xvfb-debian-12-amd64.tar.gz" "$t/parts/part-debian-12-amd64/more"
refused "a renamed file" "part-debian-12-amd64 is not what its build made"
parts; rm -r "$t/parts/part-fedora-44-amd64"
refused "a missing part" "part-fedora-44-amd64"
parts; amd64="$(jq -c 'del(.["ubuntu-26-04"])' <<< "$amd64")"
refused "a build that said nothing" "the build said null"
parts; echo other > "$t/parts/part-debian-12-arm64/voxl-fedora-44-amd64.tar.gz"; arm64="$(say arm64)"
refused "an amd64 file in an arm64 part" "two builds made a different voxl-fedora-44-amd64.tar.gz"
parts; echo other > "$t/parts/part-ubuntu-24.04-arm64/x264-ubuntu-24.04-source.tar.gz"; arm64="$(say arm64)"
refused "other sources on arm64" "two builds made a different x264-ubuntu-24.04-source.tar.gz"
parts; echo other > "$t/parts/part-debian-13-arm64/more"; arm64="$(say arm64)"
refused "a file too many" "the files are not those of a release"
parts; echo "release=old" > "$t/parts/part-debian-13-arm64/voxl-debian-13-arm64.manifest"; arm64="$(say arm64)"
refused "a manifest of another release" "is of another release"
