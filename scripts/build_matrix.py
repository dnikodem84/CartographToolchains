#!/usr/bin/env python3
import json
import pathlib
import sys

REPOSITORY_ROOT = pathlib.Path(__file__).resolve().parent.parent

RUNNERS = {
    "darwin-arm64": {"runner": "macos-15"},
    "darwin-x64": {"runner": "macos-15-intel"},
    "linux-x64": {
        "runner": "ubuntu-24.04",
        "container": "quay.io/pypa/manylinux_2_28_x86_64@sha256:277f0f39fe27975b3e40beaab66f459089f574bd0429b84baa319052a9fada8a",
    },
    "linux-arm64": {
        "runner": "ubuntu-24.04-arm",
        "container": "quay.io/pypa/manylinux_2_28_aarch64@sha256:26d6f1dc5123defd732bff3c3684b6b641176f73f1fedd14bf232193169de671",
    },
    "win32-x64": {"runner": "windows-2025"},
}


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: build_matrix.py <recipe>")
    recipe = json.loads((REPOSITORY_ROOT / "recipes" / sys.argv[1] / "versions.json").read_text())
    include = [{"platform": platform, **RUNNERS[platform]} for platform in recipe["platforms"]]
    print(json.dumps({"include": include}))


if __name__ == "__main__":
    main()
