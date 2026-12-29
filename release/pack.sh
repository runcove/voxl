#!/bin/bash
# pack.sh <distro>: in the build container, without a network. Packs what compile.sh left in /work,
# with licences, manifests and sources, into /out. The same input gives the same bytes: no times, no owners.
. "$(dirname "$0")/lib.sh"
read_pins /pins.env
pick_distro "$1"
umask 022
T=/tmp/pack V=voxl-$DISTRO-amd64 X=xvfb-$DISTRO-amd64
mkdir -p "$T/$V" "$T/$X"
pack() { # <archive> <folder> <name...>
    tar -C "$2" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --mode=u=rwX,go=rX --format=gnu -cf - "${@:3}" | gzip -9n > "/out/$1"
}
if [[ "$FAMILY" == fedora ]]; then
    packages() { rpm -q --qf 'package=%{NAME} %{EVR} (source %{SOURCERPM})\n' "$@"; }
    archive() { printf 'archive=%s\narchive_sha256=%s\n' "$TREE" "$TREE_SHA256"; }
    installed=("$X264" opus libyuv pulseaudio-libs libxcb gcc gcc-c++ pkgconf-pkg-config clang-devel golang-github-evanw-esbuild
        x264-devel libyuv-devel opus-devel pulseaudio-libs-devel libxcb-devel)
    GPL2=/usr/share/doc/x264/COPYING GPL3=/usr/share/licenses/gcc/COPYING3
    # The encoder's own notice is at the top of its header.
    X264_COPYRIGHT=/tmp/x264-copyright
    sed '/\*\//q' /usr/include/x264.h > "$X264_COPYRIGHT"
    grep -q 'Copyright (C) .* x264 project' "$X264_COPYRIGHT" || die "x264.h does not start with its copyright notice"
    ORIGIN="dnf download --source <name>-<version>, or kojipkgs.fedoraproject.org"
    XVFB=/work/xvfb/xorg-server/redhat-linux-build/hw/vfb/Xvfb XVFB_COPYRIGHT=/work/xvfb/xorg-server/COPYING
else
    packages() { dpkg-query -W -f='package=${binary:Package} ${Version} (source ${source:Package} ${source:Version})\n' "$@"; }
    archive() { echo "archive_date=$ARCHIVE_DATE"; }
    installed=("$X264" libopus0 libyuv0 libpulse0 libxcb1 build-essential pkg-config libclang-dev esbuild libx264-dev libyuv-dev libopus-dev libpulse-dev libxcb1-dev)
    GPL2=/usr/share/common-licenses/GPL-2 GPL3=/usr/share/common-licenses/GPL-3 X264_COPYRIGHT=/usr/share/doc/$X264/copyright
    ORIGIN="apt-get source <source>=<version>, or snapshot.debian.org and snapshot.ubuntu.com"
    XVFB=/work/xvfb/xorg-server/debian/build/main/hw/vfb/Xvfb XVFB_COPYRIGHT=/work/xvfb/xorg-server/debian/copyright
fi
plain() { [[ -f "$1" && ! -L "$1" ]] || die "$1 is not a plain file"; }

