"""Builds game models in Blender and exports them for Roblox.

  blender --background --python art/build.py -- [--preview FOLDER] [--only MODULE]

Each module in art/models has `build() -> {asset id: {"pivot": (x, y, z), "objects": [...]}}`,
with the pivot in the same axes as the geometry. Without --preview, writes
art/export/models.glb (every mesh, for Studio's importer) and art/export/manifest.json
(where each mesh goes, in Roblox axes).
"""

import argparse
import importlib
import json
import pathlib
import sys

import bpy

ROOT = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
import kit  # noqa: E402

MAX_TRIANGLES = 20000  # Roblox's limit for one mesh.


def to_roblox(point):
    x, y, z = point
    return [round(x, 5), round(z, 5), round(-y, 5)]


def describe(asset_id, asset):
    meshes = []
    for first, obj in sorted(kit.finish_asset(asset_id, asset["objects"]).items()):
        # Studio imports a mesh with several materials as one part per material, in this order.
        for index, mat in enumerate(m.name for m in obj.data.materials):
            faces = [p for p in obj.data.polygons if p.material_index == index]
            if not faces:
                continue
            name = obj.name if mat == first else f"{obj.name}__{mat}"
            count = sum(len(p.vertices) - 2 for p in faces)
            if count > MAX_TRIANGLES:
                sys.exit(f"{name} has {count} triangles; the limit is {MAX_TRIANGLES}")
            points = [obj.data.vertices[v].co for p in faces for v in p.vertices]
            low = [min(p[i] for p in points) for i in range(3)]
            high = [max(p[i] for p in points) for i in range(3)]
            x, y, z = (high[i] - low[i] for i in range(3))
            meshes.append({
                "mesh": name,
                "material": mat,
                "center": to_roblox([(low[i] + high[i]) / 2 for i in range(3)]),
                "size": [round(x, 5), round(z, 5), round(y, 5)],
                "triangles": count,
            })
    return {"pivot": to_roblox(asset["pivot"]), "meshes": meshes}


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", type=pathlib.Path)
    parser.add_argument("--only")
    options = parser.parse_args(arguments)

    names = sorted(p.stem for p in (ROOT / "models").glob("*.py") if p.stem != "__init__")
    modules = [importlib.import_module(f"models.{n}") for n in names
               if options.only in (None, n)]
    kit.reset()

    if options.preview:
        options.preview.mkdir(parents=True, exist_ok=True)
        for module in modules:
            kit.reset()
            module.preview(options.preview)
        return

    assets = {}
    for module in modules:
        assets.update(module.build())
    manifest = {asset_id: describe(asset_id, asset) for asset_id, asset in sorted(assets.items())}

    output = ROOT / "export"
    output.mkdir(exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(output / "models.glb"), export_format="GLB", export_yup=True,
        export_apply=False, export_animations=False)
    (output / "manifest.json").write_text(json.dumps(manifest, indent="\t") + "\n")
    for asset_id, asset in manifest.items():
        total = sum(m["triangles"] for m in asset["meshes"])
        print(f"{asset_id}: {len(asset['meshes'])} meshes, {total} triangles")


# An error must fail the command: Blender itself would exit with 0.
try:
    main()
except Exception:
    import traceback

    traceback.print_exc()
    sys.exit(1)
