#!/usr/bin/env python3
"""Generate the update manifest for a signed direct-download Android APK."""

import argparse
import hashlib
import json
from pathlib import Path
from urllib.parse import quote


def manifest(apk: Path, version_code: int) -> dict:
    if version_code < 1:
        raise ValueError("version code must be positive")
    tag = f"v0.1.{version_code}"
    expected_name = f"rhythmo-{tag}-android-direct-production-signed.apk"
    if apk.name != expected_name:
        raise ValueError(f"expected a direct release APK named {expected_name}")

    digest = hashlib.sha256()
    size = 0
    with apk.open("rb") as package:
        for chunk in iter(lambda: package.read(1024 * 1024), b""):
            digest.update(chunk)
            size += len(chunk)
    if not size:
        raise ValueError("APK is empty")

    return {
        "versionCode": version_code,
        "versionName": tag[1:],
        "apkUrl": (
            "https://github.com/mhdolatabadi/rhythmo/releases/download/"
            f"{tag}/{quote(apk.name)}"
        ),
        "sha256": digest.hexdigest(),
        "sizeBytes": size,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("version_code", type=int)
    args = parser.parse_args()
    try:
        print(json.dumps(manifest(args.apk, args.version_code), indent=2))
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
