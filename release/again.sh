#!/bin/bash
# again.sh <command...>: runs a download again when it fails, after 10, 30, 60, 120 and 240 seconds. An archive that
# answers "503" is often back after minutes, and apt's own five tries are over within one. What a command checks, it
# checks every time; so a wrong checksum or signature still ends the build, only later.
for pause in 10 30 60 120 240 0; do
    "$@" && exit 0
    code=$?
    [[ $pause != 0 ]] || break
    echo "again.sh: '$*' failed (exit $code), once more in $pause s" >&2
    sleep "$pause"
done
echo "again.sh: '$*' failed for good" >&2
exit "$code"
