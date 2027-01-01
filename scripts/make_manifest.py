#!/usr/bin/env python3
import json
import pathlib
import re

REPOSITORY_ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST_FORMAT = 1


def version_key(version):
    return [int(part) for part in re.findall(r"\d+", version)]


PLATFORMS = ("darwin-arm64", "darwin-x64", "linux-x64", "linux-arm64", "win32-x64")


def recipe_needs(identifier, version):
    path = REPOSITORY_ROOT / "recipes" / identifier / "versions.json"
    if not path.exists():
        return None
    for entry in json.loads(path.read_text())["versions"]:
        if entry["version"] == version:
            return entry.get("needs")
    return None


def with_needs(entry, needs, files):
    if needs:
        entry["needs"] = needs
    entry["files"] = files
    return entry


def check_needs(entries):
    versions = {}
    for entry in entries:
        versions.setdefault(entry["id"], set()).add(entry["version"])
    for entry in entries:
        for need in entry.get("needs", []):
            label = f"{entry['id']} {entry['version']}: need {need.get('id')}"
            if need.get("id") not in versions:
                raise SystemExit(f"{label} not in manifest.")
            if "version" in need and need["version"] not in versions[need["id"]]:
                raise SystemExit(f"{label} {need['version']} not in manifest.")
            for platform in need.get("platforms", []):
                if platform not in PLATFORMS:
                    raise SystemExit(f"{label}: platform {platform} not known.")
            unknown = set(need) - {"id", "version", "platforms"}
            if unknown:
                raise SystemExit(f"{label}: field {sorted(unknown)[0]} not known.")


def collect_tools():
    latest = {}
    for path in sorted((REPOSITORY_ROOT / "published").glob("*.json")):
        record = json.loads(path.read_text())
        key = (record["id"], record["version"])
        if key not in latest or record["revision"] > latest[key]["revision"]:
            latest[key] = record
    tools = []
    for record in latest.values():
        tools.append(with_needs({
            "id": record["id"],
            "version": record["version"],
            "revision": record["revision"],
            "upstream": record["upstream"],
            "channel": record["channel"],
        }, recipe_needs(record["id"], record["version"]), record["files"]))
    for path in sorted((REPOSITORY_ROOT / "tools").glob("*.json")):
        definition = json.loads(path.read_text())
        for entry in definition["versions"]:
            tools.append(with_needs({
                "id": definition["id"],
                "version": entry["version"],
                "upstream": definition["upstream"],
                "channel": entry["channel"],
            }, entry.get("needs", definition.get("needs")), entry["files"]))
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
            sdks.append(with_needs(sdk, entry.get("needs", definition.get("needs")), entry["files"]))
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
    check_needs(content["tools"] + content["sdks"])
    destination = REPOSITORY_ROOT / "toolchains.json"
    manifest = {"format": MANIFEST_FORMAT, "serial": next_serial(destination, content)}
    manifest["tools"] = content["tools"]
    manifest["sdks"] = content["sdks"]
    destination.write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"Wrote {destination.name}: serial {manifest['serial']}, {len(manifest['tools'])} tools, {len(manifest['sdks'])} sdks")


if __name__ == "__main__":
    main()
