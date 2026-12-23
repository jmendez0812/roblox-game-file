"""The half of the vehicle pipeline that runs inside Blender. vehicle_pipeline.py starts it.

  blender --background --factory-startup --python-exit-code 1 --python blender_worker.py -- JOB

JOB is a JSON file with the action and its paths. The answer is written to job["answer"].
Axes are the ones in art/kit.py: studs, +Y is the nose, +Z is up, the ground is Z = 0.
"""

import importlib
import json
import math
import pathlib
import re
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

    original_names = {obj.name for obj in objs}
    if job["action"] == "package":
        # Source wheels act as measurement guides. The game supplies the fitted set.
        for obj in objs:
            if re.match(r"^(wheel|tire|tyre|rim|brake)s?(?:[._ -]|$)", obj.name, re.I):
                job["components"].setdefault(obj.name, "Wheels")
        guides = [obj for obj in objs if job["components"].get(obj.name) == "Wheels"]
        notes["guides"] = []
        for right in (False, True):
            for front in (False, True):
                points = [v.co for obj in guides for v in obj.data.vertices
                          if (v.co.x > 0) == right and (v.co.y > 0) == front]
                if not points:
                    raise ValueError("Separate the four wheels from the body and name them Wheel.FL, Wheel.FR, Wheel.RL and Wheel.RR")
                lo = [min(p[i] for p in points) for i in range(3)]
                hi = [max(p[i] for p in points) for i in range(3)]
                notes["guides"].append([*[(a+b)/2 for a,b in zip(lo, hi)], hi[2]-lo[2], hi[1]-lo[1]])
        kit_spec = job.get("kit")
        for obj in guides:
            if kit_spec and obj.name == "Wheel.FR":
                # Keep one wheel in the standard outward (+X), 2.2 diameter part space.
                x, y, z, diameter, _ = notes["guides"][3]
                obj.data.transform(Matrix.Scale(2.2 / diameter, 4) @ Matrix.Translation((-x, -y, -z)))
                job["components"][obj.name] = kit_spec["wheel"]
            else:
                kit.delete(obj)
        if kit_spec:
            original = set(scene_meshes())
            IMPORTERS[".glb"](kit_spec["source"])
            for obj in set(scene_meshes()) - original:
                bake_transform(obj)
                obj.data.transform(fit @ turn)
                clean(obj, job["length"])
                for i, mat in enumerate(obj.data.materials):
                    name = re.sub(r"\.\d{3}$", "", mat.name)
                    if name in kit.MATERIALS:
                        obj.data.materials[i] = kit.material(name)
            for obj in scene_meshes():
                for part, (prefix, _) in kit_spec["parts"].items():
                    if obj.name.startswith(prefix + "."):
                        job["components"][obj.name] = part
                        original_names.add(obj.name)
                        break
                else:
                    if obj not in original:
                        raise ValueError(f"Unassigned kit object {obj.name}")
        objs = scene_meshes()
        if not objs:
            raise ValueError("No body meshes remain")
        for obj in objs:
            for mat in obj.data.materials:
                if mat and mat.name in kit.MATERIALS:
                    settings["materials"].setdefault(mat.name, mat.name)

    notes["missingComponents"] = sorted(set(job["components"]) - original_names)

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


def package(job):
    kit.MATERIALS.update({"Window": ("#233447", 0, .12, 0), "Leather": ("#8E2A1E", 0, .6, 0)})
    unknown = set(job["import"]["materials"].values()) - set(kit.MATERIALS)
    if unknown:
        raise ValueError(f"Unknown target materials: {sorted(unknown)}. Choose from {sorted(kit.MATERIALS)}")
    notes = load_mesh_source(job)
    if notes["unmappedMaterials"] or notes["missingComponents"]:
        raise ValueError(f"Map materials {notes['unmappedMaterials']} or correct missing objects {notes['missingComponents']}")
    if not any(o.name.startswith("Body__") and o.data.materials[0].name == "Paint"
               for o in scene_meshes()):
        raise ValueError("Assign Paint to at least one body surface")
    meshes = []
    body = []
    for obj in scene_meshes():
        mat = obj.data.materials[0].name
        if obj.name.startswith("Body__"):
            body.append(obj)
            obj.name = job["id"] + "__" + mat
        obj.data.name = obj.name
        lo, hi = bounds([obj])
        x, y, z = [(a + b) / 2 for a, b in zip(lo, hi)]
        w, length, height = [b - a for a, b in zip(lo, hi)]
        meshes.append(dict(mesh=obj.name, material=mat, center=[x, z, -y],
                           size=[w, height, length], triangles=kit.triangles(obj)))
        surface = job.get("kit", {}).get("surfaces", {}).get(mat)
        if surface:
            meshes[-1]["surface"] = surface
    low, high = bounds(body)
    body_triangles = sum(kit.triangles(o) for o in body)
    bpy.ops.export_scene.gltf(filepath=job["output"], export_format="GLB", export_yup=True,
                              export_animations=False)
    kit.reset()
    bpy.ops.import_scene.gltf(filepath=job["output"])
    for obj in scene_meshes():
        bake_transform(obj)
    if {obj.name for obj in scene_meshes()} != {m["mesh"] for m in meshes}:
        raise ValueError("GLB round trip lost a mesh name")
    for obj in scene_meshes():
        a, b = bounds([obj])
        actual = [b[i] - a[i] for i in (0, 2, 1)]
        expected = next(m["size"] for m in meshes if m["mesh"] == obj.name)
        if max(abs(u - v) for u, v in zip(actual, expected)) > .005:
            raise ValueError(f"Size changed when exporting {obj.name}")
    return dict(meshes=meshes, width=high[0] - low[0], height=high[2], clearance=low[2],
                guides=notes["guides"], triangles=body_triangles)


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
    actions = {"package": package, "process": process, "export": export, "thumbnail": thumbnail, "sample": make_sample}
    result = actions[job["action"]](job)
    pathlib.Path(job["answer"]).write_text(json.dumps(result), "utf-8")


main()
