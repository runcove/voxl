# shellcheck shell=bash
# lib.sh: reads the pins and refuses any of the wrong shape. Sourced by the other scripts.
set -Eeuo pipefail
export LC_ALL=C
trap 'echo "${0##*/}: a command failed at line $LINENO (exit $?)" >&2' ERR
die() { echo "${0##*/}: $*" >&2; exit 1; }

DISTROS=(ubuntu-26.04 debian-13)
# The viewer's source is the same for every distribution; the build of this one packs it.
# shellcheck disable=SC2034 # read by pack.sh
SOURCE_DISTRO=ubuntu-26.04

read_pins() { # <file>
    local n v
    if grep -vE '^(#.*|[A-Z][A-Z0-9_]*=[A-Za-z0-9._+~:/@-]+)?$' "$1" >&2; then die "$1 has a line that is no pin"; fi
    # shellcheck source=pins.env
    . "$1"
    # shellcheck disable=SC2013 # names, one word each
    for n in $(sed -n 's/^\([A-Z0-9_]*_SHA256\)=.*/\1/p' "$1"); do
        [[ "${!n}" =~ ^[0-9a-f]{64}$ ]] || die "$n is not 64 lowercase hex digits"
    done
    for n in VOXL_TAG_COMMIT VOXL_UPSTREAM_COMMIT; do
        [[ "${!n}" =~ ^[0-9a-f]{40}$ ]] || die "$n is not a full commit id"
    done
    for n in UBUNTU_2604_BASE DEBIAN_13_BASE; do
        [[ "${!n}" =~ @sha256:[0-9a-f]{64}$ ]] || die "$n does not name its container by digest"
    done
    v="${VOXL_VERSION//./\\.}"
    [[ "$VOXL_TAG" =~ ^v$v-cove\.[0-9]+$ ]] || die "the tag $VOXL_TAG is not v$VOXL_VERSION-cove.<number>"
    [[ "$RELEASE_BUILD" =~ ^[1-9][0-9]*$ ]] || die "RELEASE_BUILD is not a number above 0"
    [[ "$ARCHIVE_DATE" =~ ^[0-9]{8}T[0-9]{6}Z$ ]] || die "ARCHIVE_DATE has the wrong shape"
    # shellcheck disable=SC2034 # read by the scripts that source this
    RELEASE="$VOXL_TAG-build.$RELEASE_BUILD"
}

pick_distro() { # <distro>: sets DISTRO, BASE, XORG_VERSION, XORG_DSC_SHA256 and X264
    DISTRO=$1
    # shellcheck disable=SC2034 # read by the scripts that source this
    case $DISTRO in
        ubuntu-26.04) BASE=$UBUNTU_2604_BASE XORG_VERSION=$UBUNTU_2604_XORG_VERSION XORG_DSC_SHA256=$UBUNTU_2604_XORG_DSC_SHA256 X264=libx264-165 ;;
        debian-13) BASE=$DEBIAN_13_BASE XORG_VERSION=$DEBIAN_13_XORG_VERSION XORG_DSC_SHA256=$DEBIAN_13_XORG_DSC_SHA256 X264=libx264-164 ;;
        *) die "unknown distribution '$DISTRO' (known: ${DISTROS[*]})" ;;
    esac
}
