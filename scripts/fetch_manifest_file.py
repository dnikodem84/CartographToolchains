#!/usr/bin/env python3
import argparse
import hashlib
import json
import pathlib
import tarfile
import urllib.request

REPOSITORY_ROOT = pathlib.Path(__file__).resolve().parent.parent


def main():
    parser = argparse.ArgumentParser(description="Download, verify and unpack one tool from toolchains.json.")
    parser.add_argument("identifier")
    parser.add_argument("platform")
    parser.add_argument("destination")
    arguments = parser.parse_args()

    manifest = json.loads((REPOSITORY_ROOT / "toolchains.json").read_text())
    tools = [tool for tool in manifest["tools"] if tool["id"] == arguments.identifier]
    if not tools:
        raise SystemExit(f"{arguments.identifier} not found in toolchains.json.")
    files = [item for item in tools[0]["files"] if item["platform"] == arguments.platform]
    if not files:
        raise SystemExit(f"{arguments.identifier} {tools[0]['version']} has no file for {arguments.platform}.")
    entry = files[0]

    destination = pathlib.Path(arguments.destination)
    destination.mkdir(parents=True, exist_ok=True)
    archive = destination / entry["url"].rsplit("/", 1)[1]
    request = urllib.request.Request(entry["url"], headers={"User-Agent": "toolchain-build"})
    digest = hashlib.sha256()
    with urllib.request.urlopen(request) as response, open(archive, "wb") as handle:
        while True:
            block = response.read(1 << 20)
            if not block:
                break
            digest.update(block)
            handle.write(block)
    if digest.hexdigest() != entry["sha256"]:
        raise SystemExit(f"SHA-256 mismatch for {archive.name}.")
    with tarfile.open(archive) as bundle:
        top_folder = bundle.getnames()[0].split("/", 1)[0]
        bundle.extractall(destination)
    archive.unlink()
    print(destination / top_folder / "bin")


if __name__ == "__main__":
    main()
