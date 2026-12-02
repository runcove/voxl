# Source of the Cove desktop viewer, v0.4.0-cove.0

The complete corresponding source of the voxl desktop viewer 0.4.0 as built into Cove images
for this pin (GPL-3.0 section 6(d): published from the same network place the images' SOURCES
notice names).

- voxl-server-0.4.0.crate: the source tarball as published (sha256 502c68e3cc30aef737b4066de023f783e4bb93a0862e72c05d023256bb29e267, commit 21f194f9e446e7073abd7bbd52e0b397c3800b42
  of https://github.com/tembo/voxl), unpacked in source/. voxl is MIT-licensed
  (source/LICENSE); the program as built links the x264 encoder (GPL-2.0-or-later), so it is
  distributed under the GPL.
- patches/: Cove's patches to it (patch level 0).
- vendor/: every locked dependency (tree sha256 8ec2cef967659e9eaab3a3e21e9d223738233b30b1c7f93ec23461a002a9f5e9), each under its own licence.
- build/: the build recipe (provision-desktop-viewer.yml, the pin and the distro files).
  It builds offline from source/ and vendor/ with the image's Rust toolchain.
- MANIFEST: the pin and the sha256 of every file here.

The x264 source is the distribution's own: apt-get source <package>=<version>, named in
/usr/share/doc/cove-desktop/voxl-manifest on the image.
