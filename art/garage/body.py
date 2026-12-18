"""Body parts shown in the garage. Most are the game's own car parts with fewer triangles.

Each asset stands on Z 0, centered, with its front toward -Y. Three texture sets hold them all.
"""

import importlib
import math

import bmesh
import bpy
import kit
from garage import engine_body, wheels_body
from mathutils import Matrix, Vector

# asset: (texture set, module in art/models, part id, share of triangles to keep, turn to face -Y)
REUSED = {
    "BumperSport": ("BodyBumpers", "solvane", "front_solvane_sport", 0.36, 180),
    "BumperStreet": ("BodyBumpers", "hoshi", "front_hoshi_street", 0.62, 180),
    "Diffuser": ("BodyAero", "solvane", "rear_solvane_track", 0.7, 0),
    "WingGT": ("BodyAero", "spoilers", "spoiler_gt_wing", 0.6, 0),
    "WingTwin": ("BodyAero", "spoilers", "spoiler_solvane_twin", 1.0, 0),
    "HoodVented": ("BodyPanels", "solvane", "hood_solvane_vented", 0.8, 180),
    "HoodScoop": ("BodyPanels", "hoshi", "hood_hoshi_scoop", 0.8, 180),
}


def _fender(name, rear):
    """A widebody fender: a panel with a wheel arch that swells outward, a lip, bolts and a vent."""
    inner, steps = 1.2, 20
    start, end = math.radians(-10), math.radians(190)

    def edge(turn):
        """Distance to the panel's edge: a rounded rectangle, longer on the side with the vent."""
        along, up = math.cos(turn), math.sin(turn)
        long = 1.95 if (along < 0) == rear else 1.6
        return (abs(along / long) ** 5 + abs(up / (1.78 if rear else 1.68)) ** 5) ** -0.2
    sections = []
    for k in range(steps + 1):
        turn = start + (end - start) * k / steps
        swell = 0.62 + 0.38 * math.sin(max(0.0, min(math.pi, turn)))
        reach = edge(turn) - inner
        # (distance from the wheel center, distance out from the wall), from the lip to the panel.
        profile = [(inner, 0.02), (inner, 0.44 * swell), (inner + 0.05, 0.5 * swell),
                   (inner + 0.13, 0.5 * swell), (inner + 0.2, 0.43 * swell),
                   (inner + reach * 0.55, 0.34 * swell), (inner + reach * 0.9, 0.17),
                   (inner + reach, 0.1), (inner + reach, 0.0), (inner + 0.1, 0.0)]
        sections.append([(r * math.cos(turn), -out, r * math.sin(turn)) for r, out in profile])
    objs = [kit.shade(kit.loft(name, sections, "Paint"), 32)]
    for k in range(6):
        turn = math.radians(12 + 31 * k)
        r = inner + 0.15
        out = 0.49 * (0.62 + 0.38 * math.sin(turn))
        bolt = kit.cylinder("bolt", (r * math.cos(turn), -out, r * math.sin(turn)), 0.05, 0.09,
                            "Trim", "Y", 6)
        objs.append(bolt)
    side = -1 if rear else 1
    for k in range(4):
        x, z = side * (1.28 + 0.05 * k), 1.5 - 0.13 * k
        slat = kit.box("slat", (-0.22, 0.22), (-0.3, -0.1), (-0.03, 0.03), "Trim")
        kit.transform(slat, Matrix.Translation((x, 0, z))
                      @ Matrix.Rotation(math.radians(side * 18), 4, "Y"))
        objs.append(slat)
    return objs


def _splitter():
    """A carbon front splitter with fences and support rods."""
    outline = [(-2.9, 0.7), (-2.95, -0.1), (-2.5, -0.55), (-1.2, -0.75), (0, -0.8), (1.2, -0.75),
               (2.5, -0.55), (2.95, -0.1), (2.9, 0.7)]
    plate = kit.round_edges(kit.prism("plate", outline, "Z", 0, 0.1, "Carbon"), 0.03, 1)
    objs = [kit.shade(plate)]
    for side in (-1, 1):
        fence = kit.prism("fence", [(-0.35, 0.1), (0.65, 0.1), (0.65, 0.62), (0.3, 0.62)], "X",
                          side * 2.8 - 0.03, side * 2.8 + 0.03, "Carbon")
        objs.append(kit.shade(fence))
        for x in (0.9, 1.7):
            objs.append(kit.box("bracket", (side * x - 0.05, side * x + 0.05), (0.3, 0.6),
                                (0.1, 0.4), "Trim"))
    return objs


NEW = {
    "FenderFront": ("BodyPanels", lambda: _fender("fender_front", False)),
    "FenderRear": ("BodyPanels", lambda: _fender("fender_rear", True)),
    "Splitter": ("BodyAero", _splitter),
}
NEW |= engine_body.NEW  # The Engine wing's parts, in their own texture sets.
NEW |= wheels_body.NEW


def _settle(objs, turn):
    """Centers an asset on the origin, standing on Z 0."""
    for obj in objs:
        obj.data = obj.data.copy()
        obj.data.transform(Matrix.Rotation(math.radians(turn), 4, "Z") @ obj.matrix_world)
        obj.matrix_world = Matrix()
    points = [v.co for o in objs for v in o.data.vertices]
    low = [min(p[i] for p in points) for i in range(3)]
    high = [max(p[i] for p in points) for i in range(3)]
    move = Matrix.Translation((-(low[0] + high[0]) / 2, -(low[1] + high[1]) / 2, -low[2]))
    for obj in objs:
        obj.data.transform(move)


def _thin(obj, share):
    kit.reduce(obj, share)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges)
    bm.to_mesh(obj.data)
    bm.free()
    return kit.shade(obj, 38)


def build():
    """{asset: (texture set, {material: object}, {material: uncut object})}"""
    assets, parts = {}, {}
    existing = set(bpy.data.objects)
    for module in dict.fromkeys(entry[1] for entry in REUSED.values()):
        parts |= importlib.import_module(f"models.{module}").build()
    used = set()
    for name, (texture_set, _, part, share, turn) in REUSED.items():
        objs = parts[part]["objects"]
        _settle(objs, turn)
        low = kit.finish_asset(name, objs)
        # Painter bakes the normal map from the uncut part, so the lost detail stays as shading.
        high = {mat: kit.copy(obj, f"{obj.name}_high") for mat, obj in low.items()}
        for obj in low.values():
            if share < 1 and kit.triangles(obj) > 60:
                _thin(obj, share)
        assets[name] = (texture_set, low, high)
        used |= {o.name for o in (*low.values(), *high.values())}
    for name, (texture_set, make) in NEW.items():
        objs = make()
        _settle(objs, 0)
        low = kit.finish_asset(name, objs)
        high = {mat: kit.copy(obj, f"{obj.name}_high") for mat, obj in low.items()}
        assets[name] = (texture_set, low, high)
        used |= {o.name for o in (*low.values(), *high.values())}
    kit.delete(*[o for o in bpy.data.objects if o not in existing and o.name not in used])
    return assets
