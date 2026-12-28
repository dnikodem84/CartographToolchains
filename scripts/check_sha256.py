#!/usr/bin/env python3
import hashlib
import sys


def main():
    if len(sys.argv) != 3:
        raise SystemExit("Usage: check_sha256.py <file> <expected sha256>")
    digest = hashlib.sha256()
    with open(sys.argv[1], "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    actual = digest.hexdigest()
    if actual != sys.argv[2]:
        raise SystemExit(f"SHA-256 mismatch for {sys.argv[1]}. Expected {sys.argv[2]}, got {actual}.")
    print(f"Verified {sys.argv[1]}")


if __name__ == "__main__":
    main()
