# Source of the Cove desktop viewer, v0.3.4-cove.0

The complete corresponding source of the voxl desktop viewer 0.3.4 as built into Cove images
for this pin (GPL-3.0 section 6(d): published from the same network place the images' SOURCES
notice names).

- voxl-server-0.3.4.crate: the source tarball as published (sha256 03609cf33ddac066a399ff9b5bfc24530578c6f2f8d5c22426e99dd9261aa20e, commit 176f8befef4c4420e7bc6df5f143886a0f023b8a
  of https://github.com/tembo/voxl), unpacked in source/. voxl is MIT-licensed
  (source/LICENSE); the program as built links the x264 encoder (GPL-2.0-or-later), so it is
  distributed under the GPL.
- patches/: Cove's patches to it (patch level 0).
- vendor/: every locked dependency (tree sha256 1439c7f334a2f2d286004b6e949898e8e4fd07e6da02058319c216c00225f723), each under its own licence.
- build/: the build recipe (provision-desktop-viewer.yml, the pin and the distro files).
  It builds offline from source/ and vendor/ with the image's Rust toolchain.
- MANIFEST: the pin and the sha256 of every file here.

The x264 source is the distribution's own: apt-get source <package>=<version>, named in
/usr/share/doc/cove-desktop/voxl-manifest on the image.
