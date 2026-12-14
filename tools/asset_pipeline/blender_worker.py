"""The half of the vehicle pipeline that runs inside Blender. vehicle_pipeline.py starts it.

  blender --background --factory-startup --python-exit-code 1 --python blender_worker.py -- JOB

JOB is a JSON file with the action and its paths. The answer is written to job["answer"].
Axes are the ones in art/kit.py: studs, +Y is the nose, +Z is up, the ground is Z = 0.
"""

import importlib
import json
import math
import pathlib
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ART = pathlib.Path(__file__).resolve().parents[2] / "art"
sys.path.insert(0, str(ART))
import kit  # noqa: E402

NOSE_TURNS = {"+Y": 0, "+X": 90, "-Y": 180, "-X": -90}
NO_MATERIAL = "(none)"
IMPORTERS = {
    ".glb": lambda path: bpy.ops.import_scene.gltf(filepath=path),
    ".fbx": lambda path: bpy.ops.import_scene.fbx(filepath=path),
    ".obj": lambda path: bpy.ops.wm.obj_import(filepath=path),
}


def scene_meshes():
    return sorted((o for o in bpy.context.scene.objects
                   if o.type == "MESH" and not o.name.startswith("studio_")),
                  key=lambda o: o.name)


def bounds(objs):
    points = [v.co for o in objs for v in o.data.vertices]
    return ([min(p[i] for p in points) for i in range(3)],
            [max(p[i] for p in points) for i in range(3)])


def bake_transform(obj):
    """Moves the object's position, rotation and scale into its vertices."""
    matrix = obj.matrix_world.copy()
    obj.parent = None
    obj.data = obj.data.copy()
    obj.matrix_world = Matrix.Identity(4)
    kit.transform(obj, matrix)


