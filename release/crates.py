"""crates.py <cargo metadata> <vendor folder> <out>: lists the crates in the viewer, with their licences.

Writes crates.tsv, and copies each crate's licence files to crates/<name>-<version>/.
"""

import json
import os
import shutil
import sys

metadata_file, vendor, out = sys.argv[1:]
with open(metadata_file, encoding="utf-8") as f:
    metadata = json.load(f)
used = {node["id"] for node in metadata["resolve"]["nodes"]}
names = ("LICENSE", "LICENCE", "COPYING", "NOTICE", "UNLICENSE", "COPYRIGHT")
packages = sorted((p for p in metadata["packages"] if p["id"] in used), key=lambda p: (p["name"], p["version"]))
with open(os.path.join(out, "crates.tsv"), "w", encoding="utf-8") as table:
    table.write("crate\tversion\tlicence\n")
    for p in packages:
        crate = p["name"] + "-" + p["version"]
        table.write(f"{p['name']}\t{p['version']}\t{p['license'] or 'see crates/' + crate}\n")
        source = os.path.join(vendor, crate)
        for name in sorted(os.listdir(source)) if os.path.isdir(source) else []:
            if name.upper().startswith(names) and os.path.isfile(os.path.join(source, name)):
                os.makedirs(os.path.join(out, "crates", crate), exist_ok=True)
                shutil.copyfile(os.path.join(source, name), os.path.join(out, "crates", crate, name))
print(f"crates: {len(packages)} listed")
