"""Uploads baked texture maps to Roblox and records their ids: the cyber cars', or the garage's.

  python tools/upload_textures.py --user-id 123456 [--garage] [--dry-run]

Reads art/texture-ids.json and uploads every map whose id is still empty, from
exports/cars/<Car>/textures/<key>.png (made by art/build_cars.py), as an Image asset through
the Open Cloud Assets API. With --garage it is art/garage/texture-ids.json and
exports/garage/textures/<key>.png, after tools/asset_pipeline/garage_pipeline.py prepare. Each id is written back as soon as it is known, so a run that stops
part way can simply be run again.

The key needs the asset:read and asset:write scopes. It is read from ROBLOX_OPEN_CLOUD_KEY, or asked
for without showing it. It is never saved.
In a Claude Code cloud session where the key is saved as a network secret for apis.roblox.com,
pass --proxy-key instead: the proxy adds the real key to each request.

Upload the PNGs from the same build as the meshes imported in Studio, or the maps will not line
up with the UVs: art/export/cars_manifest.json must match that build.
"""

import argparse
import getpass
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.request
import uuid

ROOT = pathlib.Path(__file__).resolve().parent.parent
CAR_IDS = ROOT / "art" / "texture-ids.json"
GARAGE_IDS = ROOT / "art" / "garage" / "texture-ids.json"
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


def car_map(name):
    return ROOT / "exports" / "cars" / name.split("_", 1)[0] / "textures" / f"{name}.png"


def garage_map(name):
    return ROOT / "exports" / "garage" / "textures" / f"{name}.png"


def ask_for_key():
    """Only a person at a terminal can answer. The key is not shown, saved or logged."""
    # On Windows an empty input (NUL) also says it is a terminal, so the output is checked too.
    if not (sys.stdin.isatty() and sys.stdout.isatty()):
        raise SystemExit("ROBLOX_OPEN_CLOUD_KEY is not set. Run this in your own terminal, "
                         "where it can ask for the key.")
    key = getpass.getpass("Paste your Open Cloud key (nothing will show), then press Enter: ").strip()
    if not key:
        raise SystemExit("No key was given. Nothing was uploaded.")
    return key


def upload(path, name, user_id, key):
    boundary = uuid.uuid4().hex
    meta = json.dumps({
        "assetType": "Image",
        "displayName": name[:50],
        "description": "Baked PBR map for Automotive Showdown.",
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
    parser.add_argument("--garage", action="store_true", help="the garage's maps, not the cars'")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--proxy-key", action="store_true",
                        help="cloud session only: the proxy adds the key saved as a network secret")
    options = parser.parse_args()
    key = os.environ.get("ROBLOX_OPEN_CLOUD_KEY", "").strip()
    if options.proxy_key:
        key = key or "injected-by-proxy"

    ids_path, map_path, source = (
        (GARAGE_IDS, garage_map, "tools/asset_pipeline/garage_pipeline.py prepare")
        if options.garage else (CAR_IDS, car_map, "art/build_cars.py"))
    if not ids_path.is_file():
        raise SystemExit(f"Run {source} first. There is no {ids_path}")
    ids = json.loads(ids_path.read_text())
    todo = [name for name, value in sorted(ids.items()) if not value]
    missing = []
    for name in todo:
        path = map_path(name)
        if not path.is_file():
            missing.append(str(path))
    if missing:
        raise SystemExit(f"Run {source} first. Missing:\n  " + "\n  ".join(missing))
    print(f"{len(todo)} maps to upload, {len(ids) - len(todo)} already recorded")
    if options.dry_run or not todo:
        return
    key = key or ask_for_key()
    for number, name in enumerate(todo, 1):
        asset_id = upload(map_path(name), name, options.user_id, key)
        ids[name] = f"rbxassetid://{asset_id}"
        ids_path.write_text(json.dumps(ids, indent="\t") + "\n")
        print(f"[{number}/{len(todo)}] {name} -> {ids[name]}")


if __name__ == "__main__":
    sys.exit(main())
