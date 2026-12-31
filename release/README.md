# Ready-made viewer and screen server

A release of this repository holds, for Ubuntu 26.04 and 24.04, Debian 13 and 12, and Fedora 44, each for x86-64
(`<type>` is `amd64`) and for 64-bit ARM (`arm64`):

| File                            | What it is                                                                            |
| ------------------------------- | ------------------------------------------------------------------------------------- |
| `voxl-<distro>-<type>.tar.gz`   | the viewer, its licences, the list of its crates and a manifest                       |
| `xvfb-<distro>-<type>.tar.gz`   | the distribution's Xvfb with smooth scrolling and private screen memory               |
| `*.manifest`                    | what each was built from; `source_version` is the exact X server source               |
| `voxl-source.tar.gz`            | complete source of the viewer: crate, patches, every crate it needs, these scripts    |
| `xvfb-<distro>-source.tar.gz`   | complete source of that Xvfb: the distribution's source package, patch, these scripts |
| `x264-<distro>-source.tar.gz`   | source of the x264 encoder that the viewer links: the source package it is built from |
| `SHA256SUMS`, `*.sigstore.json` | checksums of all files, and their keyless signature (cosign)                          |

Use an Xvfb only where the distribution's own `xvfb` package has the same source version.
The viewer as built links x264, so it is distributed under the GPL, version 3. Fedora has no x264: there the viewer
needs `x264-libs` of [RPM Fusion](https://rpmfusion.org) (free), and the source is that of RPM Fusion's package.

## Check a download

Download `SHA256SUMS` and `SHA256SUMS.sigstore.json` beside the files you need, then, with
[cosign](https://github.com/sigstore/cosign):

    cosign verify-blob --bundle SHA256SUMS.sigstore.json \
        --certificate-oidc-issuer https://token.actions.githubusercontent.com \
        --certificate-identity https://github.com/runcove/voxl/.github/workflows/release-publish.yml@refs/heads/main \
        SHA256SUMS
    sha256sum --check --ignore-missing SHA256SUMS

The first command shows that this repository's `main` made the list, the second that your files are the ones on it.

## Build it

    release/build.sh ubuntu-26.04 /tmp/work /tmp/out

needs podman, and builds for the processor type of the machine it runs on. It fetches the sources and checks them
against `pins.env`, compiles without a network, packs, and tests in clean containers. The workflows run the same script.

## A new release

Change `pins.env`, and nothing else: another tag of the viewer with its commit and checksums (and `RELEASE_BUILD=1`), or
another X server version, compiler or archive date (and `RELEASE_BUILD` one higher). A push to `main` publishes
it when the repository variable `PUBLISH_RELEASE` is `yes`.
