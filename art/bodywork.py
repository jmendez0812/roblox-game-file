"""Shared helpers for the detailed cars: smooth body surfaces, mesh grilles, interiors and a
studio for judging paint.

This is separate from kit.py because the approved Hoshi RS is fingerprinted with kit.py, so a
change there sends it back to review.
"""

import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import kit
from models.hoshi import both, cut, grown, inset, keep, line, shaded  # noqa: F401

# Windows you can see through, and the seats behind them.
kit.MATERIALS.setdefault("Window", ("#10161C", 0.0, 0.03, 0))
kit.MATERIALS.setdefault("Leather", ("#8E2A1E", 0.0, 0.5, 0))

MIRROR = Matrix.Scale(-1, 4, (1, 0, 0))


# --- Curves and surfaces ----------------------------------------------------------------


def curve(table):
    """A smooth function through {position: value} that never overshoots its points."""
    xs = np.array(sorted(table), float)
    ys = np.array([table[x] for x in sorted(table)], float)
    steps = np.diff(xs)
    slopes = np.diff(ys) / steps
    tangent = np.zeros(len(xs))
    tangent[0], tangent[-1] = slopes[0], slopes[-1]
    for i in range(1, len(xs) - 1):
        if slopes[i - 1] * slopes[i] > 0:
            a, b = 2 * steps[i] + steps[i - 1], steps[i] + 2 * steps[i - 1]
            tangent[i] = (a + b) / (a / slopes[i - 1] + b / slopes[i])

    def value(x):
        x = min(max(x, xs[0]), xs[-1])
        i = min(max(int(np.searchsorted(xs, x)) - 1, 0), len(xs) - 2)
        t = (x - xs[i]) / steps[i]
        return float(
            ys[i] * (1 + 2 * t) * (1 - t) ** 2 + tangent[i] * steps[i] * t * (1 - t) ** 2
            + ys[i + 1] * t * t * (3 - 2 * t) + tangent[i + 1] * steps[i] * t * t * (t - 1))

    return value


