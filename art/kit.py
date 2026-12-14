"""Shared helpers for building game models in Blender from code.

Units are studs. Axes while modelling: +X right, +Y forward (nose), +Z up, ground at Z = 0.
Exported to Roblox this becomes X right, Y up, and the nose toward -Z.

Every object has exactly one material from MATERIALS. Objects of an asset that share a
material are joined into one mesh on export, because each mesh costs a draw call in game.
"""

import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

# name: (hex color, metallic, roughness, emission strength)
MATERIALS = {
    "Paint": ("#1F5FBF", 0.35, 0.22, 0),
    "Glass": ("#0B0F14", 0.0, 0.05, 0),
    "Trim": ("#131517", 0.0, 0.55, 0),
    "Carbon": ("#1A1C20", 0.2, 0.3, 0),
    "Chrome": ("#C9CED3", 1.0, 0.12, 0),
    "Alloy": ("#AEB4BA", 0.9, 0.3, 0),
    "AlloyDark": ("#3A3E44", 0.8, 0.35, 0),
    "Bronze": ("#9A6A35", 0.9, 0.35, 0),
    "Rubber": ("#151617", 0.0, 0.85, 0),
    "Brake": ("#B3181E", 0.1, 0.4, 0),
    "Headlight": ("#E8F4FF", 0.0, 0.1, 3),
    "Taillight": ("#E01B24", 0.0, 0.2, 2),
    "Indicator": ("#F08A1C", 0.0, 0.3, 0.6),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name):
    existing = bpy.data.materials.get(name)
    if existing:
        return existing
    hex_color, metallic, roughness, emission = MATERIALS[name]
    srgb = [int(hex_color[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*linear, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if emission:
        shader.inputs["Emission Color"].default_value = (*linear, 1)
        shader.inputs["Emission Strength"].default_value = emission
    return mat


# --- Creating objects -------------------------------------------------------------------


def mesh(name, verts, faces, mat):
    """An object from raw vertices and faces, with normals made consistent."""
    data = bpy.data.meshes.new(name)
    data.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    data.materials.append(material(mat))
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(data)
    bm.free()
    return obj


def box(name, x, y, z, mat, bevel=0.0, segments=2):
    """A box from (min, max) extents on each axis."""
    verts = [(a, b, c) for a in x for b in y for c in z]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    obj = mesh(name, verts, faces, mat)
    return round_edges(obj, bevel, segments) if bevel else obj


def prism(name, points, axis, low, high, mat):
    """Extrudes a 2D outline along `axis`. Points are the other two axes in XYZ order."""
    def place(point, depth):
        coords = list(point)
        coords.insert("XYZ".index(axis), depth)
        return coords

    count = len(points)
    verts = [place(p, low) for p in points] + [place(p, high) for p in points]
    faces = [tuple(range(count)), tuple(range(count, 2 * count))]
    faces += [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
    return mesh(name, verts, faces, mat)


def cylinder(name, center, radius, width, mat, axis="X", sides=48):
    ring = [
        (math.cos(2 * math.pi * i / sides) * radius, math.sin(2 * math.pi * i / sides) * radius)
        for i in range(sides)
    ]
    obj = prism(name, ring, axis, -width / 2, width / 2, mat)
    obj.data.transform(Matrix.Translation(center))
    return obj


def revolve(name, profile, mat, sides=48):
    """Spins a closed (x, radius) outline around the X axis: tires, rims, hubs, pipes."""
    count = len(profile)
    verts = [
        (x, r * math.cos(2 * math.pi * s / sides), r * math.sin(2 * math.pi * s / sides))
        for s in range(sides)
        for x, r in profile
    ]
    faces = [
        (s * count + i, s * count + (i + 1) % count,
         (s + 1) % sides * count + (i + 1) % count, (s + 1) % sides * count + i)
        for s in range(sides)
        for i in range(count)
    ]
    return mesh(name, verts, faces, mat)


def loft(name, sections, mat, closed_ends=True):
    """Skins a list of equal-length 3D loops."""
    count = len(sections[0])
    verts = [v for section in sections for v in section]
    faces = [
        (s * count + i, s * count + (i + 1) % count,
         (s + 1) * count + (i + 1) % count, (s + 1) * count + i)
        for s in range(len(sections) - 1)
        for i in range(count)
    ]
    if closed_ends:
        faces += [tuple(range(count)), tuple(range(len(verts) - count, len(verts)))]
    return mesh(name, verts, faces, mat)


# --- Changing objects -------------------------------------------------------------------


def _apply(obj, modifier_type, **settings):
    modifier = obj.modifiers.new("step", modifier_type)
    for key, value in settings.items():
        setattr(modifier, key, value)
    graph = bpy.context.evaluated_depsgraph_get()
    graph.update()
    result = bpy.data.meshes.new_from_object(obj.evaluated_get(graph))
    obj.modifiers.clear()
    old, obj.data = obj.data, result
    bpy.data.meshes.remove(old)
    return obj


def copy(obj, name=None):
    other = obj.copy()
    other.data = obj.data.copy()
    other.name = name or obj.name
    bpy.context.scene.collection.objects.link(other)
    return other


def delete(*objs):
    for obj in objs:
        bpy.data.objects.remove(obj, do_unlink=True)


def set_material(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(material(mat))
    obj.data.polygons.foreach_set("material_index", [0] * len(obj.data.polygons))
    return obj


def transform(obj, matrix):
    obj.data.transform(matrix)
    if matrix.determinant() < 0:
        obj.data.flip_normals()
    return obj


def mirrored(obj, name=None):
    """A copy on the other side of the car."""
    return transform(copy(obj, name), Matrix.Scale(-1, 4, (1, 0, 0)))


def subdivide(obj, levels):
    return _apply(obj, "SUBSURF", levels=levels, render_levels=levels)


def round_edges(obj, width, segments=2, angle=30):
    return _apply(obj, "BEVEL", width=width, segments=segments, limit_method="ANGLE",
                  angle_limit=math.radians(angle))


def reduce(obj, ratio):
    return _apply(obj, "DECIMATE", ratio=ratio)


def volume(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    result = abs(bm.calc_volume())
    bm.free()
    return result


def _boolean(obj, cutter, operation):
    """Cuts with a check: Blender's solver sometimes returns garbage without an error.

    The result keeps the cutter's material on faces that came from the cutter.
    """
    before = volume(obj)
    size = max(before, volume(cutter))
    for attempt in range(8):
        # A tiny nudge is enough to get past the coincidences that upset the solver.
        nudge = Vector((0.0007, -0.0011, 0.0005)) * attempt * (-1) ** attempt
        tool = copy(cutter, "tool")
        tool.data.transform(Matrix.Translation(nudge))
        results = {}
        for kind in ("DIFFERENCE", "INTERSECT"):
            trial = copy(obj, "trial")
            _apply(trial, "BOOLEAN", object=tool, operation=kind,
                   solver="EXACT" if attempt % 2 else "MANIFOLD", material_mode="TRANSFER")
            results[kind] = trial
        pieces = sum(volume(trial) for trial in results.values())
        good = abs(pieces - before) < size * 0.002 + 1e-4
        if good:
            old, obj.data = obj.data, results[operation].data.copy()
            bpy.data.meshes.remove(old)
        delete(tool, *results.values())
        if good:
            return obj
    raise RuntimeError(f"could not cut {obj.name} with {cutter.name}")


def subtract(obj, *cutters):
    for cutter in cutters:
        _boolean(obj, cutter, "DIFFERENCE")
    return obj


def intersect(obj, cutter):
    return _boolean(obj, cutter, "INTERSECT")


def deform(obj, move):
    """`move(points)` takes and returns an N x 3 numpy array of vertex positions."""
    count = len(obj.data.vertices)
    points = np.empty(count * 3)
    obj.data.vertices.foreach_get("co", points)
    moved = move(points.reshape(count, 3).copy())
    obj.data.vertices.foreach_set("co", moved.ravel())
    obj.data.update()
    return obj


def separate_materials(obj):
    """Splits an object into one object per material, which export needs."""
    pieces = []
    for index, mat in enumerate(obj.data.materials):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.delete(
            bm, geom=[f for f in bm.faces if f.material_index != index], context="FACES")
        if bm.faces:
            for face in bm.faces:
                face.material_index = 0
            data = bpy.data.meshes.new(f"{obj.name}_{mat.name}")
            bm.to_mesh(data)
            data.materials.append(mat)
            piece = bpy.data.objects.new(data.name, data)
            bpy.context.scene.collection.objects.link(piece)
            pieces.append(piece)
        bm.free()
    delete(obj)
    return pieces


def shade(obj, angle=35, reference=None, tolerance=0.004):
    """Smooth shading with hard edges above `angle` degrees.

    Pass the uncut surface as `reference` to copy its normals, which hides the shading
    marks that cutting a curved surface leaves behind.
    """
    data = obj.data
    data.polygons.foreach_set("use_smooth", [True] * len(data.polygons))
    data.set_sharp_from_angle(angle=math.radians(angle))
    if reference:
        source = bmesh.new()
        source.from_mesh(reference.data)
        bmesh.ops.triangulate(source, faces=source.faces)
        source.normal_update()
        source.faces.ensure_lookup_table()
        tree = BVHTree.FromBMesh(source)
        normals = [Vector(n.vector) for n in data.corner_normals]
        for polygon in data.polygons:
            for loop in polygon.loop_indices:
                point = data.vertices[data.loops[loop].vertex_index].co
                hit, _, index, distance = tree.find_nearest(point)
                if hit is None or distance > tolerance:
                    continue
                corners = source.faces[index].verts
                smooth = _blend(hit, corners)
                if smooth.dot(polygon.normal) > 0.75:
                    normals[loop] = smooth
        data.normals_split_custom_set(normals)
        source.free()
    return obj


def _blend(point, corners):
    a, b, c = (v.co for v in corners)
    area = (b - a).cross(c - a).length
    if area < 1e-9:
        return corners[0].normal.copy()
    weights = (
        (b - point).cross(c - point).length / area,
        (c - point).cross(a - point).length / area,
        (a - point).cross(b - point).length / area,
    )
    return sum((v.normal * w for v, w in zip(corners, weights)), Vector()).normalized()


# --- Output -----------------------------------------------------------------------------


def triangles(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def join(objs, name):
    if len(objs) == 1:
        objs[0].name = name
        return objs[0]
    with bpy.context.temp_override(
        active_object=objs[0], object=objs[0], selected_objects=objs,
        selected_editable_objects=objs):
        bpy.ops.object.join()
    objs[0].name = name
    return objs[0]


def finish_asset(asset_id, objs):
    """Joins an asset's objects by material. Returns {material: object}."""
    groups = {}
    for obj in objs:
        groups.setdefault(obj.data.materials[0].name, []).append(obj)
    return {mat: join(group, f"{asset_id}__{mat}") for mat, group in groups.items()}


def render(path, target=(0, 0, 1.6), angle=35, height=2.2, distance=24, lens=60,
           size=(1200, 700)):
    """Renders everything visible. `angle` is degrees from the nose, toward the right side."""
    scene = bpy.context.scene
    for old in [o for o in scene.objects if o.name.startswith("studio_")]:
        delete(old)
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.view_settings.view_transform = "AgX"

    world = scene.world or bpy.data.worlds.new("studio")
    scene.world = world
    world.use_nodes = True
    back = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    back.inputs[0].default_value = (0.35, 0.37, 0.4, 1)
    back.inputs[1].default_value = 0.6

    target = Vector(target)
    turn = math.radians(angle)
    eye = target + Vector((math.sin(turn) * distance, math.cos(turn) * distance, height))
    camera = bpy.data.objects.new("studio_camera", bpy.data.cameras.new("studio_camera"))
    camera.data.lens = lens
    camera.location = eye
    camera.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(camera)
    scene.camera = camera

    for index, (x, y, z, sx, sy, power) in enumerate(
        [(0, 0, 14, 4, 18, 1500), (14, 8, 7, 3, 12, 700), (-14, 4, 7, 3, 12, 700),
         (0, -16, 6, 10, 3, 600), (0, 18, 6, 10, 3, 500)]):
        data = bpy.data.lights.new(f"studio_light{index}", "AREA")
        data.shape, data.size, data.size_y, data.energy = "RECTANGLE", sx, sy, power
        light = bpy.data.objects.new(data.name, data)
        light.location = (x, y, z)
        light.rotation_euler = (Vector((0, 0, 1)) - light.location).to_track_quat(
            "-Z", "Y").to_euler()
        scene.collection.objects.link(light)

    floor = bpy.data.meshes.new("studio_floor")
    floor.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
    floor.materials.append(material("Trim"))
    scene.collection.objects.link(bpy.data.objects.new("studio_floor", floor))
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
