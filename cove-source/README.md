# Source of the desktop viewer in Cove's images, v0.4.1-cove.2

The complete corresponding source of the voxl desktop viewer 0.4.1 as built into Cove's images
(GPL-3.0 section 6(d): published at the network place the images' SOURCES notice names).

- voxl-server-0.4.1.crate: the source tarball as its authors published it (sha256 61d637f1b40dd4b6e14ec10f3d4e4f0c820cb49a3c7d9d0fcc38d1a0f3e70099,
  commit cafffbd912ccafda7e30ec36219761ce741b4c69 of https://github.com/tembo/voxl).
- source/: that tarball unpacked, to read; without the patches. The build unpacks its own copy.
- patches/: Cove's patches to it (9), and series, which names them in the order they are applied.
- vendor/: every locked dependency, each under its own licence (sha256 of the tree 8ec2cef967659e9eaab3a3e21e9d223738233b30b1c7f93ec23461a002a9f5e9,
  without each crate's .cargo-checksum.json, which cargo compares with Cargo.lock and with the crate's files).
- build/build-viewer.sh: the script that builds the program. Its head says what must be installed,
  what it checks and how it compiles. Cove's images are built with the same script.
- MANIFEST: the version, the checksums, and the sha256 of every file here.

To build it, on Linux, from this folder and without a download:

    build/build-viewer.sh . <an empty folder>

The program is then target/release/voxl in that folder.

voxl is MIT-licensed (source/LICENSE). The program as built links the x264 encoder
(GPL-2.0-or-later), so it is distributed under the GPL. The x264 source is the distribution's own:
apt-get source <package>=<version> on Debian and Ubuntu, and on Fedora the source rpm that
RPM Fusion free publishes for x264-libs. /usr/share/doc/cove-desktop/voxl-manifest on the image
names the package and its version, and the version of the Rust compiler.