def smoothstep(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def shell(name, halves, creases, rows=3, bulge=0.0, levels=2):
    """A closed, symmetric body from half cross sections, nose to tail.

    Each half section runs from the bottom centre (x = 0) to the top centre (x = 0) with an even
    number of points, so each end closes with a grid that keeps the bumper's curve.
    `creases` maps a point's index to how sharp the line along the car is there.
    """
    count = len(halves[0])
    loop = 2 * count - 2
    verts, faces = [], []
    for half in halves:
        verts += [tuple(p) for p in half] + [(-x, y, z) for x, y, z in half[-2:0:-1]]
    for s in range(len(halves) - 1):
        for i in range(loop):
            j = (i + 1) % loop
            faces.append((s * loop + i, s * loop + j, (s + 1) * loop + j, (s + 1) * loop + i))

    columns = count // 2
    for start, sign in ((0, 1), ((len(halves) - 1) * loop, -1)):
        # Columns run from one side to the other. Each joins a low point to the one above it.
        pairs = [(loop - i if i else 0, (count - 1) + i) for i in range(columns - 1, 0, -1)]
        pairs += [(i, count - 1 - i) for i in range(columns)]
        grid = []
        for index, (low, high) in enumerate(pairs):
            if index in (0, len(pairs) - 1):
                # The outermost column is an edge the sides already use, so it is not divided.
                grid.append([start + low, start + high])
                continue
            a, b = Vector(verts[start + low]), Vector(verts[start + high])
            column = [start + low]
            for row in range(1, rows + 1):
                t = row / (rows + 1)
                point = a.lerp(b, t)
                point.y += sign * bulge * 4 * t * (1 - t)
                verts.append(tuple(point))
                column.append(len(verts) - 1)
            grid.append(column + [start + high])
        for left, right in zip(grid, grid[1:]):
            if len(left) == len(right):
                for row in range(rows + 1):
                    faces.append((left[row], right[row], right[row + 1], left[row + 1]))
            else:
                faces.append((*left, *reversed(right)))

    cage = kit.mesh(name, verts, faces, "Paint")
    sharp = {}
    for s in range(1, len(halves) - 1):
        for i, strength in creases.items():
            for k in {i, (loop - i) % loop}:
                sharp[frozenset((s * loop + k, (s + 1) * loop + k))] = strength
    keys = {tuple(round(c, 4) for c in v): i for i, v in enumerate(verts)}
    place = [keys[tuple(round(c, 4) for c in v.co)] for v in cage.data.vertices]
    layer = cage.data.attributes.new("crease_edge", "FLOAT", "EDGE")
    for index, edge in enumerate(cage.data.edges):
        a, b = edge.vertices
        layer.data[index].value = sharp.get(frozenset((place[a], place[b])), 0)
    return kit.subdivide(cage, levels)


class Surface:
    """Finds points on a finished body, so details can follow it."""

    def __init__(self, obj):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        self.tree = BVHTree.FromBMesh(bm)
        bm.free()

    def _hit(self, start, way):
        hit = self.tree.ray_cast(Vector(start), Vector(way))[0]
        if hit is None:
            raise ValueError(f"nothing at {start} toward {way}")
        return hit

    def front(self, x, z):
        return self._hit((x, 20, z), (0, -1, 0)).y

    def rear(self, x, z):
        return self._hit((x, -20, z), (0, 1, 0)).y

    def side(self, y, z):
        return self._hit((20, y, z), (-1, 0, 0)).x

    def top(self, x, y):
        return self._hit((x, y, 20), (0, 0, -1)).z


# --- Parts of cars ------------------------------------------------------------------------


def arch(axle, height, radius, square=2.0, start=-14, end=194, steps=24):
    """Points (y, z) around a wheel arch. `square` above 2 flattens the top and sides."""
    points = []
    for step in range(steps + 1):
        angle = math.radians(start + (end - start) * step / steps)
        c, s = math.cos(angle), math.sin(angle)
        size = radius / (abs(c) ** square + abs(s) ** square) ** (1 / square)
        points.append((axle + c * size, height + s * size))
    return points


def mirror_all(objs):
    return objs + [kit.mirrored(o) for o in objs]


def rounded(points, radius, steps=3):
    """A closed 2D outline with rounded corners."""
    result = []
    for i, point in enumerate(points):
        corner = Vector(point)
        before = Vector(points[i - 1]) - corner
        after = Vector(points[(i + 1) % len(points)]) - corner
        a = corner + before.normalized() * min(radius, before.length * 0.45)
        b = corner + after.normalized() * min(radius, after.length * 0.45)
        for step in range(steps + 1):
            t = step / steps
            result.append(tuple(a * (1 - t) ** 2 + corner * 2 * t * (1 - t) + b * t * t))
    return result


def patch(source, depth, outline, axis, low, high, mat):
    """The part of a surface inside an outline, set `depth` below it."""
    piece = inset(source, depth, mat) if depth else kit.set_material(kit.copy(source), mat)
    keep(piece, kit.prism("outline", outline, axis, low, high, mat))
    return piece


def _inside(point, outline):
    x, y = point
    result = False
    for (ax, ay), (bx, by) in zip(outline, outline[1:] + outline[:1]):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            result = not result
    return result


def _trim(a, b, a_inside, outline, past=0.03):
    """Shortens a segment that crosses an outline so that it ends `past` it."""
    start, end = (Vector(a), Vector(b)) if a_inside else (Vector(b), Vector(a))
    low, high = 0.0, 1.0
    for _ in range(8):
        middle = (low + high) / 2
        if _inside(start.lerp(end, middle), outline):
            low = middle
        else:
            high = middle
    reach = min(1.0, high + past / (end - start).length)
    return tuple(start), tuple(start.lerp(end, reach))


def honeycomb(outline, depth_at, width=0.34, height=0.22, bar=0.022, depth=0.12, mat="Trim",
              axis="Y", sign=1):
    """An open hexagonal mesh. It ends just past `outline`, inside the solid body around it.

    `depth_at(a, b)` is where the front of the mesh is for a point of the outline, and `sign` is
    the direction it faces.
    """
    xs, ys = [p[0] for p in outline], [p[1] for p in outline]
    middle = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    columns = int((max(xs) - min(xs)) / width) + 3
    rows = int((max(ys) - min(ys)) / (height * 0.75)) + 3
    edges = {}
    for row in range(-rows, rows + 1):
        for column in range(-columns, columns + 1):
            cx = middle[0] + (column + (row % 2) * 0.5) * width
            cy = middle[1] + row * height * 0.75
            ring = [(cx, cy + height / 2), (cx + width / 2, cy + height / 4),
                    (cx + width / 2, cy - height / 4), (cx, cy - height / 2),
                    (cx - width / 2, cy - height / 4), (cx - width / 2, cy + height / 4)]
            for a, b in zip(ring, ring[1:] + ring[:1]):
                inside = _inside(a, outline), _inside(b, outline)
                if any(inside):
                    key = frozenset(tuple(round(c, 3) for c in p) for p in (a, b))
                    edges[key] = (a, b) if all(inside) else _trim(a, b, inside[0], outline)

    verts, faces = [], []
    for a, b in edges.values():
        way = (Vector(b) - Vector(a)).normalized() * bar / 2
        across = Vector((-way.y, way.x))
        base = len(verts)
        for p, along in ((Vector(a), -way), (Vector(b), way)):
            for side in (-1, 1):
                for back in (0, 1):
                    q = p + along * 0.4 + across * side * (1 if back else 0.55)
                    verts.append((q.x, depth_at(p.x, p.y) - sign * (back * depth), q.y))
        faces += [(base, base + 2, base + 6, base + 4), (base, base + 4, base + 5, base + 1),
                  (base + 2, base + 3, base + 7, base + 6)]
    data = bpy.data.meshes.new("honeycomb")
    data.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("honeycomb", data)
    bpy.context.scene.collection.objects.link(obj)
    data.materials.append(kit.material(mat))
    # Bars are open at the back, so each face is turned outward by hand.
    flip = [p.index for p in data.polygons if not _faces_out(p, data, sign)]
    for index in flip:
        data.polygons[index].flip()
    if axis == "X":
        obj.data.transform(Matrix(((0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))))
        obj.data.flip_normals()
    data.update()
    return obj


def _faces_out(polygon, data, sign):
    bar = polygon.index // 3 * 8
    centre = sum((data.vertices[bar + i].co for i in range(8)), Vector()) / 8
    return polygon.normal.dot(polygon.center - centre) > 0


def sheet(name, outline, axis, low, high, mat, bevel=0.0):
    obj = kit.prism(name, outline, axis, low, high, mat)
    return kit.round_edges(obj, bevel, 1, 40) if bevel else obj


def tube(name, path, radius, mat, sides=10, closed=False):
    """A round bar along 3D points, with mitred corners."""
    points = [Vector(p) for p in path]
    count = len(points)
    sections = []
    for i, point in enumerate(points):
        before = points[i - 1] if i or closed else None
        after = points[(i + 1) % count] if i < count - 1 or closed else None
        way = Vector()
        if before is not None:
            way += (point - before).normalized()
        if after is not None:
            way += (after - point).normalized()
        way.normalize()
        up = Vector((0, 0, 1)) if abs(way.z) < 0.9 else Vector((0, 1, 0))
        right = way.cross(up).normalized()
        top = right.cross(way).normalized()
        sections.append([point + (right * math.cos(a) + top * math.sin(a)) * radius
                         for a in (2 * math.pi * k / sides for k in range(sides))])
    if closed:
        sections.append(sections[0])
    return kit.loft(name, sections, mat, not closed)


def bend(points, radius, steps=4):
    """Rounds the corners of a 3D path."""
    points = [Vector(p) for p in points]
    result = [points[0]]
    for a, corner, b in zip(points, points[1:], points[2:]):
        start = corner + (a - corner).normalized() * min(radius, (a - corner).length * 0.45)
        end = corner + (b - corner).normalized() * min(radius, (b - corner).length * 0.45)
        for step in range(steps + 1):
            t = step / steps
            result.append(start * (1 - t) ** 2 + corner * 2 * t * (1 - t) + end * t * t)
    return result + [points[-1]]


def exhaust_tip(x, y, z, radius, mat, squash=1.0, length=0.7, sides=20):
    """A rolled-edge tip whose mouth is at `y`, facing the rear."""
    profile = [(-length, radius * 0.92), (-0.04, radius), (0, radius - 0.012),
               (-0.015, radius - 0.04), (-length * 0.8, radius - 0.06), (-length * 0.8, 0.004),
               (-length, 0.004)]
    tip = kit.revolve("tip", profile, mat, sides)
    return kit.transform(tip, Matrix.Translation((x, y, z))
                         @ Matrix.Diagonal((1 / squash, 1, squash, 1))
                         @ Matrix.Rotation(math.radians(-90), 4, "Z"))


def seat(x, y, z, scale=1.0, mat="Leather"):
    """A sports seat facing the nose. `z` is the cushion's height."""
    back = []
    for t, width, depth, lean in ((0.0, 0.5, 0.2, 0.0), (0.25, 0.56, 0.2, -0.05),
                                  (0.62, 0.52, 0.17, -0.16), (0.8, 0.34, 0.14, -0.22),
                                  (0.86, 0.27, 0.13, -0.24), (1.08, 0.25, 0.12, -0.3),
                                  (1.16, 0.18, 0.08, -0.32)):
        height = t * 1.35
        # The bolsters reach forward of the middle.
        back.append([(-width, lean + depth * 0.9, height), (-width * 0.62, lean + depth * 0.35, height),
                     (width * 0.62, lean + depth * 0.35, height), (width, lean + depth * 0.9, height),
                     (width, lean - depth * 0.3, height), (width * 0.6, lean - depth * 0.6, height),
                     (-width * 0.6, lean - depth * 0.6, height), (-width, lean - depth * 0.3, height)])
    parts = [kit.loft("seat_back", back, mat)]
    cushion = []
    for along, width, top in ((0.0, 0.5, 0.06), (0.5, 0.54, 0.08), (1.0, 0.5, 0.14), (1.12, 0.44, 0.06)):
        cushion.append([(-width, along, top + 0.12), (-width * 0.65, along, top),
                        (width * 0.65, along, top), (width, along, top + 0.12),
                        (width, along, -0.25), (-width, along, -0.25)])
    parts.append(kit.loft("seat_cushion", cushion, mat))
    place = Matrix.Translation((x, y, z)) @ Matrix.Scale(scale, 4)
    return [kit.transform(p, place) for p in parts]


def steering_wheel(x, y, z, radius=0.36):
    ring = [(math.sin(a) * radius, 0, math.cos(a) * radius)
            for a in (2 * math.pi * k / 16 for k in range(16))]
    parts = [tube("wheel_ring", ring, 0.04, "Trim", 6, True),
             kit.box("wheel_hub", (-radius, radius), (-0.02, 0.03), (-0.07, 0.07), "Trim"),
             kit.box("wheel_column", (-0.07, 0.07), (0, 0.6), (-0.07, 0.07), "Trim")]
    place = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(-22), 4, "X")
    return [kit.transform(p, place) for p in parts]


