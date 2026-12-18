"""Builds the garage's workshop and body part models, and renders the Aero wing with them.

  blender --background --factory-startup --python art/garage/build.py -- meshes
  blender --background --factory-startup --python art/garage/build.py -- render [--samples 96] [--view bay]

Use tools/asset_pipeline/garage_pipeline.py instead of running this directly: it also makes the textures.

Writes, in exports/garage/ (not in Git):
  aero.glb                   every mesh the game needs, named as in assets.json
  new.glb                    only those not yet uploaded in their current shape: the one to import
  painter/<Set>_low.fbx      what Painter textures, and <Set>_high.fbx with the detail to bake
and in the repository:
  art/garage/assets.json     size, triangles, UV range and texture set of every mesh
  docs/previews/benchmark/   the renders
"""

import argparse
import hashlib
import json
import math
import pathlib
import sys
import traceback

import bpy
from mathutils import Euler, Matrix, Vector

ART = pathlib.Path(__file__).resolve().parents[1]
REPO = ART.parent
sys.path[:0] = [str(ART), str(REPO)]
sys.dont_write_bytecode = True
import kit  # noqa: E402
from garage import aero_bay, body, engine_parts, rooms, sheet_model, structure, wheels_parts  # noqa: E402

OUT = REPO / "exports" / "garage"
MAPS = ("ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap")
BAKE_GAP = 12.0  # Studs between parts while baking, so one part never shows up on another.


# --- Meshes ---------------------------------------------------------------------------------


def select(objs):
    bpy.context.view_layer.update()  # Deleted objects stay in the list until this runs.
    for other in bpy.context.view_layer.objects:
        other.select_set(False)
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def unwrap(objs):
    """Gives every object of a texture set its own part of one 0 to 1 square."""
    for obj in objs:
        while obj.data.uv_layers:
            obj.data.uv_layers.remove(obj.data.uv_layers[0])
        obj.data.uv_layers.new(name="UVMap")
    select(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.0, area_weight=0.3)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin_method="FRACTION", margin=0.003, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def triangulate(obj):
    modifier = obj.modifiers.new("triangles", "TRIANGULATE")
    modifier.keep_custom_normals = True
    select([obj])
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def export_fbx(objs, path, texture_set):
    """Painter makes one texture set for each material, so every object gets the same one."""
    taken = bpy.data.materials.get(texture_set)  # The files are named after the material.
    if taken:
        taken.name = "taken"
    mat = bpy.data.materials.new(texture_set)
    kept = [list(o.data.materials) for o in objs]
    for obj in objs:
        obj.data.materials.clear()
        obj.data.materials.append(mat)
        obj.data.polygons.foreach_set("material_index", [0] * len(obj.data.polygons))
    select(objs)
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.fbx(filepath=str(path), use_selection=True, mesh_smooth_type="FACE",
                             bake_anim=False)
    for obj, mats in zip(objs, kept):
        obj.data.materials.clear()
        for one in mats:
            obj.data.materials.append(one)
    bpy.data.materials.remove(mat)
    if taken:
        taken.name = texture_set


def build_body():
    """{asset: object}, after exporting what Painter needs."""
    made = body.build()
    sets = {}
    for name, (texture_set, low, high) in made.items():
        sets.setdefault(texture_set, []).append((name, low, high))
    result = {}
    for texture_set, assets in sets.items():
        lows = [o for _, low, _ in assets for o in low.values()]
        highs = [o for _, _, high in assets for o in high.values()]
        for obj in lows:
            triangulate(obj)
        unwrap(lows)
        for index, (_, low, high) in enumerate(assets):
            for obj in (*low.values(), *high.values()):
                obj.location.x = index * BAKE_GAP
        export_fbx(lows, OUT / "painter" / f"{texture_set}_low.fbx", texture_set)
        export_fbx(highs, OUT / "painter" / f"{texture_set}_high.fbx", texture_set)
        kit.delete(*highs)
        for name, low, _ in assets:
            for obj in low.values():
                obj.location.x = 0
                kit.set_material(obj, "Workshop")
            result[name] = (kit.join(list(low.values()), name), texture_set)
    return result