S=/work/voxl-server-$VOXL_VERSION
plain /work/target/release/voxl
install -m 0755 /work/target/release/voxl "$T/$V/voxl"
install -m 0644 "$S/LICENSE" "$T/$V/LICENSE"
install -m 0644 "$S/web/inter-LICENSE.txt" "$T/$V/inter-font-LICENSE.txt"
install -m 0644 "$GPL2" "$T/$V/GPL-2"
install -m 0644 "$GPL3" "$T/$V/GPL-3"
install -m 0644 "$X264_COPYRIGHT" "$T/$V/x264-copyright"
python3 -I /release/crates.py /work/metadata.json /sources/viewer/vendor "$T/$V"
{
    echo "program=voxl"
    echo "release=$RELEASE"
    echo "distribution=$DISTRO"
    echo "version=$VOXL_VERSION"
    echo "tag=$VOXL_TAG"
    echo "tag_commit=$VOXL_TAG_COMMIT"
    echo "upstream_commit=$VOXL_UPSTREAM_COMMIT"
    echo "crate_sha256=$VOXL_CRATE_SHA256"
    echo "vendor_sha256=$VOXL_TREE_SHA256"
    echo "binary_sha256=$(sha256sum "$T/$V/voxl" | cut -d' ' -f1)"
    echo "container=$BASE"
    archive
    echo "rustc=$(rustc -V)"
    echo "cargo=$(cargo -V)"
    echo "profile=release, debug 0, strip symbols"
    packages "${installed[@]}"
} > "$T/$V/manifest"
cat > "$T/$V/SOURCES" <<EOT
voxl $VOXL_VERSION is under the MIT licence (LICENSE), and so on for each crate in it (crates.tsv, crates/).
It links the x264 encoder (GPL-2.0-or-later: x264-copyright, GPL-2), and some of its crates are under
Apache-2.0 only, which goes together with version 3 of the GPL and not with version 2. So this program as
built is distributed under the GPL, version 3 (GPL-3).

Its complete corresponding source, with the crates and the scripts that built it, is the file
voxl-source.tar.gz of the same release, and that of x264 the file x264-$DISTRO-source.tar.gz:
  $VOXL_REPO/releases/tag/$RELEASE
The libraries it links are the distribution's own packages; "manifest" names the version of each and
of its source package ($ORIGIN).
EOT

plain "$XVFB"
install -m 0755 "$XVFB" "$T/$X/Xvfb"
install -m 0644 /release/patches/xorg-server-xtest-scroll.patch "$T/$X/"
install -m 0644 "$XVFB_COPYRIGHT" "$T/$X/copyright"
{
    echo "program=Xvfb"
    echo "release=$RELEASE"
    echo "distribution=$DISTRO"
    echo "source_version=$XORG_VERSION"
    echo "source_sha256=$XORG_SOURCE_SHA256"
    echo "patch_sha256=$XVFB_PATCH_SHA256"
    echo "binary_sha256=$(sha256sum "$T/$X/Xvfb" | cut -d' ' -f1)"
    echo "container=$BASE"
    archive
    echo "compiler=$(gcc --version | head -n 1)"
} > "$T/$X/manifest"
cat > "$T/$X/SOURCES" <<EOT
Xvfb of $DISTRO's xorg-server $XORG_VERSION, with xorg-server-xtest-scroll.patch. Licences: copyright.
Its source, the patch and the scripts that built it are the file xvfb-$DISTRO-source.tar.gz of the same release:
  $VOXL_REPO/releases/tag/$RELEASE
EOT

pack "$V.tar.gz" "$T" "$V"
pack "$X.tar.gz" "$T" "$X"
install -m 0644 "$T/$V/manifest" "/out/$V.manifest"
install -m 0644 "$T/$X/manifest" "/out/$X.manifest"

# The sources, each with the scripts and the pins of this build.
mkdir -p "$T/src/xvfb-$DISTRO-source" "$T/src/voxl-source"
for d in "$T/src/xvfb-$DISTRO-source" "$T/src/voxl-source"; do cp -r /release "$d/release"; cp /pins.env "$d/release/pins.env"; done
cp -r /sources/xvfb/. "$T/src/xvfb-$DISTRO-source/"
pack "xvfb-$DISTRO-source.tar.gz" "$T/src" "xvfb-$DISTRO-source"
cp -r /sources/x264 "$T/src/x264-$DISTRO-source"
pack "x264-$DISTRO-source.tar.gz" "$T/src" "x264-$DISTRO-source"
if [[ "$DISTRO" == "$SOURCE_DISTRO" ]]; then
    cp -r /sources/viewer/. "$T/src/voxl-source/"
    pack voxl-source.tar.gz "$T/src" voxl-source
fi