def finish(obj, reference=None, ratio=1.0):
    """Splits by material and shades. Paint copies the uncut surface's normals, which also hides
    the lost detail when `ratio` removes triangles."""
    pieces = kit.separate_materials(obj)
    for piece in pieces:
        painted = piece.data.materials[0].name == "Paint"
        if painted and ratio < 1:
            kit.reduce(piece, ratio)
        kit.shade(piece, 32, reference if painted else None, 0.02 if ratio < 1 else 0.004)
    return pieces


# --- Studio -----------------------------------------------------------------------------------


def _emitter(name, center, size, strength, toward=(0, 0, 1.5)):
    data = bpy.data.meshes.new(name)
    w, h = size[0] / 2, size[1] / 2
    data.from_pydata([(-w, -h, 0), (w, -h, 0), (w, h, 0), (-w, h, 0)], [], [(0, 1, 2, 3)])
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    glow = tree.nodes.new("ShaderNodeEmission")
    glow.inputs[1].default_value = strength
    tree.links.new(glow.outputs[0], out.inputs[0])
    data.materials.append(mat)
    obj = bpy.data.objects.new(name, data)
    obj.location = center
    obj.rotation_euler = (Vector(toward) - Vector(center)).to_track_quat("-Z", "Y").to_euler()
    obj.visible_camera = False
    bpy.context.scene.collection.objects.link(obj)


