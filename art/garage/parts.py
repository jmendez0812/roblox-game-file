"""Building blocks for workshop furniture, with UVs on the trim sheet.

Axes are the garage's prop space: +X right, front toward -Y, back (the wall) toward +Y, floor at Z 0.
"""

import math

import bmesh
import bpy
import kit
from garage.sheet import INSET, SHEET, STRIPS
from mathutils import Matrix, Vector

kit.MATERIALS.setdefault("Workshop", ("#3A3D42", 0.6, 0.5, 0))
kit.MATERIALS.setdefault("Light", ("#ECF4FF", 0.0, 0.3, 14))

BEVEL = 0.02


def _uv_strip(obj, strip):
    """Maps each face of an axis-aligned mesh onto `strip`: longest side along U, width across it."""
    bottom, top = STRIPS[strip]
    height = top - bottom
    data = obj.data
    layer = data.uv_layers[0] if data.uv_layers else data.uv_layers.new(name="UVMap")
    layer.name = "UVMap"
    for polygon in data.polygons:
        points = [data.vertices[data.loops[i].vertex_index].co for i in polygon.loop_indices]
        normal = [abs(c) for c in polygon.normal]
        facing = normal.index(max(normal))
        spans = []
        for axis in range(3):
            if axis != facing:
                values = [p[axis] for p in points]
                spans.append((max(values) - min(values), axis, min(values)))
        (length, along, along_low), (width, across, across_low) = sorted(spans, reverse=True)
        for index, p in zip(polygon.loop_indices, points):
            u = (p[along] - along_low) / max(SHEET, length)
            part = (p[across] - across_low) / max(width, 1e-6)
            if width >= height * 0.5:
                v = bottom + INSET + part * (height - 2 * INSET)
            else:
                # Too thin for the whole strip: use its worn edge at the true scale.
                v = bottom + INSET + part * width
            layer.data[index].uv = (u, v / SHEET)


def _slice(obj, axis, step):
    """Cuts a wide panel into rows, so each row fits a strip."""
    values = [v.co[axis] for v in obj.data.vertices]
    low, high = min(values), max(values)
    rows = max(1, round((high - low) / step))
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    way = Vector([1.0 if i == axis else 0.0 for i in range(3)])
    for row in range(1, rows):
        point = way * (low + (high - low) * row / rows)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=point,
                               plane_no=way)
    bm.to_mesh(obj.data)
    bm.free()


def box(x, y, z, strip="steel", bevel=BEVEL, rows=None):
    """A box from (min, max) on each axis. `rows` is the axis to slice a wide panel along."""
    obj = kit.box("part", sorted(x), sorted(y), sorted(z), "Workshop")
    thin = min(abs(a[1] - a[0]) for a in (x, y, z))
    if bevel and thin > bevel * 2.5:
        kit.round_edges(obj, bevel, 1)
    if rows is not None:
        _slice(obj, rows, STRIPS[strip][1] - STRIPS[strip][0])
    _uv_strip(obj, strip)
    obj["strip"] = strip  # So resized() can map it again at its new size.
    return kit.shade(obj, 50)


def centered(x, y, z, w, d, h, strip="steel", bevel=BEVEL, rows=None):
    return box((x - w / 2, x + w / 2), (y - d / 2, y + d / 2), (z - h / 2, z + h / 2), strip, bevel,
               rows)


def strut(a, b, width, depth, strip="beam", bevel=0.0):
    """A flat bar between two points. `width` is across the plane that holds the bar and Z."""
    a, b = Vector(a), Vector(b)
    length = (b - a).length
    obj = kit.box("part", (-length / 2, length / 2), (-depth / 2, depth / 2),
                  (-width / 2, width / 2), "Workshop")
    if bevel:
        kit.round_edges(obj, bevel, 1)
    _uv_strip(obj, strip)
    way = (b - a).normalized()
    side = way.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 1e-4 else Vector((0, 1, 0))
    up = side.cross(way)
    turn = Matrix((way, -side, up)).transposed().to_4x4()
    return kit.transform(kit.shade(obj, 50), Matrix.Translation((a + b) / 2) @ turn)


def rod(a, b, radius, strip="metal", sides=8):
    """A round bar between two points."""
    a, b = Vector(a), Vector(b)
    length = (b - a).length
    obj = kit.cylinder("part", (0, 0, 0), radius, length, "Workshop", "X", sides)
    bottom, top = STRIPS[strip]
    layer = obj.data.uv_layers.new(name="UVMap")
    for polygon in obj.data.polygons:
        cap = abs(polygon.normal.x) > 0.9
        for place, index in enumerate(polygon.loop_indices):
            p = obj.data.vertices[obj.data.loops[index].vertex_index].co
            if cap:
                u, v = (p.y + radius) / SHEET, bottom + INSET + (p.z + radius) * 0.5
            else:
                angle = math.atan2(p.z, p.y) / (2 * math.pi) + 0.5
                middle = math.atan2(polygon.center.z, polygon.center.y) / (2 * math.pi) + 0.5
                angle += round(middle - angle)
                u = (p.x + length / 2) / max(SHEET, length)
                v = bottom + INSET + min(1, max(0, angle)) * (top - bottom - 2 * INSET) * 0.9
            layer.data[index].uv = (u, min(v, top - INSET) / SHEET)
    turn = Vector((1, 0, 0)).rotation_difference((b - a).normalized()).to_matrix().to_4x4()
    return kit.transform(kit.shade(obj, 40), Matrix.Translation((a + b) / 2) @ turn)


def resized(objs, sx, sy, sz=1.0):
    """The same parts at another size. Boxes are mapped onto their strip again, so the texture keeps its
    scale; round bars keep their mapping, stretched by the same share."""
    scale = Matrix.Diagonal((sx, sy, sz, 1.0))
    for obj in objs:
        kit.transform(obj, scale)
        if "strip" in obj:
            _uv_strip(obj, obj["strip"])
    return objs


def light(x, y, z):
    """A glowing tube. It is a Neon part in game, so it has no texture."""
    return kit.box("glow", sorted(x), sorted(y), sorted(z), "Light")


def caster(x, y, height=0.42):
    radius = height * 0.38
    return [rod((x - 0.07, y, radius), (x + 0.07, y, radius), radius, "rubber", 12),
            centered(x, y, height * 0.72, 0.2, 0.16, height * 0.4, "metal", 0),
            centered(x, y, height - 0.03, 0.3, 0.3, 0.06, "metal", 0)]


def drawers(x, z, y, heights, gap=0.05):
    """Drawer fronts with bar handles, from the top down. `y` is the face of the cabinet."""
    objs, top = [], z[1]
    for height in heights:
        objs.append(box((x[0], x[1]), (y - 0.07, y), (top - height + gap, top), "steel", 0.025))
        mid, width = (x[0] + x[1]) / 2, (x[1] - x[0]) * 0.36
        at = top - min(0.16, height * 0.32)
        objs.append(box((mid - width, mid + width), (y - 0.16, y - 0.11), (at - 0.035, at + 0.035),
                        "metal", 0))
        for side in (-1, 1):
            objs.append(centered(mid + side * (width - 0.06), y - 0.09, at, 0.06, 0.06, 0.05, "metal",
                                 0))
        top -= height
    return objs
