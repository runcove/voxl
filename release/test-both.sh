#!/bin/bash
# test-both.sh <distro>: in a clean container with the distribution's own Xvfb package, without a network and
# as a user without rights. Starts the patched Xvfb, asks it who it is, and connects the viewer to it.
. "$(dirname "$0")/lib.sh"
read_pins /pins.env
pick_distro "$1"
export HOME=/tmp/home XAUTHORITY=/tmp/home/xauth
mkdir -p "$HOME"
tar -xzf "/out/voxl-$DISTRO-amd64.tar.gz" -C /tmp
tar -xzf "/out/xvfb-$DISTRO-amd64.tar.gz" -C /tmp
X=/tmp/xvfb-$DISTRO-amd64/Xvfb V=/tmp/voxl-$DISTRO-amd64/voxl

if [[ "$FAMILY" == fedora ]]; then
    have="$(rpm -q --qf '%{SOURCERPM}' xorg-x11-server-Xvfb)" have="${have#xorg-x11-server-}" have="${have%.src.rpm}"
else
    have="$(dpkg-query -W -f='${source:Version}' xvfb)"
fi
[[ "$have" == "$XORG_VERSION" ]] || die "the distribution's xvfb is built from xorg-server $have, the pin is $XORG_VERSION"
if ldd "$X" | grep 'not found'; then die "Xvfb is missing a library"; fi

pid=""
start() { # <Xvfb> <display number>
    touch "$XAUTHORITY"
    xauth -q add ":$2" . "$(mcookie)"
    "$1" ":$2" -screen 0 1600x1000x24 -shmem -nolisten tcp -auth "$XAUTHORITY" > "/tmp/xvfb-$2.log" 2>&1 &
    pid=$!
    for _ in $(seq 100); do
        if [[ -S "/tmp/.X11-unix/X$2" ]] && kill -0 "$pid" 2> /dev/null; then return 0; fi
        kill -0 "$pid" 2> /dev/null || break
        sleep 0.1
    done
    cat "/tmp/xvfb-$2.log" >&2
    die "$1 does not start"
}
axes() { DISPLAY=":$1" xinput list --long 'Virtual core XTEST pointer' | grep -oE 'type: [0-9]+ \((vertical|horizontal)\)' | sort -u | tr '\n' ' ' || true; }

start "$X" 90
info="$(DISPLAY=:90 xdpyinfo)"
grep -q 'dimensions: *1600x1000 pixels' <<< "$info" || die "xdpyinfo does not see the screen: $info"
echo "Xvfb in a clean $DISTRO: display :90, $(sed -n 's/^vendor release number: */X server /p' <<< "$info"), $(grep -o '1600x1000 pixels' <<< "$info")"
[[ "$(axes 90)" == "type: 1 (vertical) type: 2 (horizontal) " ]] || die "the test pointer has no scroll axes: $(axes 90)"
awk -v pid="$pid" 'NR > 1 && $5 == pid { n++; if ($3 !~ /^[0-7]*00$/) { print "mode " $3; bad = 1 } } END { exit !(n && !bad) }' /proc/sysvipc/shm \
    || die "the screen's shared memory is missing or open to others"
echo "Xvfb: scroll axes $(axes 90); screen memory is private"

VOXL_PASSWORD="$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"
export VOXL_PASSWORD
DISPLAY=:90 "$V" --addr 127.0.0.1 --port 6987 --audio-enabled=true --microphone-enabled=false --file-transfers=none > /tmp/voxl.log 2>&1 &
viewer=$!
for _ in $(seq 50); do curl -fs http://127.0.0.1:6987/healthz > /dev/null 2>&1 && break; sleep 0.2; done
hello="$(timeout 15 python3 -I /release/hello.py 6987)" || { tail -n 5 /tmp/voxl.log >&2; die "the viewer does not answer"; }
python3 -I -c 'import json, sys; h = json.loads(sys.argv[1]); sys.exit(0 if h.get("t") == "hello" and h.get("audio") is True else "no hello with audio")' "$hello"
echo "viewer on that display: $hello"
kill "$viewer" "$pid"

# The distribution's own Xvfb must lack the axes: else the patch is no longer needed.
start /usr/bin/Xvfb 91
[[ -z "$(axes 91)" ]] || die "the distribution's own Xvfb has scroll axes already"
kill "$pid"