def studio(paint="#C2C7CC", samples=48):
    """Soft boxes around the car and only its shadow below it. Call once per scene.

    Renders are transparent, so they can be placed on any background.
    """
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    try:
        options = bpy.context.preferences.addons["cycles"].preferences
        for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI"):
            try:
                options.compute_device_type = kind
            except TypeError:
                continue
            options.get_devices()
            if any(d.type == kind for d in options.devices):
                for device in options.devices:
                    device.use = device.type == kind
                scene.cycles.device = "GPU"
                break
    except KeyError:
        pass
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = 0.3
    world = bpy.data.worlds.new("studio_world")
    scene.world = world
    world.use_nodes = True
    back = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    back.inputs[0].default_value = (0.8, 0.83, 0.87, 1)
    back.inputs[1].default_value = 0.55
    _emitter("studio_top", (0, 0, 13), (7, 20), 3.2)
    _emitter("studio_left", (-15, 4, 5), (18, 5), 2.2)
    _emitter("studio_right", (15, 6, 5), (18, 5), 2.6)
    _emitter("studio_back", (0, -18, 7), (14, 4), 2.0)
    floor = bpy.data.meshes.new("studio_floor")
    floor.from_pydata([(-400, -400, 0), (400, -400, 0), (400, 400, 0), (-400, 400, 0)], [], [(0, 1, 2, 3)])
    mat = bpy.data.materials.new("studio_floor")
    mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (0.5, 0.52, 0.54, 1)
    shader.inputs["Roughness"].default_value = 0.6
    floor.materials.append(mat)
    ground = bpy.data.objects.new("studio_floor", floor)
    ground.is_shadow_catcher = True
    scene.collection.objects.link(ground)
    scene.render.film_transparent = True
    repaint(paint)
    window = kit.material("Window")
    shader = next(n for n in window.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Alpha"].default_value = 0.38


def repaint(hex_color, metallic=0.5, roughness=0.2):
    srgb = [int(hex_color[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    shader = next(n for n in kit.material("Paint").node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*linear, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Coat Weight"].default_value = 0.6


def shot(path, angle=38, height=3.2, distance=26, target=(0, 0, 1.75), lens=62, size=(1280, 720)):
    """`angle` is degrees from the nose toward the car's right (+X) side."""
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = size
    target = Vector(target)
    turn = math.radians(angle)
    eye = target + Vector((math.sin(turn) * distance, math.cos(turn) * distance, height))
    camera = scene.camera
    if camera is None:
        camera = bpy.data.objects.new("studio_camera", bpy.data.cameras.new("studio_camera"))
        scene.collection.objects.link(camera)
        scene.camera = camera
    camera.data.lens = lens
    camera.location = eye
    camera.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
    # Blender reads a relative path as relative to the drive, not to the current folder.
    scene.render.filepath = str(path.resolve())
    bpy.ops.render.render(write_still=True)


VIEWS = {
    "front": {"angle": 36, "height": 2.6},
    "side": {"angle": 90, "height": 0.6, "distance": 30},
    "rear": {"angle": 146, "height": 3.8},
    "nose": {"angle": 8, "height": 1.2},
}


def leave_car(assets, parts):
    """Leaves one complete car in the scene. `parts` is [(asset id, matrix or None)]."""
    joined = {asset_id: list(kit.finish_asset(asset_id, asset["objects"]).values())
              for asset_id, asset in assets.items()}
    for number, (asset_id, matrix) in enumerate(parts):
        for obj in joined[asset_id]:
            other = obj.copy()
            other.name = f"{obj.name}_{number}"
            bpy.context.scene.collection.objects.link(other)
            other.matrix_world = matrix or Matrix()
    kit.delete(*(obj for objects in joined.values() for obj in objects))


def preview_looks(folder, name, assets, looks, look, views=None, only=None, size=(1280, 720),
                  samples=48):
    """Renders complete cars. `look(key)` gives the paint and [(asset id, matrix or None)]."""
    from models import more_wheels, spoilers, wheels

    everything = assets | wheels.build() | more_wheels.build() | spoilers.build()
    joined = {}
    for asset_id, asset in everything.items():
        joined[asset_id] = list(kit.finish_asset(asset_id, asset["objects"]).values())
        for obj in joined[asset_id]:
            obj.hide_render = True
    for asset_id in assets:
        count = sum(kit.triangles(o) for o in joined[asset_id])
        print(f"SIZE {asset_id}: {len(joined[asset_id])} meshes, {count} triangles")
    studio(samples=samples)
    for key in looks:
        if only and key not in only:
            continue
        paint, parts = look(key)
        repaint(paint)
        shown = []
        for asset_id, matrix in parts:
            for obj in joined[asset_id]:
                other = obj.copy()
                bpy.context.scene.collection.objects.link(other)
                other.matrix_world = matrix or Matrix()
                other.hide_render = False
                shown.append(other)
        total = sum(kit.triangles(o) for o in shown)
        print(f"LOOK {name} {key}: {len(shown)} meshes, {total} triangles")
        for view, options in (views or VIEWS).items():
            shot(folder / f"{name}_{key}_{view}.png", size=size, **options)
        for obj in shown:
            bpy.data.objects.remove(obj)
