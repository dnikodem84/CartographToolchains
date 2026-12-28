#!/usr/bin/env python3
import argparse
import hashlib
import json
import pathlib

REPOSITORY_ROOT = pathlib.Path(__file__).resolve().parent.parent


def sha256_of(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def main():
    parser = argparse.ArgumentParser(description="Write published/<tag>.json for a set of built archives.")
    parser.add_argument("--recipe", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--channel", required=True, choices=["candidate", "stable"])
    parser.add_argument("--repository", required=True)
    parser.add_argument("--archives", required=True)
    arguments = parser.parse_args()

    recipe = json.loads((REPOSITORY_ROOT / "recipes" / arguments.recipe / "versions.json").read_text())
    entry = next(item for item in recipe["versions"] if item["version"] == arguments.version)
    tag = f"{recipe['id']}-{entry['version']}-{entry['revision']}"
    prefix = f"{recipe['id']}-{entry['version']}-"

    files = []
    for platform in recipe["platforms"]:
        archive = pathlib.Path(arguments.archives) / f"{prefix}{platform}.tar.gz"
        if not archive.exists():
            raise SystemExit(f"Archive {archive.name} not found.")
        files.append({
            "platform": platform,
            "url": f"https://github.com/{arguments.repository}/releases/download/{tag}/{archive.name}",
            "size": archive.stat().st_size,
            "sha256": sha256_of(archive),
            "strip": 1,
        })

    record = {
        "id": recipe["id"],
        "version": entry["version"],
        "revision": entry["revision"],
        "channel": arguments.channel,
        "upstream": entry["sources"][0]["url"],
        "sources": entry["sources"],
        "files": files,
    }
    destination = REPOSITORY_ROOT / "published" / f"{tag}.json"
    destination.parent.mkdir(exist_ok=True)
    destination.write_text(json.dumps(record, indent=2) + "\n")
    print(tag)


if __name__ == "__main__":
    main()
