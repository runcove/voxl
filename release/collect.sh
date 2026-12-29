#!/bin/bash
# collect.sh <folder>: checks that a folder holds every file of a release and nothing else, and writes SHA256SUMS.
. "$(dirname "$0")/lib.sh"
[[ $# == 1 && -d "$1" ]] || die "usage: collect.sh <folder>"
read_pins "${PINS:-$(dirname "$0")/pins.env}"
want=(voxl-source.tar.gz)
for d in "${DISTROS[@]}"; do want+=("voxl-$d-amd64".{tar.gz,manifest} "xvfb-$d-amd64".{tar.gz,manifest} "xvfb-$d-source.tar.gz" "x264-$d-source.tar.gz"); done
cd "$1"
diff <(printf '%s\n' "${want[@]}" | sort) <(find . -mindepth 1 ! -path ./SHA256SUMS -printf '%P\n' | sort) || die "the files are not those of a release"
for m in *.manifest; do grep -qx "release=$RELEASE" "$m" || die "$m is of another release"; done
printf '%s\n' "${want[@]}" | sort | xargs sha256sum | tee SHA256SUMS
