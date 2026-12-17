"""The flat meshes that Painter textures: the trim sheet, and the tiles for floor, wall and ceiling.

Each comes with a detailed copy, which Painter bakes into the normal map: slots, pegboard holes, treads.
All are in the XZ plane, facing -Y, so U is X and V is Z.
"""

import math

import kit
from garage.sheet import SHEET, STRIPS
from mathutils import Matrix

TILE = 16.0  # Studs across a floor, wall or ceiling tile.


def _flat(name, x, z, y=0.0, size=SHEET):
    obj = kit.mesh(name, [(x[0], y, z[0]), (x[1], y, z[0]), (x[1], y, z[1]), (x[0], y, z[1])],
                   [(0, 1, 2, 3)], "Workshop")
    return _face_front(obj, size)


def _toward_viewer(obj):
    """An open surface has no outside for Blender to find, and a bake ignores its back."""
    if sum(p.normal.y * p.area for p in obj.data.polygons) > 0:
        obj.data.flip_normals()
    return obj


def _face_front(obj, size=SHEET):
    _toward_viewer(obj)
    layer = obj.data.uv_layers.new(name="UVMap")
    for loop in obj.data.loops:
        p = obj.data.vertices[loop.vertex_index].co
        layer.data[loop.index].uv = (p.x / size, p.z / size)
    return obj


def _holes(x, z, pitch, half, depth=0.05, sides=16):
    """A plate with a hole in every square cell. `half` is half the hole's (length, height)."""
    verts, faces = [], []
    columns, rows = round((x[1] - x[0]) / pitch), round((z[1] - z[0]) / pitch)
    for c in range(columns):
        for r in range(rows):
            cx, cz, first = x[0] + (c + 0.5) * pitch, z[0] + (r + 0.5) * pitch, len(verts)
            for k in range(sides):
                a = 2 * math.pi * k / sides
                way = (math.cos(a), math.sin(a))
                edge = pitch / 2 / max(abs(way[0]), abs(way[1]))
                hole = (abs(way[0] / half[0]) ** 4 + abs(way[1] / half[1]) ** 4) ** -0.25
                for reach, y in ((edge, 0), (hole + 0.012, 0), (hole, 0.008), (hole, depth)):
                    verts.append((cx + way[0] * reach, y, cz + way[1] * reach))
            for k in range(sides):
                a, b = first + k * 4, first + (k + 1) % sides * 4
                faces += [(a + i, b + i, b + i + 1, a + i + 1) for i in range(3)]
            faces.append(tuple(first + k * 4 + 3 for k in range(sides)))
    return _toward_viewer(kit.mesh("holes", verts, faces, "Workshop"))


def _channel(x, z, profile):
    """A strip pressed into `profile`: (share of the height, depth out from the sheet)."""
    points = [(-out, z[0] + share * (z[1] - z[0])) for share, out in profile]
    verts = [(a, y, height) for a in x for y, height in points]
    count = len(points)
    faces = [(i, i + 1, i + 1 + count, i + count) for i in range(count - 1)]
    return _toward_viewer(kit.mesh("channel", verts, faces, "Workshop"))


def _tread(x, z):
    objs, pitch = [_flat("base", x, z)], 0.25
    for c in range(round((x[1] - x[0]) / pitch)):
        for r in range(round((z[1] - z[0]) / pitch)):
            verts = [(-0.1, 0, 0), (0, 0, -0.026), (0.1, 0, 0), (0, 0, 0.026), (-0.05, -0.014, 0),
                     (0.05, -0.014, 0)]
            faces = [(0, 1, 4), (1, 5, 4), (1, 2, 5), (2, 3, 5), (3, 4, 5), (3, 0, 4)]
            bump = _toward_viewer(kit.mesh("bump", verts, faces, "Workshop"))
            turn = 45 if (c + r) % 2 else -45
            kit.transform(bump, Matrix.Translation((x[0] + (c + 0.5) * pitch, 0,
                                                    z[0] + (r + 0.5) * pitch))
                          @ Matrix.Rotation(math.radians(turn), 4, "Y"))
            objs.append(bump)
    return objs


