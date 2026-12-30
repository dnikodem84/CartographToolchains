#!/usr/bin/env python3
import argparse
import hashlib
import json
import os
import pathlib
import re
import urllib.request

REPOSITORY_ROOT = pathlib.Path(__file__).resolve().parent.parent
API_ROOT = "https://api.github.com"


def open_url(url):
    headers = {"User-Agent": "toolchain-build", "Accept": "application/vnd.github+json"}
    token = os.environ.get("GITHUB_TOKEN")
    if token and url.startswith(API_ROOT):
        headers["Authorization"] = f"Bearer {token}"
    return urllib.request.urlopen(urllib.request.Request(url, headers=headers))


def read_json(url):
    with open_url(url) as response:
        return json.load(response)


def measure(url):
    digest = hashlib.sha256()
    size = 0
    with open_url(url) as response:
        while True:
            block = response.read(1 << 20)
            if not block:
                break
            digest.update(block)
            size += len(block)
    return size, digest.hexdigest()


def version_key(version):
    return [int(part) for part in re.findall(r"\d+", version)]


def latest_github_release(tracking):
    release = read_json(f"{API_ROOT}/repos/{tracking['repository']}/releases/latest")
    match = re.match(tracking["version_pattern"], release["tag_name"])
    if not match:
        raise SystemExit(f"Tag {release['tag_name']} of {tracking['repository']} does not match version pattern.")
    urls = {}
    for platform, pattern in tracking["assets"].items():
        matches = [asset for asset in release["assets"] if re.match(pattern, asset["name"])]
        if len(matches) != 1:
            raise SystemExit(f"{tracking['repository']} {release['tag_name']}: {len(matches)} assets match {pattern}. Expected 1.")
        urls[platform] = matches[0]["browser_download_url"]
    return match.group(1), urls


def latest_github_tag_archive(tracking):
    tags = read_json(f"{API_ROOT}/repos/{tracking['repository']}/tags?per_page=100")
    candidates = []
    for tag in tags:
        match = re.match(tracking["version_pattern"], tag["name"])
        if match:
            candidates.append((version_key(match.group(1)), match.group(1), tag["name"]))
    if not candidates:
        raise SystemExit(f"No tag of {tracking['repository']} matches version pattern.")
    _, version, tag_name = max(candidates)
    url = f"https://github.com/{tracking['repository']}/archive/refs/tags/{tag_name}.tar.gz"
    return version, {platform: url for platform in tracking["platforms"]}


FINDERS = {
    "github-release": latest_github_release,
    "github-tag-archive": latest_github_tag_archive,
}


def update(path, channel):
    definition = json.loads(path.read_text())
    tracking = definition.get("tracking")
    if tracking is None:
        return False
    version, urls = FINDERS[tracking["type"]](tracking)
    if any(entry["version"] == version for entry in definition["versions"]):
        print(f"{definition['id']}: {version} already recorded")
        return False
    measured = {}
    files = []
    for platform, url in urls.items():
        if url not in measured:
            print(f"{definition['id']}: measuring {url}", flush=True)
            measured[url] = measure(url)
        size, sha256 = measured[url]
        strip = tracking["strip"]
        if isinstance(strip, dict):
            strip = strip[platform]
        files.append({"platform": platform, "url": url, "size": size, "sha256": sha256, "strip": strip})
    definition["versions"].insert(0, {"version": version, "channel": channel, "files": files})
    path.write_text(json.dumps(definition, indent=2) + "\n")
    print(f"{definition['id']}: recorded {version} on channel {channel}")
    return True


def main():
    parser = argparse.ArgumentParser(description="Record new upstream versions in sdks/*.json and tools/*.json.")
    parser.add_argument("--channel", default="stable", choices=["candidate", "stable"])
    parser.add_argument("identifiers", nargs="*")
    arguments = parser.parse_args()
    changed = False
    paths = sorted((REPOSITORY_ROOT / "sdks").glob("*.json")) + sorted((REPOSITORY_ROOT / "tools").glob("*.json"))
    for path in paths:
        if arguments.identifiers and path.stem not in arguments.identifiers:
            continue
        changed = update(path, arguments.channel) or changed
    print("changed" if changed else "unchanged")


if __name__ == "__main__":
    main()
