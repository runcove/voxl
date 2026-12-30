#!/bin/bash
# fetch.sh <distro>: in the build container, the only step of a build with a network. Puts the sources of
# both programs into /sources and refuses each that does not match its pin. Nothing is compiled here.
. "$(dirname "$0")/lib.sh"
read_pins /pins.env
pick_distro "$1"
cd /sources

# The tag's commit: git checks what it receives against the commit's id.
git init -q /tmp/voxl
/release/again.sh git -C /tmp/voxl fetch -q --depth 1 "$VOXL_REPO" "$VOXL_TAG_COMMIT"
[[ "$(git -C /tmp/voxl rev-parse FETCH_HEAD)" == "$VOXL_TAG_COMMIT" ]] || die "the server sent another commit"
[[ "$(/release/again.sh git ls-remote "$VOXL_REPO" "refs/tags/$VOXL_TAG" "refs/tags/$VOXL_TAG^{}" | tail -n 1 | cut -f1)" == "$VOXL_TAG_COMMIT" ]] \
    || die "the tag $VOXL_TAG does not point at $VOXL_TAG_COMMIT"
mkdir viewer
git -C /tmp/voxl archive FETCH_HEAD:cove-source | tar -x --no-same-owner -C viewer
echo "$VOXL_CRATE_SHA256  viewer/voxl-server-$VOXL_VERSION.crate" | sha256sum -c -
got="$(cd viewer/vendor && find . -type f ! -name .cargo-checksum.json -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -d' ' -f1)"
[[ "$got" == "$VOXL_TREE_SHA256" ]] || die "the crates the viewer depends on have sha256 $got, not the pinned $VOXL_TREE_SHA256"
echo "viewer: $(find viewer/vendor -mindepth 1 -maxdepth 1 | wc -l) crates, sha256 $got"

# What is compiled is the published crate, not the copy unpacked beside it; the two must agree.
tar -xzf "viewer/voxl-server-$VOXL_VERSION.crate" --no-same-owner
grep -q "\"sha1\": \"$VOXL_UPSTREAM_COMMIT\"" "voxl-server-$VOXL_VERSION/.cargo_vcs_info.json" || die "the crate is not from commit $VOXL_UPSTREAM_COMMIT"
diff -r "voxl-server-$VOXL_VERSION" viewer/source || die "source/ in the tag is not the published crate"
rm -r "voxl-server-$VOXL_VERSION"
shopt -s nullglob
patches=(viewer/patches/*.patch)
if [[ "${VOXL_TAG##*.}" == 0 ]]; then
    [[ ${#patches[@]} == 0 ]] || die "$VOXL_TAG should have no patches, and has ${#patches[@]}"
else
    [[ ${#patches[@]} != 0 ]] || die "$VOXL_TAG should have patches, and has none"
fi

# Fedora: each source package is one file, with a signature of its own. That of the encoder must be the one that
# the installed library was built from.
if [[ "$FAMILY" == fedora ]]; then
    echo "$XVFB_PATCH_SHA256  /release/patches/xorg-server-xtest-scroll.patch" | sha256sum -c -
    mkdir xvfb x264
    (cd xvfb && /release/get-rpm.sh "$XORG_KEY" "$XORG_SOURCE_SHA256" "$XORG_URL/src/xorg-x11-server-$XORG_VERSION.src.rpm")
    x264=x264-$X264_VERSION.src.rpm
    for p in x264-libs x264-devel; do
        [[ "$(rpm -q --qf '%{SOURCERPM}' "$p")" == "$x264" ]] || die "$p is not built from $x264"
    done
    (cd x264 && /release/get-rpm.sh "$X264_KEY" "$X264_SOURCE_SHA256" "$X264_TREE/source/SRPMS/x/$x264")
    echo "x264: $x264"
    chmod -R go+rX,go-w /sources
    exit 0
fi

# apt checks the archive's signature, this script the .dsc, dpkg-source every other file against the .dsc.
echo "$XVFB_PATCH_SHA256  /release/patches/xorg-server-xtest-scroll.patch" | sha256sum -c -
mkdir xvfb
(cd xvfb && /release/again.sh apt-get -q -o APT::Sandbox::User=root source --download-only "xorg-server=$XORG_VERSION" > /dev/null)
dsc=(xvfb/xorg-server_*.dsc)
[[ ${#dsc[@]} == 1 ]] || die "not exactly one xorg-server .dsc for $XORG_VERSION"
echo "$XORG_SOURCE_SHA256  ${dsc[0]}" | sha256sum -c -
# The encoder the viewer links: the source package that the installed library was built from.
mkdir x264
x264="$(dpkg-query -W -f='${source:Package}=${source:Version}' "$X264")"
(cd x264 && /release/again.sh apt-get -q -o APT::Sandbox::User=root source --download-only "$x264" > /dev/null)
dsc=(x264/x264_*.dsc)
[[ ${#dsc[@]} == 1 ]] || die "not exactly one x264 .dsc for $x264"
grep -qxF "Version: ${x264#*=}" "${dsc[0]}" || die "${dsc[0]} is not of version ${x264#*=}"
echo "x264: $x264"
chmod -R go+rX,go-w /sources