def _stripes(z):
    """Yellow and black diagonal stripes, as separate meshes so each gets its own paint."""
    height, width, objs = z[1] - z[0], 0.5, []
    count = round(SHEET / width)
    for k in range(-1, count):
        outline = [(k * width, z[0]), ((k + 1) * width, z[0]), ((k + 1) * width + height, z[1]),
                   (k * width + height, z[1])]
        clipped = []
        for (ax, az), (bx, bz) in zip(outline, outline[1:] + outline[:1]):
            clipped.append((ax, az))
            for limit in (0.0, SHEET):
                if (ax - limit) * (bx - limit) < 0:
                    share = (limit - ax) / (bx - ax)
                    clipped.append((limit, az + (bz - az) * share))
        clipped = [p for p in clipped if -1e-6 <= p[0] <= SHEET + 1e-6]
        if len(clipped) < 3:
            continue
        color = "yellow" if k % 2 else "black"
        obj = kit.mesh(f"tape_{color}_{k + 1:02d}", [(x, 0, h) for x, h in clipped],
                       [tuple(range(len(clipped)))], "Workshop")
        objs.append(_face_front(obj))
    return objs


def trim_sheet():
    """(flat objects named for the recipe, detailed objects)"""
    x, low, high = (0.0, SHEET), [], []
    for name, z in STRIPS.items():
        low += _stripes(z) if name == "tape" else [_flat(name, x, z)]
    high += [_holes(x, STRIPS["perforated"], 0.5, (0.14, 0.055))]
    high += [_holes(x, STRIPS["board"], 0.25, (0.04, 0.04))]
    high += _tread(x, STRIPS["deck"])
    high += [_channel(x, STRIPS["beam"], [(0, 0), (0.06, 0.02), (0.22, 0.02), (0.3, 0), (0.7, 0),
                                          (0.78, 0.02), (0.94, 0.02), (1, 0)])]
    planks = []
    for k in range(3):
        a = k / 3
        planks += [(a, -0.02), (a + 0.014, 0), (a + 1 / 3 - 0.014, 0), (a + 1 / 3, -0.02)]
    high += [_channel(x, STRIPS["wood"], planks)]
    ribs = [(k / 24, 0.012 if k % 2 else 0.0) for k in range(25)]
    high += [_channel(x, STRIPS["rubber"], ribs)]
    high += [_flat(name, x, STRIPS[name]) for name in ("steel", "metal", "tape")]
    return low, high


def _grooved(joints_x, joints_z, width=0.07, depth=0.04):
    """A tile with sunken joints. Joints at 0 or TILE are half width, so the tile repeats."""
    def stops(joints):
        result = {0.0: 0.0, TILE: 0.0}
        for j in joints:
            for at, down in ((j - width, 0.0), (j - width / 2, depth), (j + width / 2, depth),
                             (j + width, 0.0)):
                if 0 <= at <= TILE:
                    result[at] = down
            if j in (0.0, TILE):
                result[j] = depth
        return sorted(result.items())

    xs, zs = stops(joints_x), stops(joints_z)
    verts = [(x, max(dx, dz), z) for x, dx in xs for z, dz in zs]
    rows = len(zs)
    faces = [(i * rows + k, (i + 1) * rows + k, (i + 1) * rows + k + 1, i * rows + k + 1)
             for i in range(len(xs) - 1) for k in range(rows - 1)]
    return _toward_viewer(kit.mesh("grooved", verts, faces, "Workshop"))


def floor_tile():
    return [_flat("floor", (0, TILE), (0, TILE), size=TILE)], [_grooved((0.0, TILE), (0.0, TILE))]


def wall_tile():
    """Cast concrete panels, 16 x 8 studs, with the round marks that formwork leaves."""
    high = [_grooved((0.0, TILE), (0.0, 8.0, TILE), 0.09, 0.05)]
    for x in (3.0, 13.0):
        for z in (2.0, 6.0, 10.0, 14.0):
            ring = [(0.2, 0.0), (0.2, -0.015), (0.17, -0.015), (0.15, 0.01)]
            verts, sides = [], 24
            for r, y in ring:
                verts += [(x + r * math.cos(2 * math.pi * k / sides), y,
                           z + r * math.sin(2 * math.pi * k / sides)) for k in range(sides)]
            faces = [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides,
                      (i + 1) * sides + k) for i in range(3) for k in range(sides)]
            high.append(_toward_viewer(kit.mesh("mark", verts, faces, "Workshop")))
    return [_flat("wall", (0, TILE), (0, TILE), size=TILE)], high


def ceiling_tile():
    """Ribbed steel roof deck, a rib every 2 studs."""
    profile = []
    for k in range(8):
        a = k / 8
        profile += [(a, 0.0), (a + 0.05, 0.0), (a + 0.065, 0.25), (a + 0.11, 0.25)]
    profile.append((1.0, 0.0))
    return ([_flat("ceiling", (0, TILE), (0, TILE), size=TILE)],
            [_channel((0.0, TILE), (0.0, TILE), profile)])


SHEETS = {"Workshop": trim_sheet, "AeroFloor": floor_tile, "AeroWall": wall_tile,
          "AeroCeiling": ceiling_tile}
