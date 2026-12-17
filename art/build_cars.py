"""Builds the cyber cars (art/cars), bakes their PBR maps, exports them and renders previews.

  blender --background --python art/build_cars.py -- [--only HyperionZero] [--samples 48]
      [--no-render] [--no-bake] [--size 1024]

For each car this writes, in exports/cars/<Name>/ (not in Git):
  <Name>.glb, <Name>.fbx    review bundle: Body, FrontBumper, CarbonAero, Spoiler, Mechanical,
                            EmissiveLights, Glass, Interior, BrakeCalipers, Wheel_FL/FR/RL/RR
  <Name>_roblox.glb         the meshes the game uses, named like art/export/models.glb
  textures/<Set>_<Map>.png  1024 px ColorMap, NormalMap (OpenGL), RoughnessMap, MetalnessMap,
                            EmissiveMask for each texture set
and in the repository:
  art/export/cars_manifest.json   what scripts/build-models needs, in Roblox axes
  docs/previews/cars/<Name>_{front_3q,rear_3q,detail_closeup}.jpg   1920x1080 Cycles renders

Every mesh must stay under MAX_TRIANGLES. Meshes over it are reduced, and the uncut version is
kept to bake the normal map from, so the lost detail comes back as shading.
"""

import argparse
import importlib
import json
import math
import pathlib
import sys

import bpy
from mathutils import Matrix, Vector

ROOT = pathlib.Path(__file__).resolve().parent
REPO = ROOT.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "cars"))
import bodywork as bw  # noqa: E402
import cyber  # noqa: E402
import kit  # noqa: E402

MAX_TRIANGLES = 10000  # Stricter than Roblox's 20,000, as the owner asked.
BUDGET = 9600  # Reduce to this, leaving room.
CARS = {"HyperionZero": "hyperion", "ValkyrieGT": "valkyrie"}
EMISSIVE = {"Cyan", "Amber", "ExhaustGlow", "Headlight", "Taillight", "Indicator"}
# Materials that are their own part in game instead of being baked into a texture.
OWN_PART = EMISSIVE | {"Window", "Glass"}
MAPS = ("ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap", "EmissiveMask")


def to_roblox(p):
    return [round(p[0], 5), round(p[2], 5), round(-p[1], 5)]


def tris(obj):
    return kit.triangles(obj)


# --- Joining and reducing ------------------------------------------------------------------


def merge(objs, name):
    """Joins objects that may have different materials into one mesh with several slots."""
    objs = [o for o in objs if o and o.type == "MESH" and len(o.data.polygons)]
    for obj in objs:
        obj.data = obj.data.copy()
    joined = kit.join(objs, name)
    joined.data.name = name
    return joined


def fit_budget(obj, reference=None):
    """Returns the uncut copy if the mesh had to be reduced, else None."""
    count = tris(obj)
    if count <= BUDGET:
        return None
    high = kit.copy(obj, f"{obj.name}_high")
    ratio = BUDGET / count
    for _ in range(4):
        kit.reduce(obj, ratio)
        if tris(obj) <= BUDGET:
            break
        ratio *= 0.95
    kit.shade(obj, 32, reference, 0.02)
    if tris(obj) > MAX_TRIANGLES:
        raise RuntimeError(f"{obj.name} still has {tris(obj)} triangles")
    return high


# --- UVs and baking ------------------------------------------------------------------------


def unwrap(obj):
    for other in bpy.context.view_layer.objects:
        other.select_set(False)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004,
                             scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def _principled(mat):
    return next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def _output(mat):
    return next(n for n in mat.node_tree.nodes if n.type == "OUTPUT_MATERIAL")


def _bake_target(obj, image):
    for mat in obj.data.materials:
        tree = mat.node_tree
        node = tree.nodes.get("bake_target") or tree.nodes.new("ShaderNodeTexImage")
        node.name = "bake_target"
        node.image = image
        tree.nodes.active = node