def build_meshes():
    """{mesh name: (object, texture set or None for a Neon part)}"""
    result = build_body()
    for name, make in {**structure.ASSETS, **engine_parts.ASSETS, **wheels_parts.ASSETS}.items():
        objs, glow = make()
        result[name] = (kit.join(objs, name), "Workshop")
        if glow:
            result[name + "Glow"] = (kit.join(glow, name + "Glow"), None)
    for name, (obj, _) in result.items():
        obj.data.name = name
    return result


def measure(obj, texture_set):
    points = [v.co for v in obj.data.vertices]
    uvs = [loop.uv for loop in obj.data.uv_layers["UVMap"].data] if texture_set else []
    shape = [[round(c, 3) for c in v] for v in (*points, *uvs)]
    entry = {
        "triangles": kit.triangles(obj),
        # Changes when the mesh or its UVs do, so old uploads and old textures can be told apart.
        "shape": hashlib.sha1(json.dumps(shape).encode()).hexdigest()[:12],
        "low": [round(min(p[i] for p in points), 4) for i in range(3)],
        "high": [round(max(p[i] for p in points), 4) for i in range(3)],
    }
    if texture_set:
        entry["set"] = texture_set
        entry["uv"] = [round(f(uv[i] for uv in uvs), 4) for f in (min, max) for i in (0, 1)]
    return entry


def write_meshes():
    kit.reset()
    for texture_set, make in sheet_model.SHEETS.items():
        low, high = make()
        export_fbx(low, OUT / "painter" / f"{texture_set}_low.fbx", texture_set)
        export_fbx(high, OUT / "painter" / f"{texture_set}_high.fbx", texture_set)
        kit.delete(*low, *high)
    meshes = build_meshes()
    report = {name: measure(*entry) for name, entry in sorted(meshes.items())}
    (ART / "garage" / "assets.json").write_text(json.dumps(report, indent="\t") + "\n", "utf-8")
    for obj, _ in meshes.values():
        triangulate(obj)  # Tangents cannot be computed for faces with more than 4 corners.
    select([obj for obj, _ in meshes.values()])
    bpy.ops.export_scene.gltf(filepath=str(OUT / "aero.glb"), export_format="GLB",
                              use_selection=True, export_yup=True, export_tangents=True)
    # new.glb holds only the meshes not yet uploaded in their current shape: an import uploads every mesh in
    # its file, so this is the one to import.
    ids_file = ART / "garage" / "mesh-ids.json"
    uploaded = json.loads(ids_file.read_text("utf-8")) if ids_file.is_file() else {}
    pending = [name for name, entry in report.items()
               if uploaded.get(name, {}).get("shape") != entry["shape"]]
    (OUT / "new.glb").unlink(missing_ok=True)
    if pending:
        select([meshes[name][0] for name in pending])
        bpy.ops.export_scene.gltf(filepath=str(OUT / "new.glb"), export_format="GLB",
                                  use_selection=True, export_yup=True, export_tangents=True)
    print(f"NEW {len(pending)} meshes to upload: {', '.join(pending)}")
    for name, entry in report.items():
        print(f"MESH {name} {entry['triangles']}")


# --- Render ---------------------------------------------------------------------------------


def textured(name, texture_set, tint=(1, 1, 1), studs=None):
    """The material the game will make from the maps. `studs` repeats it over a surface."""
    existing = bpy.data.materials.get(name)
    if existing:
        return existing
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")

    def image(map_name):
        node = tree.nodes.new("ShaderNodeTexImage")
        path = OUT / "textures" / f"{texture_set}_{map_name}.png"
        node.image = bpy.data.images.load(str(path), check_existing=True)
        if map_name != "ColorMap":
            node.image.colorspace_settings.name = "Non-Color"
        if studs:  # The garage's own UVs repeat every 8 studs.
            uv = tree.nodes.new("ShaderNodeUVMap")
            scale = tree.nodes.new("ShaderNodeVectorMath")
            scale.operation = "SCALE"
            scale.inputs["Scale"].default_value = 8.0 / studs
            tree.links.new(uv.outputs[0], scale.inputs[0])
            tree.links.new(scale.outputs[0], node.inputs["Vector"])
        return node.outputs["Color"]

    mix = tree.nodes.new("ShaderNodeVectorMath")
    mix.operation = "MULTIPLY"
    tree.links.new(image("ColorMap"), mix.inputs[0])
    mix.inputs[1].default_value = tint
    tree.links.new(mix.outputs[0], shader.inputs["Base Color"])
    tree.links.new(image("RoughnessMap"), shader.inputs["Roughness"])
    tree.links.new(image("MetalnessMap"), shader.inputs["Metallic"])
    normal = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(image("NormalMap"), normal.inputs["Color"])
    tree.links.new(normal.outputs["Normal"], shader.inputs["Normal"])
    return mat


