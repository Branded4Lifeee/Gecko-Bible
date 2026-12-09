"""Writes what a published release carries besides the APK.

    python3 tool/release_info.py v0.14.0 <out-dir>

<out-dir> already holds branded-4-life.apk. Adds update.json, which installed apps
read to learn of a newer version and to check their download, and notes.md,
the text of the release page. Fails if the tag, pubspec.yaml and CHANGELOG.md
do not agree.
"""
import hashlib
import json
import re
import sys
from pathlib import Path

REPOSITORY = "https://github.com/GhostKrampus/Gecko-Bible"


def main(tag, folder):
    root = Path(__file__).resolve().parent.parent
    version, build = re.search(
        r"(?m)^version: ([\d.]+)\+(\d+)$",
        (root / "pubspec.yaml").read_text(encoding="utf-8")).groups()
    if tag != f"v{version}":
        sys.exit(f"Tag {tag} does not match version {version} in pubspec.yaml")
    changelog = (root / "CHANGELOG.md").read_text(encoding="utf-8")
    newest = re.search(r"(?ms)^## (\S+)[^\n]*\n(.*?)(?=^## |\Z)", changelog)
    if not newest or newest[1] != version or not newest[2].strip():
        sys.exit(f"CHANGELOG.md must start with the changes in {version}")

    out = Path(folder)
    apk = (out / "branded-4-life.apk").read_bytes()
    (out / "update.json").write_text(json.dumps({
        "version": version,
        "build": int(build),
        "apk": f"{REPOSITORY}/releases/download/{tag}/branded-4-life.apk",
        "size": len(apk),
        "sha256": hashlib.sha256(apk).hexdigest(),
        "changelog": changelog,
    }, ensure_ascii=False), encoding="utf-8")
    (out / "notes.md").write_text(
        f"{newest[2].strip()}\n\n"
        "**To install:** download `branded-4-life.apk` below on an Android phone "
        "and open it. Installing over an earlier published version keeps your "
        "notes.\n\n"
        f"[Full changelog]({REPOSITORY}/blob/{tag}/CHANGELOG.md)\n",
        encoding="utf-8")


if __name__ == "__main__":
    main(*sys.argv[1:])
