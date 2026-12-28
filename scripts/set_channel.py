#!/usr/bin/env python3
import argparse
import json
import pathlib

REPOSITORY_ROOT = pathlib.Path(__file__).resolve().parent.parent


def main():
    parser = argparse.ArgumentParser(description="Set the channel of one tool or SDK version.")
    parser.add_argument("identifier")
    parser.add_argument("version")
    parser.add_argument("channel", choices=["candidate", "stable"])
    arguments = parser.parse_args()

    changed = 0
    for path in sorted((REPOSITORY_ROOT / "published").glob("*.json")):
        record = json.loads(path.read_text())
        if record["id"] == arguments.identifier and record["version"] == arguments.version:
            record["channel"] = arguments.channel
            path.write_text(json.dumps(record, indent=2) + "\n")
            changed += 1
    sdk_path = REPOSITORY_ROOT / "sdks" / f"{arguments.identifier}.json"
    if sdk_path.exists():
        definition = json.loads(sdk_path.read_text())
        for entry in definition["versions"]:
            if entry["version"] == arguments.version:
                entry["channel"] = arguments.channel
                changed += 1
        sdk_path.write_text(json.dumps(definition, indent=2) + "\n")
    if changed == 0:
        raise SystemExit(f"{arguments.identifier} {arguments.version} not found.")
    print(f"{arguments.identifier} {arguments.version}: channel {arguments.channel}")


if __name__ == "__main__":
    main()