def _emit_bake(obj, image, value_of, size):
    """Bakes a value from each material by routing it through an emission shader."""
    saved = []
    for mat in obj.data.materials:
        tree = mat.node_tree
        out = _output(mat)
        old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None
        emit = tree.nodes.new("ShaderNodeEmission")
        emit.name = "bake_emit"
        emit.inputs["Strength"].default_value = 1.0
        source = value_of(mat)
        if isinstance(source, bpy.types.NodeSocket):
            tree.links.new(source, emit.inputs["Color"])
        else:
            emit.inputs["Color"].default_value = (*source, 1)
        tree.links.new(emit.outputs[0], out.inputs["Surface"])
        saved.append((mat, old, emit))
    _bake_target(obj, image)
    bpy.ops.object.bake(type="EMIT", margin=max(4, size // 128))
    for mat, old, emit in saved:
        tree = mat.node_tree
        tree.nodes.remove(emit)
        if old is not None:
            tree.links.new(old, _output(mat).inputs["Surface"])


def _input_value(name, gray=False):
    def value_of(mat):
        socket = _principled(mat).inputs[name]
        if socket.links:
            return socket.links[0].from_socket
        v = socket.default_value
        if gray:
            return (v, v, v)
        return tuple(v[:3])
    return value_of


def _emission_mask(mat):
    shader = _principled(mat)
    strong = shader.inputs["Emission Strength"].default_value > 0
    return (1.0, 1.0, 1.0) if strong or mat.name in EMISSIVE else (0.0, 0.0, 0.0)


def bake(obj, high, set_name, folder, size):
    """Bakes the five maps of one texture set and returns {map: path}."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    scene.render.bake.use_selected_to_active = False
    paths = {}
    for other in bpy.context.view_layer.objects:
        other.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    for name in MAPS:
        image = bpy.data.images.new(f"{set_name}_{name}", size, size, alpha=False)
        if name != "ColorMap":
            image.colorspace_settings.name = "Non-Color"
        if name == "ColorMap":
            _emit_bake(obj, image, _input_value("Base Color"), size)
        elif name == "RoughnessMap":
            _emit_bake(obj, image, _input_value("Roughness", True), size)
        elif name == "MetalnessMap":
            _emit_bake(obj, image, _input_value("Metallic", True), size)
        elif name == "EmissiveMask":
            _emit_bake(obj, image, _emission_mask, size)
        else:
            scene.cycles.samples = 4
            bake = scene.render.bake
            bake.normal_space = "TANGENT"
            bake.normal_r, bake.normal_g, bake.normal_b = "POS_X", "POS_Y", "POS_Z"  # OpenGL
            if high is not None:
                high.hide_render = False
                high.select_set(True)
                bake.use_selected_to_active = True
                bake.cage_extrusion = 0.06
                bake.max_ray_distance = 0.15
            _bake_target(obj, image)
            bpy.ops.object.bake(type="NORMAL", margin=max(4, size // 128))
            bake.use_selected_to_active = False
            if high is not None:
                high.select_set(False)
            scene.cycles.samples = 1
        path = folder / f"{set_name}_{name}.png"
        image.filepath_raw = str(path)
        image.file_format = "PNG"
        image.save()
        paths[name] = path
    for mat in obj.data.materials:
        node = mat.node_tree.nodes.get("bake_target")
        if node:
            mat.node_tree.nodes.remove(node)
    return paths


def pbr_material(set_name, paths):
    """A material that uses the baked maps, so renders and the glb show the real textures."""
    mat = bpy.data.materials.new(f"PBR_{set_name}")
    mat.use_nodes = True
    tree = mat.node_tree
    shader = _principled(mat)

    def image(name, color=False):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(paths[name]), check_existing=True)
        if not color:
            node.image.colorspace_settings.name = "Non-Color"
        return node

    color = image("ColorMap", True)
    tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    tree.links.new(image("RoughnessMap").outputs["Color"], shader.inputs["Roughness"])
    tree.links.new(image("MetalnessMap").outputs["Color"], shader.inputs["Metallic"])
    normal = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(image("NormalMap").outputs["Color"], normal.inputs["Color"])
    tree.links.new(normal.outputs["Normal"], shader.inputs["Normal"])
    mask = image("EmissiveMask")
    mix = tree.nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    tree.links.new(color.outputs["Color"], mix.inputs[1])
    tree.links.new(mask.outputs["Color"], mix.inputs[2])
    tree.links.new(mix.outputs[0], shader.inputs["Emission Color"])
    shader.inputs["Emission Strength"].default_value = 6.0
    shader.inputs["Coat Weight"].default_value = 0.4
    return mat


def use_material(obj, mat, keep=()):
    """Gives every slot `mat`, except slots whose material is in `keep`."""
    for index, slot in enumerate(obj.data.materials):
        if slot.name not in keep:
            obj.data.materials[index] = mat


# --- Splitting for the game ----------------------------------------------------------------


def split_by(obj, test, name):
    """A copy holding only the faces whose material passes `test`, or None."""
    other = kit.copy(obj, name)
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(other.data)
    mats = other.data.materials
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not test(mats[f.material_index].name)],
                     context="FACES")
    empty = not bm.faces
    bm.to_mesh(other.data)
    bm.free()
    if empty:
        kit.delete(other)
        return None
    used = {mats[p.material_index].name for p in other.data.polygons}
    if len(used) == 1:
        kit.set_material(other, used.pop())
    return other


def describe(obj, material, surface=None, color_map=True):
    data = obj.data
    points = [obj.matrix_world @ v.co for v in data.vertices]
    low = [min(p[i] for p in points) for i in range(3)]
    high = [max(p[i] for p in points) for i in range(3)]
    entry = {
        "mesh": obj.name,
        "material": material,
        "center": to_roblox([(low[i] + high[i]) / 2 for i in range(3)]),
        "size": [round(high[0] - low[0], 5), round(high[2] - low[2], 5),
                 round(high[1] - low[1], 5)],
        "triangles": tris(obj),
    }
    if surface:
        entry["surface"] = surface
        if not color_map:
            entry["colorMap"] = False
    return entry


# --- Studio --------------------------------------------------------------------------------


def studio(samples):
    bw.studio(samples=samples)
    scene = bpy.context.scene
    scene.render.film_transparent = False
    # Speed: stop sampling pixels that have converged, fewer bounces, and let the denoiser
    # clean up.
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.max_bounces = 4
    scene.cycles.use_denoising = True
    scene.render.use_persistent_data = True
    floor = bpy.data.objects["studio_floor"]
    floor.is_shadow_catcher = False
    shader = _principled(floor.data.materials[0])
    shader.inputs["Base Color"].default_value = (0.11, 0.115, 0.125, 1)
    shader.inputs["Roughness"].default_value = 0.35
    back = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    back.inputs[0].default_value = (0.62, 0.66, 0.72, 1)
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 80
    window = _principled(kit.material("Window"))
    window.inputs["Alpha"].default_value = 0.72


def shoot(path, angle, height, distance, target, lens):
    bw.shot(path, angle=angle, height=height, distance=distance, target=target, lens=lens,
            size=(1920, 1080))


# --- One car -------------------------------------------------------------------------------


def build_car(name, module_name, options):
    kit.reset()
    car = importlib.import_module(module_name)
    out = REPO / "exports" / "cars" / name
    textures = out / "textures"
    textures.mkdir(parents=True, exist_ok=True)
    groups, master = car.build()
    # The paint's real colour, so the baked ColorMap and the renders show it.
    bw.repaint(car.PAINT, metallic=0.85, roughness=0.32)
    if car.SHORT == "valkyrie":
        car.weather_paint()

    bundle = {}  # export name -> object
    highs = {}
    for group, objs in groups.items():
        if not objs:
            continue
        obj = merge(objs, group)
        highs[group] = fit_budget(obj, master if group in ("Body", "FrontBumper") else None)
        bundle[group] = obj
    kit.delete(master)

    # One wheel, modelled at the origin facing +X, baked once and copied four times.
    parts, rings = cyber.wheel("wheel", car.WHEEL_STYLE)
    wheel = merge(parts, "Wheel")
    glow = merge(rings, "WheelGlow")
    highs["Wheel"] = fit_budget(wheel)

    sets = {}
    for set_name, obj in list(bundle.items()) + [("Wheel", wheel)]:
        unwrap(obj)
        if options.bake:
            sets[set_name] = bake(obj, highs.get(set_name), f"{name}_{set_name}", textures,
                                  options.size)
    for high in highs.values():
        if high is not None:
            kit.delete(high)

    # --- The game's meshes, split so paint stays paintable and lights are Neon -----------
    manifest = {}
    car_id, front_id, spoiler_id, wheel_id = (car.ID, f"front_{car.SHORT}_stock",
                                              f"spoiler_{car.SHORT}_stock",
                                              f"wheels_{car.SHORT}_stock")
    game = []

    def add(asset, pivot, obj, group):
        entries = manifest.setdefault(asset, {"pivot": to_roblox(pivot), "meshes": []})
        surface = f"{name}_{group}"
        paint = split_by(obj, lambda m: m == "Paint", f"{asset}__{group}Paint")
        if paint:
            entries["meshes"].append(describe(paint, "Paint", surface, color_map=False))
            game.append(paint)
        for mat in sorted({m.name for m in obj.data.materials} & OWN_PART):
            piece = split_by(obj, lambda m, mat=mat: m == mat, f"{asset}__{group}{mat}")
            if piece:
                entries["meshes"].append(describe(piece, mat))
                game.append(piece)
        rest = split_by(obj, lambda m: m != "Paint" and m not in OWN_PART,
                        f"{asset}__{group}Detail")
        if rest:
            counts = {}
            for poly in rest.data.polygons:
                m = rest.data.materials[poly.material_index].name
                counts[m] = counts.get(m, 0) + 1
            main = max(counts, key=counts.get)
            # One material slot, or Studio's importer splits the mesh into a part per slot.
            # Its look comes from the baked maps; the slot only names the fallback style.
            kit.set_material(rest, main)
            entries["meshes"].append(describe(rest, main, surface))
            game.append(rest)

    for group, obj in bundle.items():
        if group == "FrontBumper":
            add(front_id, car.PIVOTS["FrontBumper"], obj, group)
        elif group == "Spoiler":
            add(spoiler_id, car.PIVOTS["Spoiler"], obj, group)
        else:
            add(car_id, (0, 0, 0), obj, group)
    add(wheel_id, (0, 0, 0), wheel, "Wheel")
    add(wheel_id, (0, 0, 0), glow, "Wheel")

    # Apply the baked materials for the review bundle and the renders.
    if options.bake:
        for set_name, obj in list(bundle.items()) + [("Wheel", wheel)]:
            use_material(obj, pbr_material(f"{name}_{set_name}", sets[set_name]),
                         keep={"Window"})

    # Four placed wheels, and the brakes split out for the review bundle.
    brakes = []
    for label, matrix in zip(("Wheel_FL", "Wheel_RL", "Wheel_FR", "Wheel_RR"),
                             car.stock_matrices()):
        for source, suffix in ((wheel, ""), (glow, "Glow")):
            other = kit.copy(source, f"{label}{suffix}")
            other.data.transform(matrix)
            if suffix:
                bundle[f"{label}Glow"] = other
            else:
                bundle[label] = other
        brakes.append(bundle[label])
    # Brakes: faces whose material was Brake or the disc, kept by position: inside the rim.
    calipers = []
    for obj in brakes:
        centre = sum((obj.matrix_world @ v.co for v in obj.data.vertices), Vector()) / max(
            1, len(obj.data.vertices))
        import bmesh

        bm = bmesh.new()
        bm.from_mesh(obj.data)
        inner = [f for f in bm.faces
                 if math.hypot((f.calc_center_median() - centre).y,
                               (f.calc_center_median() - centre).z) < 0.78 * car.WHEEL_DIAMETER
                 / 2.2 and (f.calc_center_median() - centre).x * (1 if centre.x > 0 else -1)
                 < -0.02 * car.WHEEL_DIAMETER]
        piece = bm.copy()
        keep_ids = {f.index for f in inner}
        bmesh.ops.delete(piece, geom=[f for f in piece.faces if f.index not in keep_ids],
                         context="FACES")
        bmesh.ops.delete(bm, geom=inner, context="FACES")
        bm.to_mesh(obj.data)
        data = bpy.data.meshes.new("caliper")
        piece.to_mesh(data)
        for mat in obj.data.materials:
            data.materials.append(mat)
        part = bpy.data.objects.new("caliper", data)
        bpy.context.scene.collection.objects.link(part)
        calipers.append(part)
        bm.free()
        piece.free()
    bundle["BrakeCalipers"] = kit.join(calipers, "BrakeCalipers")

    # --- Export ---------------------------------------------------------------------------
    def select_only(objs):
        for other in bpy.context.view_layer.objects:
            other.select_set(False)
        for obj in objs:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]

    review = [o for k, o in bundle.items() if k != "Wheel"]
    for obj in [wheel, glow] + game:
        obj.hide_render = True
    select_only(review)
    bpy.ops.export_scene.gltf(filepath=str(out / f"{name}.glb"), export_format="GLB",
                              export_yup=True, use_selection=True, export_apply=False)
    bpy.ops.export_scene.fbx(filepath=str(out / f"{name}.fbx"), use_selection=True,
                             axis_forward="-Z", axis_up="Y", path_mode="COPY",
                             embed_textures=False, apply_scale_options="FBX_SCALE_UNITS")
    select_only(game)
    bpy.ops.export_scene.gltf(filepath=str(out / f"{name}_roblox.glb"), export_format="GLB",
                              export_yup=True, use_selection=True, export_apply=False)
    for obj in game + [wheel, glow]:
        kit.delete(obj)

    report = {k: tris(o) for k, o in sorted(bundle.items())}
    for key, count in report.items():
        if count > MAX_TRIANGLES:
            raise RuntimeError(f"{name} {key} has {count} triangles")
    print(f"CAR {name}: " + ", ".join(f"{k} {v}" for k, v in report.items()))
    for asset, entry in manifest.items():
        over = [m for m in entry["meshes"] if m["triangles"] > MAX_TRIANGLES]
        if over:
            raise RuntimeError(f"{asset}: {over[0]['mesh']} is over the limit")
    (out / "triangles.json").write_text(json.dumps(report, indent="\t") + "\n")

    # --- Renders --------------------------------------------------------------------------
    if options.render:
        studio(options.samples)
        folder = REPO / "docs" / "previews" / "cars"
        folder.mkdir(parents=True, exist_ok=True)
        views = {
            "front_3q": (36, 2.4, 25, (0, 0.2, 1.5), 55),
            "rear_3q": (146, 3.2, 25, (0, -0.3, 1.6), 55),
            "detail_closeup": (22, 1.2, 9.5, (car.WHEEL_X * 0.75, car.FRONT_AXLE + 1.1, 1.3), 45),
        }
        for view in options.views.split(","):
            shoot(folder / f"{name}_{view}.jpg", *views[view])
    return manifest


def main():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--only")
    parser.add_argument("--samples", type=int, default=24)
    parser.add_argument("--size", type=int, default=1024)
    parser.add_argument("--no-render", dest="render", action="store_false")
    parser.add_argument("--views", default="front_3q,rear_3q,detail_closeup",
                        help="which previews to render, comma separated")
    parser.add_argument("--no-bake", dest="bake", action="store_false")
    options = parser.parse_args(arguments)

    path = ROOT / "export" / "cars_manifest.json"
    manifest = json.loads(path.read_text()) if path.exists() else {}
    for name, module_name in CARS.items():
        if options.only in (None, name):
            manifest.update(build_car(name, module_name, options))
    path.write_text(json.dumps(dict(sorted(manifest.items())), indent="\t") + "\n")

    # Every texture the game will need, with an empty id until it is uploaded. Ids already
    # recorded are kept.
    ids_path = REPO / "art" / "texture-ids.json"
    ids = json.loads(ids_path.read_text()) if ids_path.exists() else {}
    for asset in manifest.values():
        for mesh in asset["meshes"]:
            if "surface" in mesh:
                for map_name in MAPS[:4]:
                    if map_name == "ColorMap" and mesh.get("colorMap") is False:
                        continue
                    ids.setdefault(f"{mesh['surface']}_{map_name}", "")
    ids_path.write_text(json.dumps(dict(sorted(ids.items())), indent="\t") + "\n")


try:
    main()
except Exception:
    import traceback

    traceback.print_exc()
    sys.exit(1)
