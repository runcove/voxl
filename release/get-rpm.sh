#!/bin/bash
# get-rpm.sh <fingerprint> <sha256> <url>: in a Fedora container, fetches a package into the current folder. Refuses it
# unless it has that checksum and a good signature by the key with that full fingerprint, Fedora's or RPM Fusion's.
# RPM Fusion's key comes from Fedora's own package distribution-gpg-keys.
set -euo pipefail
export LC_ALL=C
fingerprint=${1,,} sha256=$2 url=$3
file=${url##*/}
curl -fsSL --retry 8 --proto =https --proto-redir =https -o "$file" "$url"
echo "$sha256  $file" | sha256sum -c -
keys="$(mktemp -d)"
rpmkeys --dbpath "$keys" --import /etc/pki/rpm-gpg/RPM-GPG-KEY-fedora-44-primary /usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-free-fedora-44
# Fails for a package that is damaged or signed by none of these keys; one that is not signed at all has no such line.
said="$(rpmkeys --dbpath "$keys" -Kv "$file")" || { echo "$said" >&2; exit 1; }
grep -qE "^ *Header OpenPGP .* signature, key fingerprint: $fingerprint: OK$" <<< "$said" || { echo "$file is not signed by $fingerprint: $said" >&2; exit 1; }
rm -r "$keys"
echo "$file: signed by $fingerprint"
