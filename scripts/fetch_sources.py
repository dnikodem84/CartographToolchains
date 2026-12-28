#!/usr/bin/env python3
import hashlib
import json
import pathlib
import sys
import urllib.request


def sha256_of(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def find_version(recipe_path, version):
    recipe = json.loads(pathlib.Path(recipe_path).read_text())
    for entry in recipe["versions"]:
        if entry["version"] == version:
            return entry
    raise SystemExit(f"Version {version} not found in {recipe_path}.")


def fetch(source, destination_directory):
    file_name = source["url"].rsplit("/", 1)[1]
    destination = destination_directory / file_name
    if not destination.exists():
        print(f"Fetching {source['url']}", flush=True)
        request = urllib.request.Request(source["url"], headers={"User-Agent": "toolchain-build"})
        with urllib.request.urlopen(request) as response, open(destination, "wb") as handle:
            while True:
                block = response.read(1 << 20)
                if not block:
                    break
                handle.write(block)
    actual = sha256_of(destination)
    if actual != source["sha256"]:
        destination.unlink()
        raise SystemExit(f"SHA-256 mismatch for {file_name}. Expected {source['sha256']}, got {actual}.")
    print(f"Verified {file_name}", flush=True)


def main():
    if len(sys.argv) != 4:
        raise SystemExit("Usage: fetch_sources.py <versions.json> <version> <destination directory>")
    entry = find_version(sys.argv[1], sys.argv[2])
    destination_directory = pathlib.Path(sys.argv[3])
    destination_directory.mkdir(parents=True, exist_ok=True)
    for source in entry["sources"]:
        fetch(source, destination_directory)


if __name__ == "__main__":
    main()
