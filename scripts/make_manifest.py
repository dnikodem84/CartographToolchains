#!/usr/bin/env python3
import json
import pathlib
import re

REPOSITORY_ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST_FORMAT = 1


def version_key(version):
    return [int(part) for part in re.findall(r"\d+", version)]


def collect_tools():
    latest = {}
    for path in sorted((REPOSITORY_ROOT / "published").glob("*.json")):
        record = json.loads(path.read_text())
        key = (record["id"], record["version"])
        if key not in latest or record["revision"] > latest[key]["revision"]:
            latest[key] = record
    tools = []
    for record in latest.values():
        tools.append({
            "id": record["id"],
            "version": record["version"],
            "revision": record["revision"],
            "upstream": record["upstream"],
            "channel": record["channel"],
            "files": record["files"],
        })
    for path in sorted((REPOSITORY_ROOT / "tools").glob("*.json")):
        definition = json.loads(path.read_text())
        for entry in definition["versions"]:
            tools.append({
                "id": definition["id"],
                "version": entry["version"],
                "upstream": definition["upstream"],
                "channel": entry["channel"],
                "files": entry["files"],
            })
    tools.sort(key=lambda tool: (tool["id"], [-part for part in version_key(tool["version"])]))
    return tools


def collect_sdks():
    sdks = []
    for path in sorted((REPOSITORY_ROOT / "sdks").glob("*.json")):
        definition = json.loads(path.read_text())
        versions = sorted(definition["versions"], key=lambda entry: version_key(entry["version"]), reverse=True)
        for entry in versions:
            sdk = {"id": definition["id"], "version": entry["version"], "channel": entry["channel"]}
            if "source" in entry:
                sdk["source"] = entry["source"]
            sdk["files"] = entry["files"]
            sdks.append(sdk)
    return sdks


def next_serial(destination, content):
    if not destination.exists():
        return 1
    previous = json.loads(destination.read_text())
    serial = previous.pop("serial", None)
    if serial is None:
        return 1
    if previous == content:
        return serial
    return serial + 1


def main():
    content = {"format": MANIFEST_FORMAT, "tools": collect_tools(), "sdks": collect_sdks()}
    destination = REPOSITORY_ROOT / "toolchains.json"
    manifest = {"format": MANIFEST_FORMAT, "serial": next_serial(destination, content)}
    manifest["tools"] = content["tools"]
    manifest["sdks"] = content["sdks"]
    destination.write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"Wrote {destination.name}: serial {manifest['serial']}, {len(manifest['tools'])} tools, {len(manifest['sdks'])} sdks")


if __name__ == "__main__":
    main()
