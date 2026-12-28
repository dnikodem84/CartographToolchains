#!/usr/bin/env python3
import argparse
import hashlib
import json
import pathlib

REPOSITORY_ROOT = pathlib.Path(__file__).resolve().parent.parent
PLATFORMS = ["darwin-arm64", "darwin-x64", "linux-x64", "linux-arm64", "win32-x64"]


def sha256_of(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def main():
    parser = argparse.ArgumentParser(description="Record an SDK archive built by this repository in sdks/<file>.json.")
    parser.add_argument("--file", required=True)
    parser.add_argument("--identifier", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--channel", required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--url", required=True)
    parser.add_argument("--archive", required=True)
    arguments = parser.parse_args()

    archive = pathlib.Path(arguments.archive)
    size = archive.stat().st_size
    sha256 = sha256_of(archive)
    path = REPOSITORY_ROOT / "sdks" / f"{arguments.file}.json"
    definition = json.loads(path.read_text()) if path.exists() else {"id": arguments.identifier, "versions": []}
    definition["versions"] = [entry for entry in definition["versions"] if entry["version"] != arguments.version]
    definition["versions"].insert(0, {
        "version": arguments.version,
        "channel": arguments.channel,
        "source": arguments.source,
        "files": [{"platform": platform, "url": arguments.url, "size": size, "sha256": sha256, "strip": 1} for platform in PLATFORMS],
    })
    path.write_text(json.dumps(definition, indent=2) + "\n")
    print(f"{arguments.identifier} {arguments.version}: recorded on channel {arguments.channel}")


if __name__ == "__main__":
    main()