def chosen_rooms(names):
    """The room modules named, or every room."""
    return [r for r in rooms.ROOMS if not names or r.ROOM in names]


def build_garage(plan, chosen):
    """The garage as it is today, without the parts that the chosen rooms' new models replace."""
    from garage_kit.blender_backend.realize import realize_plan

    made = realize_plan(plan, factory_reset=True)
    for objs in made.values():
        for obj in objs:
            holder = obj.parent or obj
            for room in chosen:
                if obj.get("gk_prop") in room.SKINS and holder.get("gk_room") == room.ROOM:
                    obj.hide_render = True
                if obj.name.startswith(room.REPLACED_ASSEMBLIES):
                    obj.hide_render = True
    return made


def place_all(plan, meshes, chosen):
    report = json.loads((ART / "garage" / "assets.json").read_text("utf-8"))
    parts = []
    for room in chosen:
        for inst in plan.props:
            if inst.room == room.ROOM:
                frame = Matrix.Translation(inst.position) @ Matrix.Rotation(
                    math.radians(inst.yaw), 4, "Z")
                parts += [(frame, place) for place in room.SKINS.get(inst.prop, ())]
        parts += [(Matrix(), place) for place in room.scenery()]
    for frame, place in parts:
        source, texture_set = meshes[place.asset]
        bounds = report[place.asset]["low"], report[place.asset]["high"]
        place = aero_bay.settled(place, bounds)
        obj = bpy.data.objects.new(f"skin_{place.asset}", source.data)
        obj.matrix_world = (frame @ Matrix.Translation(place.at)
                            @ Euler((math.radians(place.tilt), 0, math.radians(place.yaw)))
                            .to_matrix().to_4x4() @ Matrix.Scale(place.scale, 4))
        bpy.context.scene.collection.objects.link(obj)
        if texture_set:
            obj.material_slots[0].link = "OBJECT"
            obj.material_slots[0].material = textured(f"{texture_set} {place.tint}", texture_set,
                                                      place.tint)


def finish_building(made, chosen):
    """Gives the chosen rooms' floors, walls and roofs their tiles. A wall shared with another room
    is tiled on both sides here; the game covers only the chosen room's side."""
    tiles = {start: t for room in chosen for start, t in room.SURFACES.items()}
    walls = {name: room.WALL_TILE for room in chosen for name in room.WALLS}
    for objs in made.values():
        for obj in objs:
            if obj.type != "MESH":
                continue
            tile = next((t for start, t in tiles.items() if obj.name.startswith(start)), None)
            tile = next((t for start, t in walls.items() if obj.name.startswith(start)), tile)
            if tile:
                obj.data = obj.data.copy()
                obj.data.materials.clear()
                obj.data.materials.append(textured(tile, tile, studs=sheet_model.TILE))


VIEWS = {
    # name: (camera, looks at, lens). "bay" is the same camera as aero_before.jpg.
    "bay": ((78, -12, 7.5), (130, -8, 8), 20),
    "racks": ((121, -33, 6.0), (143, -18, 6.5), 26),
    "bench": ((109, -9, 6.0), (124, -20, 3.4), 30),
    "stand": ((89, -13.5, 5.2), (99, -5, 2.6), 34),
    "ceiling": ((80, 10, 6.0), (118, -16, 24), 22),
    # The Engine wing (render with --room Engine).
    "engine_bay": ((78, 40, 7.5), (130, 70, 6), 20),
    "engine_coilovers": ((100, 82, 6.0), (104.5, 95, 5.5), 26),
    "engine_seats": ((128, 55, 5.5), (142, 60, 3.0), 26),
    "engine_center": ((104, 40, 6.0), (110, 62, 2.5), 26),
    "engine_benches": ((100, 40, 6.0), (110, 26, 3.0), 28),
    # The Wheels wing (render with --room Wheels).
    "wheels_bay": ((-80, -40, 7.5), (-130, -110, 5), 20),
    "wheels_racks": ((-122, -112, 6.0), (-142, -112, 4.5), 26),
    "wheels_back": ((-110, -115, 6.0), (-112, -134, 4.5), 24),
    "wheels_machines": ((-102, -64, 5.5), (-91, -74, 3.0), 30),
    "wheels_brakes": ((-88, -101, 6.0), (-73, -103, 6.0), 28),
}


