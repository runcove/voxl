# shellcheck shell=bash
# lib.sh: reads the pins and refuses any of the wrong shape. Sourced by the other scripts.
set -Eeuo pipefail
export LC_ALL=C
trap 'echo "${0##*/}: a command failed at line $LINENO (exit $?)" >&2' ERR
die() { echo "${0##*/}: $*" >&2; exit 1; }

# The processor type: that of this machine. Nothing is built for another one.
case "$(uname -m)" in x86_64) ARCH=amd64 ;; aarch64) ARCH=arm64 ;; *) die "no release for the processor type $(uname -m)" ;; esac
# shellcheck disable=SC2034 # read by collect.sh
ARCHES=(amd64 arm64)
DISTROS=(ubuntu-26.04 ubuntu-24.04 debian-13 debian-12 fedora-44)
# The viewer's source is the same for every distribution; the build of this one packs it.
# shellcheck disable=SC2034 # read by pack.sh
SOURCE_DISTRO=ubuntu-26.04

part_sum() { # <folder>: one checksum for all files in it, names included
    (cd "$1" && sha256sum -- *) | sha256sum | cut -d' ' -f1
}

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
    for n in FEDORA_44_KEY FEDORA_44_X264_KEY; do
        [[ "${!n}" =~ ^[0-9A-F]{40}$ ]] || die "$n is not a full fingerprint"
    done
    for n in UBUNTU_2604_BASE UBUNTU_2404_BASE DEBIAN_13_BASE DEBIAN_12_BASE FEDORA_44_BASE ARM64_DEBIAN_13_BASE; do
        [[ "${!n}" =~ @sha256:[0-9a-f]{64}$ ]] || die "$n does not name its container by digest"
    done
    if [[ "$ARCH" == arm64 ]]; then for n in "${!ARM64_@}"; do declare -g "${n#ARM64_}=${!n}"; done; fi
    v="${VOXL_VERSION//./\\.}"
    [[ "$VOXL_TAG" =~ ^v$v-cove\.[0-9]+$ ]] || die "the tag $VOXL_TAG is not v$VOXL_VERSION-cove.<number>"
    [[ "$RELEASE_BUILD" =~ ^[1-9][0-9]*$ ]] || die "RELEASE_BUILD is not a number above 0"
    [[ "$ARCHIVE_DATE" =~ ^[0-9]{8}T[0-9]{6}Z$ ]] || die "ARCHIVE_DATE has the wrong shape"
    # shellcheck disable=SC2034 # read by the scripts that source this
    RELEASE="$VOXL_TAG-build.$RELEASE_BUILD"
}

pick_distro() { # <distro>: sets DISTRO, FAMILY, BASE, XORG_VERSION, XORG_SOURCE_SHA256 and X264; CONTAINERFILE and its ARGS
    DISTRO=$1 FAMILY=debian CONTAINERFILE=Containerfile
    ARGS=(BASE ARCHIVE_DATE X264 XORG_VERSION RUST_DATE RUST_VERSION RUSTC_SHA256 CARGO_SHA256 RUST_STD_SHA256)
    # shellcheck disable=SC2034 # read by the scripts that source this
    case $DISTRO in
        ubuntu-26.04) BASE=$UBUNTU_2604_BASE XORG_VERSION=$UBUNTU_2604_XORG_VERSION XORG_SOURCE_SHA256=$UBUNTU_2604_XORG_DSC_SHA256 X264=libx264-165 ;;
        ubuntu-24.04) BASE=$UBUNTU_2404_BASE XORG_VERSION=$UBUNTU_2404_XORG_VERSION XORG_SOURCE_SHA256=$UBUNTU_2404_XORG_DSC_SHA256 X264=libx264-164 ;;
        debian-13) BASE=$DEBIAN_13_BASE XORG_VERSION=$DEBIAN_13_XORG_VERSION XORG_SOURCE_SHA256=$DEBIAN_13_XORG_DSC_SHA256 X264=libx264-164 ;;
        debian-12) BASE=$DEBIAN_12_BASE XORG_VERSION=$DEBIAN_12_XORG_VERSION XORG_SOURCE_SHA256=$DEBIAN_12_XORG_DSC_SHA256 X264=libx264-164 ;;
        fedora-44)
            FAMILY=fedora CONTAINERFILE=Containerfile.fedora
            BASE=$FEDORA_44_BASE TREE=$FEDORA_44_TREE TREE_SHA256=$FEDORA_44_TREE_SHA256
            XORG_VERSION=$FEDORA_44_XORG_VERSION XORG_SOURCE_SHA256=$FEDORA_44_XORG_SOURCE_SHA256 XORG_KEY=$FEDORA_44_KEY
            XVFB_SHA256=$FEDORA_44_XVFB_SHA256 XVFB_COMMON_SHA256=$FEDORA_44_XVFB_COMMON_SHA256
            local end=${XORG_KEY: -8}
            # The signed packages are in a folder named after the end of the key's fingerprint.
            XORG_URL=https://kojipkgs.fedoraproject.org/packages/xorg-x11-server/${XORG_VERSION%-*}/${XORG_VERSION##*-}/data/signed/${end,,}
            X264=x264-libs X264_TREE=$FEDORA_44_X264_TREE X264_VERSION=$FEDORA_44_X264_VERSION X264_KEY=$FEDORA_44_X264_KEY
            X264_SHA256=$FEDORA_44_X264_SHA256 X264_DEVEL_SHA256=$FEDORA_44_X264_DEVEL_SHA256 X264_SOURCE_SHA256=$FEDORA_44_X264_SOURCE_SHA256
            ARGS=(BASE TREE TREE_SHA256 XORG_URL XORG_VERSION XORG_KEY XORG_SOURCE_SHA256 XVFB_SHA256 XVFB_COMMON_SHA256
                X264_TREE X264_VERSION X264_KEY X264_SHA256 X264_DEVEL_SHA256 RUST_DATE RUST_VERSION RUSTC_SHA256 CARGO_SHA256 RUST_STD_SHA256)
            ;;
        *) die "unknown distribution '$DISTRO' (known: ${DISTROS[*]})" ;;
    esac
}
