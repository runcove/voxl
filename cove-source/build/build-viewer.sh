#!/usr/bin/env bash
# build-viewer.sh: builds voxl, a desktop viewer for the browser, from the source folder it is
# published with. It downloads nothing and needs no root.
#
#   build-viewer.sh <source folder> <work folder>      the program is then <work folder>/target/release/voxl
#
# The two halves can also be run one by one, for instance to compile as another user:
#   build-viewer.sh prepare <source folder> <work folder>     check, unpack and patch, into
#                                                             <work folder>/voxl-server-<version>
#   build-viewer.sh compile <unpacked source> <work folder>   compile that, into <work folder>/target
#
# <source folder> holds
#   MANIFEST                      the lines version=, patch_level=, commit=, crate_sha256=, vendor_sha256=
#   voxl-server-<version>.crate   the authors' source, as they published it
#   patches/                      the patches, and `series`, which names them in their order
#   vendor/                       every dependency the source's Cargo.lock names
#
# What must be installed (Linux; the packages bring the libraries the program links):
#   Rust: cargo and rustc 1.88 or newer (the patched source's rust-version), from the stable channel of
#     rustup. Images that carry the program name the exact version it was compiled with in
#     /usr/share/doc/cove-desktop/voxl-manifest.
#   bash, git, tar, gzip, the GNU coreutils and findutils, and these packages:
#   Debian 13, Ubuntu 24.04, Ubuntu 26.04: build-essential pkg-config libclang-dev esbuild libx264-dev libyuv-dev libopus-dev libpulse-dev libxcb1-dev
#   Fedora 44: gcc gcc-c++ make pkgconf-pkg-config clang-devel esbuild libyuv-devel opus-devel pulseaudio-libs-devel libxcb-devel
#   Fedora 44, from RPM Fusion free: x264-devel
#
# What is checked: the tarball's sha256 and commit, and one sha256 over every file in vendor/ but
# each crate's .cargo-checksum.json, against MANIFEST. Those lists cargo checks itself: it refuses one
# that gives another checksum for the crate than the source's Cargo.lock, or for a file than the file
# has. It doesn't notice a file missing from a list, but the sha256 covers that file. The patches there must be exactly the ones `series` names; they go in in that order, each
# whole, with no other line around its changes than it expects and at the very lines it names.
#
# How it is compiled: the release profile without debug info and with the symbols stripped, the
# source's default features (sound through PulseAudio), and cargo's --frozen with an empty
# CARGO_HOME, so cargo fetches nothing. `unshare -rn` in front of this script takes the network
# away from the dependencies' own build scripts too. Cargo also reads a .cargo/config.toml in the
# folders above <work folder>.
set -euo pipefail
umask 022

die() { echo "build-viewer: $*" >&2; exit 1; }
usage="usage: build-viewer.sh [prepare | compile] <source folder> <work folder>"

prepare() {
  local src work version level commit crate tree got there names n=0 p out s
  src=$(cd "$1" && pwd -P)
  mkdir -p "$2"
  work=$(cd "$2" && pwd -P)
  pin() { sed -n "s/^$1=//p" "$src/MANIFEST" | head -n 1; }
  version=$(pin version) level=$(pin patch_level) commit=$(pin commit) crate=$(pin crate_sha256) tree=$(pin vendor_sha256)
  [ -n "$version" ] && [ -n "$level" ] && [ -n "$commit" ] && [ -n "$crate" ] && [ -n "$tree" ] \
    || die "$src/MANIFEST lacks one of version, patch_level, commit, crate_sha256, vendor_sha256"
  s="$work/voxl-server-$version"
  [ ! -e "$s" ] || die "$s is there already"

  echo "$crate  $src/voxl-server-$version.crate" | sha256sum -c --quiet - || die "the source tarball's sha256 is not $crate"
  got=$(cd "$src/vendor" && find . -type f ! -name .cargo-checksum.json -print0 | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum | cut -d' ' -f1)
  [ "$got" = "$tree" ] || die "the sha256 of vendor/ is $got, not $tree"
  tar xzf "$src/voxl-server-$version.crate" -C "$work" --no-same-owner
  grep -q "\"sha1\": \"$commit\"" "$s/.cargo_vcs_info.json" || die "the tarball is not from commit $commit"

  names=$(if [ -e "$src/patches/series" ]; then cat "$src/patches/series"; fi)
  there=$(find "$src/patches" -mindepth 1 ! -path "$src/patches/series" -printf '%P\n' | LC_ALL=C sort)
  [ "$there" = "$(LC_ALL=C sort <<<"$names")" ] \
    || die "$(printf 'the patches there are not the ones series names\nthere:\n%s\nnamed:\n%s' "$there" "$names")"
  for p in $names; do
    # No repository above the source and no git setting of the person who builds has a say.
    out=$(cd "$s" && env -u GIT_DIR -u GIT_WORK_TREE LC_ALL=C GIT_CEILING_DIRECTORIES="$work" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
      git apply -v -p1 "$src/patches/$p" 2>&1) || die "$out"$'\n'"the patch $p does not apply to voxl $version"
    # git allows no fuzz, but takes lines that moved and says so only here.
    case $out in *"(offset "*) die "$out"$'\n'"the patch $p fits voxl $version only at other lines" ;; esac
    n=$((n + 1))
  done
  if [ "$level" = 0 ]; then [ "$n" -eq 0 ]; else [ "$n" -gt 0 ]; fi || die "the patch level is $level, but there are $n patches"

  mkdir -p "$s/.cargo"
  printf '[source.crates-io]\nreplace-with = "vendored"\n[source.vendored]\ndirectory = "%s"\n' "$src/vendor" > "$s/.cargo/config.toml"
  echo "prepared $s with $n patches"
}

# Replaces this process, so that cargo is the one that ends.
compile() {
  local work
  work=$(cd "$2" && pwd -P)
  mkdir -p "$work/build-home" "$work/target"
  [ -z "$(ls -A "$work/build-home")" ] || die "$work/build-home is not empty"
  cd "$1"
  export CARGO_HOME="$work/build-home" CARGO_TARGET_DIR="$work/target"
  export CARGO_PROFILE_RELEASE_DEBUG=0 CARGO_PROFILE_RELEASE_STRIP=symbols
  exec cargo build --release --frozen --bin voxl
}

case ${1:-} in
  prepare | compile) [ $# -eq 3 ] || die "$usage"; "$@" ;;
  *)
    [ $# -eq 2 ] || die "$usage"
    prepare "$1" "$2"
    # MANIFEST has been read and checked by now.
    compile "$2/voxl-server-$(sed -n 's/^version=//p' "$1/MANIFEST" | head -n 1)" "$2"
    ;;
esac