# The wing's ceiling lights today, from garage_kit/stages/s2_lights.py.
OLD_LIGHTS = [(x, y, 23.2) for x in (82, 99.33, 116.67, 134) for y in (-38, -12, 14)]
LIGHT_POWER = 22000  # Watts for the whole wing, shared by its lights, so both renders are equal.


def add_lights(before, chosen):
    """GarageLighting.luau puts a SurfaceLight under every ceiling light. These stand in for them."""
    places = OLD_LIGHTS if before else [
        (p.at[0], p.at[1], p.at[2] - structure.HEX_DROP - 0.4) for room in chosen
        for p in room.scenery() if p.asset == "HexLight"]
    for index, at in enumerate(places):
        data = bpy.data.lights.new(f"fixture{index}", "AREA")
        data.shape, data.size = "DISK", 5.0
        data.spread = math.radians(150)
        data.energy = LIGHT_POWER / len(places)
        data.color = (1.0, 0.97, 0.93)
        lamp = bpy.data.objects.new(data.name, data)
        lamp.location = at
        lamp.visible_glossy = False  # The fixture itself already shows in reflections.
        bpy.context.scene.collection.objects.link(lamp)


def use_gpu():
    preferences = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI"):
        try:
            preferences.compute_device_type = kind
        except TypeError:
            continue
        preferences.get_devices()
        for device in preferences.devices:
            device.use = device.type != "CPU"
        if any(d.use for d in preferences.devices):
            bpy.context.scene.cycles.device = "GPU"
            return


def render(options):
    from garage_kit.stages import LATEST, build_plan

    plan = build_plan(LATEST)
    chosen = chosen_rooms(options.room.split(",") if options.room else [])
    if options.before:
        from garage_kit.blender_backend.realize import realize_plan

        realize_plan(plan, factory_reset=True)
    else:
        finish_building(build_garage(plan, chosen), chosen)
        existing = set(bpy.data.objects)
        meshes = build_meshes()
        for obj in set(bpy.data.objects) - existing:
            obj.hide_render = True
        place_all(plan, meshes, chosen)
    add_lights(options.before, chosen)

    scene = bpy.context.scene
    world = bpy.data.worlds.new("benchmark")
    scene.world = world
    world.use_nodes = True
    back = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    back.inputs[0].default_value = (0.03, 0.035, 0.04, 1)
    back.inputs[1].default_value = 3
    scene.render.engine = "CYCLES"
    use_gpu()
    scene.cycles.samples = options.samples
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 1344, 756
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 85
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.clip_end = 3000
    scene.collection.objects.link(camera)
    scene.camera = camera
    folder = pathlib.Path(options.out).resolve()  # Blender reads a relative path from the drive root.
    folder.mkdir(parents=True, exist_ok=True)
    for name in options.view.split(","):
        eye, target, lens = VIEWS[name]
        camera.data.lens = lens
        camera.location = eye
        camera.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        prefix = "" if name.startswith(("engine_", "wheels_")) else "aero_"  # Other rooms' views carry their name.
        scene.render.filepath = str(folder / f"{prefix}{'before_' if options.before else ''}{name}.jpg")
        bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["meshes", "render"])
    parser.add_argument("--samples", type=int, default=96)
    parser.add_argument("--before", action="store_true", help="the wing as it is in the game today")
    parser.add_argument("--view", default=",".join(VIEWS))
    parser.add_argument("--room", default="", help="rooms with their new models, comma-separated; all")
    parser.add_argument("--out", default=str(REPO / "docs" / "previews" / "benchmark"))
    options = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    write_meshes() if options.action == "meshes" else render(options)


try:
    main()
except Exception:  # Blender would otherwise exit with success.
    traceback.print_exc()
    sys.exit(1)
