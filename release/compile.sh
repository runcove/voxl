#!/bin/bash
# compile.sh <distro> <jobs>: in the build container, without a network and as a user without rights.
# Compiles both programs from /sources (read-only) into /work.
. "$(dirname "$0")/lib.sh"
read_pins /pins.env
pick_distro "$1"
jobs=$2
[[ "$(id -u)" != 0 ]] || die "must not run as root"

# No network: no interface but the machine's own, and an address cannot be reached.
nets="$(cd /sys/class/net && echo *)"
[[ "$nets" == lo ]] || die "this container has a network: $nets"
if timeout 5 bash -c ': < /dev/tcp/1.1.1.1/443' 2> /tmp/net; then die "this container reaches the internet"; fi
echo "network interfaces: $nets; 1.1.1.1: $(sed -n 's/.*: //p' /tmp/net | tail -n 1)"

# The viewer. --frozen: cargo may neither fetch nor change the list of crates.
start=$SECONDS
mkdir -p /work/home /work/target
tar -xzf "/sources/viewer/voxl-server-$VOXL_VERSION.crate" -C /work
S=/work/voxl-server-$VOXL_VERSION
for p in /sources/viewer/patches/*.patch; do
    [[ -e "$p" ]] || continue
    patch -d "$S" -p1 --fuzz=0 --no-backup-if-mismatch -s < "$p"
done
mkdir -p "$S/.cargo"
printf '[source.crates-io]\nreplace-with = "vendored"\n[source.vendored]\ndirectory = "/sources/viewer/vendor"\n' > "$S/.cargo/config.toml"
cd "$S"
export HOME=/work/home CARGO_HOME=/work/home CARGO_TARGET_DIR=/work/target
CARGO_PROFILE_RELEASE_DEBUG=0 CARGO_PROFILE_RELEASE_STRIP=symbols cargo build --release --frozen --bin voxl -j "$jobs" > /work/viewer.log 2>&1 \
    || { tail -n 40 /work/viewer.log >&2; die "the viewer does not compile"; }
cargo metadata --frozen --format-version 1 --filter-platform x86_64-unknown-linux-gnu > /work/metadata.json
echo "viewer: compiled in $((SECONDS - start)) s"

# The screen server: the distribution's package build, as it does it, with our patch.
start=$SECONDS
mkdir /work/xvfb
cd /work/xvfb
dpkg-source --no-copy -x /sources/xvfb/xorg-server_*.dsc xorg-server > /dev/null 2> /work/dpkg-source.log || { cat /work/dpkg-source.log >&2; die "dpkg-source refuses the source"; }
cd xorg-server
patch -p1 --fuzz=0 --no-backup-if-mismatch -s < /release/patches/xorg-server-xtest-scroll.patch || die "the patch does not apply to xorg-server $XORG_VERSION"
DEB_BUILD_OPTIONS="nocheck noautodbgsym parallel=$jobs" dpkg-buildpackage -b -us -uc -d -nc "-j$jobs" > /work/xvfb.log 2>&1 \
    || { tail -n 40 /work/xvfb.log >&2; die "the screen server does not compile"; }
[[ -f debian/build/main/hw/vfb/Xvfb ]] || die "the build left no Xvfb"
echo "Xvfb: compiled in $((SECONDS - start)) s"
