"""Uploads the cyber cars' baked texture maps to Roblox and records their ids.

  python tools/upload_textures.py --user-id 123456 [--dry-run]

Reads art/texture-ids.json and uploads every map whose id is still empty, from
exports/cars/<Car>/textures/<key>.png (made by art/build_cars.py), as an Image asset through
the Open Cloud Assets API. Each id is written back as soon as it is known, so a run that stops
part way can simply be run again.

The key needs the asset:read and asset:write scopes. It is read from ROBLOX_OPEN_CLOUD_KEY.
In a Claude Code cloud session where the key is saved as a network secret for apis.roblox.com,
pass --proxy-key instead: the proxy adds the real key to each request.

Upload the PNGs from the same build as the meshes imported in Studio, or the maps will not line
up with the UVs: art/export/cars_manifest.json must match that build.
"""

import argparse
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.request
import uuid

ROOT = pathlib.Path(__file__).resolve().parent.parent
IDS = ROOT / "art" / "texture-ids.json"
API = "https://apis.roblox.com/assets/v1"


def request(method, url, key, body=None, content_type=None):
    headers = {"x-api-key": key}
    if content_type:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(url, data=body, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=60) as response:
            return json.loads(response.read())
    except urllib.error.HTTPError as error:
        raise SystemExit(f"{method} {url} failed: {error.code} {error.read()[:300]!r}") from None


def upload(path, name, user_id, key):
    boundary = uuid.uuid4().hex
    meta = json.dumps({
        "assetType": "Image",
        "displayName": name[:50],
        "description": "Baked PBR map for an Automotive Showdown car.",
        "creationContext": {"creator": {"userId": str(user_id)}},
    })
    body = b"".join([
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"request\"\r\n"
        f"Content-Type: application/json\r\n\r\n{meta}\r\n".encode(),
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"fileContent\"; "
        f"filename=\"{path.name}\"\r\nContent-Type: image/png\r\n\r\n".encode(),
        path.read_bytes(),
        f"\r\n--{boundary}--\r\n".encode(),
    ])
    operation = request("POST", f"{API}/assets", key, body,
                        f"multipart/form-data; boundary={boundary}")
    path_id = operation["path"]
    for attempt in range(30):
        if operation.get("done"):
            return operation["response"]["assetId"]
        time.sleep(min(2 + attempt, 10))
        operation = request("GET", f"{API}/{path_id}", key)
    raise SystemExit(f"{name}: upload did not finish; run again later")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--user-id", required=True, help="your Roblox user id (from your profile URL)")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--proxy-key", action="store_true",
                        help="cloud session only: the proxy adds the key saved as a network secret")
    options = parser.parse_args()
    key = os.environ.get("ROBLOX_OPEN_CLOUD_KEY", "").strip()
    if options.proxy_key:
        key = key or "injected-by-proxy"
    elif not key and not options.dry_run:
        raise SystemExit(
            "ROBLOX_OPEN_CLOUD_KEY is not set.\n"
            "  Command Prompt: set ROBLOX_OPEN_CLOUD_KEY=your-key\n"
            "  PowerShell:     $env:ROBLOX_OPEN_CLOUD_KEY = \"your-key\"\n"
            "Then run this again in the same window.")

    ids = json.loads(IDS.read_text())
    todo = [name for name, value in sorted(ids.items()) if not value]
    missing = []
    for name in todo:
        car = name.split("_", 1)[0]
        path = ROOT / "exports" / "cars" / car / "textures" / f"{name}.png"
        if not path.is_file():
            missing.append(str(path))
    if missing:
        raise SystemExit("Run art/build_cars.py first. Missing:\n  " + "\n  ".join(missing))
    print(f"{len(todo)} maps to upload, {len(ids) - len(todo)} already recorded")
    if options.dry_run:
        return
    for number, name in enumerate(todo, 1):
        car = name.split("_", 1)[0]
        path = ROOT / "exports" / "cars" / car / "textures" / f"{name}.png"
        asset_id = upload(path, name, options.user_id, key)
        ids[name] = f"rbxassetid://{asset_id}"
        IDS.write_text(json.dumps(ids, indent="\t") + "\n")
        print(f"[{number}/{len(todo)}] {name} -> {ids[name]}")


if __name__ == "__main__":
    sys.exit(main())
