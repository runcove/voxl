#!/bin/bash
# collect.sh <parts folder> <release folder>: brings together what the builds left, one folder for each, checks that it is
# every file of a release and nothing else, and writes SHA256SUMS. Both processor types' builds of a distribution pack
# its sources; those must be the same file.
. "$(dirname "$0")/lib.sh"
[[ $# == 2 && -d "$1" ]] || die "usage: collect.sh <parts folder> <release folder>"
read_pins "${PINS:-$(dirname "$0")/pins.env}"
want=(voxl-source.tar.gz)
for d in "${DISTROS[@]}"; do
    want+=("xvfb-$d-source.tar.gz" "x264-$d-source.tar.gz")
    for a in "${ARCHES[@]}"; do want+=("voxl-$d-$a".{tar.gz,manifest} "xvfb-$d-$a".{tar.gz,manifest}); done
done
mkdir -p "$2"
[[ -z "$(ls -A "$2")" ]] || die "$2 is not empty"
for f in "$1"/*/*; do
    to="$2/${f##*/}"
    if [[ -e "$to" ]]; then cmp "$f" "$to" || die "two builds made a different ${f##*/}"; else cp "$f" "$to"; fi
done
cd "$2"
diff <(printf '%s\n' "${want[@]}" | sort) <(find . -mindepth 1 ! -path ./SHA256SUMS -printf '%P\n' | sort) || die "the files are not those of a release"
for m in *.manifest; do grep -qx "release=$RELEASE" "$m" || die "$m is of another release"; done
printf '%s\n' "${want[@]}" | sort | xargs sha256sum | tee SHA256SUMS