def clean(obj, size):
    """Removes geometry that has no surface. It does not repair holes or bad topology."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    before = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=size * 1e-6)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=size * 1e-6)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    removed = before - len(bm.verts)
    bm.to_mesh(obj.data)
    bm.free()
    return removed


def open_edges(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    count = sum(1 for e in bm.edges if not e.is_manifold)
    bm.free()
    return count


def describe():
    """Facts about the car in the scene."""
    objs = scene_meshes()
    low, high = bounds(objs)
    meshes = []
    for obj in objs:
        for index, mat in enumerate(obj.data.materials):
            count = sum(len(p.vertices) - 2 for p in obj.data.polygons
                        if p.material_index == index)
            if count:
                meshes.append({"name": obj.name, "material": mat.name, "triangles": count})
    glass = [o for o in objs if o.data.materials and o.data.materials[0].name == "Glass"]
    return {
        "glassCenter": sum(b[1] for b in bounds(glass)) / 2 if glass else None,
        "size": {"width": high[0] - low[0], "height": high[2] - low[2], "length": high[1] - low[1]},
        "lowest": low[2],
        "sideOffset": (low[0] + high[0]) / 2,
        "meshes": meshes,
        "triangles": sum(m["triangles"] for m in meshes),
        "openEdges": sum(open_edges(o) for o in objs),
    }


def load_mesh_source(job):
    path = pathlib.Path(job["source"])
    IMPORTERS[path.suffix.lower()](str(path))
    bpy.context.view_layer.update()
    objs = scene_meshes()
    if not objs:
        raise RuntimeError(f"{path.name} contains no meshes")
    for obj in objs:
        bake_transform(obj)
    for obj in [o for o in bpy.context.scene.objects if o.type != "MESH"]:
        kit.delete(obj)

    settings = job["import"]
    turn = Matrix.Rotation(math.radians(NOSE_TURNS[settings["noseAxis"]]), 4, "Z")
    for obj in objs:
        obj.data.transform(turn)
    low, high = bounds(objs)
    scale = job["length"] / (high[1] - low[1])
    center = Vector(((low[0] + high[0]) / 2, (low[1] + high[1]) / 2, low[2]))
    fit = Matrix.Scale(scale, 4) @ Matrix.Translation(-center)
    for obj in objs:
        obj.data.transform(fit)

    notes = {"scale": scale, "removedVertices": sum(clean(o, job["length"]) for o in objs)}
    target = settings.get("targetTriangles")
    total = sum(kit.triangles(o) for o in objs)
    if target and total > target:
        for obj in objs:
            kit.reduce(obj, target / total)

    notes["missingComponents"] = sorted(set(job["components"]) - {o.name for o in objs})

    # Gives every surface a material from kit.MATERIALS, and groups the meshes by slot.
    unmapped, groups = set(), {}
    for obj in objs:
        slot = job["components"].get(obj.name, "Body")
        if not obj.data.materials:
            obj.data.materials.append(None)
        for index, mat in enumerate(obj.data.materials):
            name = mat.name if mat else NO_MATERIAL
            if name in settings["materials"]:
                obj.data.materials[index] = kit.material(settings["materials"][name])
            else:
                unmapped.add(name)
                obj.data.materials[index] = mat or bpy.data.materials.new(NO_MATERIAL)
        for piece in kit.separate_materials(obj):
            groups.setdefault((slot, piece.data.materials[0].name), []).append(piece)
    for (slot, mat), pieces in groups.items():
        kit.join(pieces, f"{slot}__{mat}")

    notes["unmappedMaterials"] = sorted(unmapped)
    notes["slots"] = sorted({slot for slot, _ in groups})
    return notes


def process(job):
    if job["kind"] == "script":
        importlib.import_module(f"models.{job['source']}").stock_car()
        for obj in scene_meshes():
            bake_transform(obj)
        notes = {"unmappedMaterials": [], "missingComponents": [], "slots": job["slots"]}
    else:
        notes = load_mesh_source(job)
    result = describe() | notes
    bpy.ops.wm.save_as_mainfile(filepath=job["blend"], compress=True)
    return result


def export(job):
    bpy.ops.wm.open_mainfile(filepath=job["blend"])
    bpy.ops.export_scene.gltf(filepath=job["output"], export_format="GLB", export_yup=True,
                              export_animations=False)
    # Reading the file back is the only proof that it holds the car.
    kit.reset()
    bpy.ops.import_scene.gltf(filepath=job["output"])
    bpy.context.view_layer.update()
    for obj in scene_meshes():
        bake_transform(obj)
    return describe()


def thumbnail(job):
    bpy.ops.wm.open_mainfile(filepath=job["blend"])
    low, high = bounds(scene_meshes())
    distance = (high[1] - low[1]) * 1.75
    for view, angle, height in (("front", 38, 3.5), ("side", 90, 1.2), ("rear", 145, 4.5)):
        kit.render(pathlib.Path(job["folder"]) / f"{view}.png", angle=angle, height=height,
                   distance=distance, target=(0, 0, high[2] * 0.42), size=(1000, 560))
    return {}


def make_sample(job):
    """A crude car with the faults of a generated model: wrong size, turned and off centre."""
    parts = [
        kit.box("shell", (-3.4, 3.4), (-8, 8), (0.5, 2.6), "Paint", bevel=0.2),
        kit.box("cabin", (-2.6, 2.6), (-4, 2), (2.5, 4.3), "Glass", bevel=0.3),
    ]
    for side in (-1, 1):
        for y in (-4.8, 4.8):
            parts.append(kit.cylinder("tire", (side * 2.9, y, 1.2), 1.2, 0.9, "Rubber"))
    names = {"Paint": "mat_0", "Glass": "mat_1", "Rubber": "mat_2"}
    for old, new in names.items():
        bpy.data.materials[old].name = new
    fault = (Matrix.Translation((5, -3, 2)) @ Matrix.Rotation(math.radians(90), 4, "Z")
             @ Matrix.Scale(0.11, 4))
    for obj in parts:
        obj.matrix_world = fault @ obj.matrix_world
    kit.join(parts[2:], "tires")
    bpy.ops.wm.save_as_mainfile(filepath=job["blend"])
    output = job["output"]
    bpy.ops.export_scene.gltf(filepath=output + ".glb", export_format="GLB", export_yup=True)
    bpy.ops.export_scene.fbx(filepath=output + ".fbx")
    bpy.ops.wm.obj_export(filepath=output + ".obj")
    return {}


def main():
    job = json.loads(pathlib.Path(sys.argv[sys.argv.index("--") + 1]).read_text("utf-8"))
    kit.reset()
    actions = {"process": process, "export": export, "thumbnail": thumbnail, "sample": make_sample}
    result = actions[job["action"]](job)
    pathlib.Path(job["answer"]).write_text(json.dumps(result), "utf-8")


main()
