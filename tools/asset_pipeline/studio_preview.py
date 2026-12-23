"""Build a private Studio copy from an import package before permanent mesh upload."""
import json
import shutil
import struct
import sys
import tempfile
from pathlib import Path

from import_car import REGISTRY, ROOT, check_id, registry_entry, run


def geometry(glb, manifest):
    """Read the Blender worker's triangle-only GLB in the same axes as its manifest."""
    raw = glb.read_bytes()
    size, = struct.unpack_from("<I", raw, 12)
    doc = json.loads(raw[20:20+size])
    base = 28 + size

    def read(index):
        a = doc["accessors"][index]
        view = doc["bufferViews"][a["bufferView"]]
        fmt = struct.Struct("<" + {5123: "H", 5125: "I", 5126: "3f"}[a["componentType"]])
        start = base + view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return [fmt.unpack_from(raw, start + i * view.get("byteStride", fmt.size))
                for i in range(a["count"])]

    entries = {m["mesh"]: m for asset in manifest.values() for m in asset["meshes"]}
    result = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        name = node["name"]
        if any(t in node for t in ["matrix", "translation", "scale", "rotation"]):
            raise ValueError(f"Bake transforms before review: {name}")
        primitive, = doc["meshes"][node["mesh"]]["primitives"]
        pos = read(primitive["attributes"]["POSITION"])
        normals = read(primitive["attributes"]["NORMAL"])
        center = entries[name]["center"]
        verts = [[round(p[i]-center[i], 6) for i in range(3)] + [round(c, 5) for c in n]
                 for p, n in zip(pos, normals)]
        indices = [i for i, in read(primitive["indices"])]
        if len(indices) != entries[name]["triangles"] * 3 or max(indices) >= len(verts):
            raise ValueError(f"Invalid triangles in {name}")
        result[name] = dict(vertices=verts, indices=indices)
    if entries.keys() != result.keys():
        raise ValueError("GLB names differ from manifest")
    return result


def main(key):
    check_id(key)
    package = ROOT / "build/car-imports" / key
    manifest = json.loads((package / "manifest.json").read_text())
    meshes = geometry(package / f"{key}.glb", manifest)
    stage = Path(tempfile.mkdtemp(prefix="review-", dir=package.parent.parent))
    print(stage, flush=True)
    for folder in ["src", "roblox/src", "scripts", "tests", "assets", "world"]:
        shutil.copytree(ROOT / folder, stage / folder, ignore=shutil.ignore_patterns("__pycache__"))
    for f in ["default.project.json", "rokit.toml", "stylua.toml"]:
        shutil.copy(ROOT / f, stage / f)
    (stage / "art").mkdir()
    shutil.copy(ROOT / "art/texture-packs.json", stage / "art")
    spec = json.loads((package / "car.json").read_text("utf-8"))
    registry = (stage / REGISTRY).read_text("utf-8").rstrip()
    assert registry.endswith("return cars")
    (stage / REGISTRY).write_text(registry.removesuffix("return cars") +
                                  registry_entry(key, spec) + "return cars\n", "utf-8")
    project = json.loads((stage / "default.project.json").read_text())
    project["tree"]["ReplicatedStorage"]["ImportReview"] = {"$path": "ImportReview"}
    (stage / "default.project.json").write_text(json.dumps(project))
    folder = stage / "ImportReview"
    folder.mkdir()
    for name, data in meshes.items():
        (folder / (name + ".txt")).write_text(json.dumps(data, separators=(",", ":")))
    shutil.copy(Path(__file__).with_name("Preview.client.luau"), stage / "src/client")
    shutil.copy(package / "manifest.json", stage)
    (stage / "review.luau").write_text("""
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local manifest = require("@lune/serde").decode("json", fs.readFile("manifest.json"))
local result = require("./scripts/models/ModelAssembler").preview(manifest)
assert(#result.problems == 0, table.concat(result.problems, ", "))
assert(#result.unused == 0, table.concat(result.unused, ", "))
for path, model in result.models do
    fs.writeFile("assets/" .. path, roblox.serializeModel({model}))
end
""")
    run(stage, "lune", "run", "review")
    run(stage, "lune", "run", "scripts/build-place")
    place = stage / "build/place.rbxl"
    shutil.copy(place, stage / "build/AutomotiveShowdown.rbxl")
    print("Studio only. Do not publish:", place)


if __name__ == "__main__":
    main(sys.argv[1])
