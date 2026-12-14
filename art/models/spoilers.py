"""Spoilers. The origin is the mounting point on the trunk: the deck is at Z = 0 and its rear
edge is at about Y = -0.75. Bases reach below the deck so a curved deck never shows a gap.
"""

import math

import kit
from mathutils import Matrix, Vector

SINK = -0.06


def _curve(points, steps):
    """A smooth (Catmull-Rom) path through control points of any dimension."""
    path = [points[0], *points, points[-1]]
    result = []
    for i in range(1, len(path) - 2):
        for step in range(steps):
            t = step / steps
            result.append(tuple(
                0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                       + (3 * b - a - 3 * c + d) * t**3)
                for a, b, c, d in zip(*path[i - 1 : i + 3])))
    return result + [points[-1]]


def _rounded(points, radius, steps=3):
    """A closed 2D outline with its corners rounded."""
    result = []
    for i, point in enumerate(points):
        corner = Vector(point)
        before, after = Vector(points[i - 1]) - corner, Vector(points[(i + 1) % len(points)]) - corner
        a = corner + before.normalized() * min(radius, before.length * 0.45)
        b = corner + after.normalized() * min(radius, after.length * 0.45)
        for step in range(steps + 1):
            t = step / steps
            result.append(tuple(a * (1 - t) ** 2 + corner * 2 * t * (1 - t) + b * t * t))
    return result


def _airfoil(chord, thickness, camber, points=8):
    """A closed wing section from the leading edge at (0, 0) back to (-chord, 0).

    Positive camber arches the wing upward, negative is a downforce wing.
    """
    along = [(1 - math.cos(math.pi * i / points)) / 2 for i in range(points + 1)]
    upper, lower = [], []
    for t in along:
        half = thickness * (2.97 * math.sqrt(t) - 1.26 * t - 3.52 * t**2 + 2.84 * t**3 - 1.03 * t**4)
        half = half * 0.5 + 0.009 * t  # A solid trailing edge instead of a knife edge.
        middle = camber * 4 * t * (1 - t)
        upper.append((-chord * t, middle + half))
        lower.append((-chord * t, middle - half))
    return upper + lower[:0:-1]


def _wing(name, mat, stations, chord, thickness, camber, points=8):
    """Lofts an airfoil through (x, leading edge y, z, scale, nose-down degrees) stations."""
    sections = []
    for x, y, z, scale, pitch in stations:
        turn = math.radians(pitch)
        sections.append([
            (x, y + a * math.cos(turn) + b * math.sin(turn),
             z - a * math.sin(turn) + b * math.cos(turn))
            for a, b in _airfoil(chord * scale, thickness * scale, camber * scale, points)])
    return kit.shade(kit.loft(name, sections, mat), 40)


def _both_sides(*objs):
    return [side for obj in objs for side in (obj, kit.mirrored(obj))]


def ducktail():
    half_width = 2.28
    sections, lights = [], []
    steps = 18
    for i in range(steps + 1):
        t = math.sin(math.pi / 2 * (2 * i / steps - 1))  # Closer together toward the ends.
        x = half_width * t
        height = 0.31 * (1 - abs(t) ** 5 * 0.8) + 0.02 * (1 - t * t)
        sweep = 0.2 * t * t
        depth = 0.94 - 0.2 * t**4
        front, lip = 0.12, 0.12 - depth + sweep
        outline = [(front, SINK)]
        for along, up in ((0.1, 0.0), (0.3, 0.06), (0.5, 0.18), (0.68, 0.38), (0.84, 0.66),
                          (0.96, 0.94), (0.99, 1.0)):
            outline.append((front + (lip - front) * along, 0.0 + height * up))
        outline += [(lip - 0.012, height * 0.96), (lip, height * 0.86),
                    (lip + 0.07, height * 0.45), (lip + 0.1, SINK)]
        sections.append([(x, y, z) for y, z in outline])
    body = kit.shade(kit.loft("ducktail", sections, "Paint"), 40)

    # A slim brake light in the rear face.
    for x in (-0.6, -0.58, -0.3, 0, 0.3, 0.58, 0.6):
        t = x / half_width
        rear = -0.82 + 0.2 * t * t
        inset = 0.012 if abs(x) == 0.6 else 0
        lights.append([(x, rear + 0.11, 0.165), (x, rear + 0.11, 0.225),
                       (x, rear + 0.008 + inset, 0.222), (x, rear + 0.022 + inset, 0.175)])
    return [body, kit.shade(kit.loft("ducktail_light", lights, "Taillight"), 30)]


def street_wing():
    stations = []
    steps = 18
    for i in range(steps + 1):
        t = math.sin(math.pi / 2 * (2 * i / steps - 1))
        tip = max(0, (abs(t) - 0.9) / 0.1)
        stations.append((2.3 * t, -0.2 + 0.22 * t * t - 0.12 * tip**2,
                         0.66 - 0.12 * t**4, 1 - 0.45 * tip**2, 7))
    wing = _wing("street_wing", "Paint", stations, 0.66, 0.13, 0.03)

    # (x, y, z, half width, half length): a curved post, wide where it meets the trunk.
    posts = []
    path = [(1.52, 0.0, SINK, 0.13, 0.31), (1.5, -0.03, 0.03, 0.09, 0.27),
            (1.47, -0.13, 0.2, 0.05, 0.2), (1.45, -0.27, 0.42, 0.045, 0.17),
            (1.44, -0.42, 0.62, 0.05, 0.19)]
    for x, y, z, wide, long in _curve(path, 2):
        ring = []
        for k in range(12):
            angle = 2 * math.pi * k / 12
            ring.append((x + wide * math.cos(angle), y + long * math.sin(angle), z))
        posts.append(ring)
    post = kit.shade(kit.loft("street_post", posts, "Paint"), 40)
    gasket = [(1.52 + 0.145 * math.cos(2 * math.pi * k / 14),
               0.33 * math.sin(2 * math.pi * k / 14)) for k in range(14)]
    foot = kit.prism("street_gasket", gasket, "Z", SINK - 0.01, 0.014, "Trim")
    return [wing, *_both_sides(post, kit.shade(foot))]


def gt_wing():
    stations = []
    for x in (-2.76, -2.2, -1.7, -1.3, -0.9, -0.45, 0, 0.45, 0.9, 1.3, 1.7, 2.2, 2.76):
        # The middle of the wing sits lower and flatter than its ends.
        blend = min(1, max(0, (abs(x) - 0.9) / 0.8))
        blend = blend * blend * (3 - 2 * blend)
        stations.append((x, -0.2, 1.22 + 0.06 * blend, 1, 5 + 7 * blend))
    wing = _wing("gt_wing", "Carbon", stations, 0.88, 0.12, -0.055)

    # A gurney flap: a thin strip standing on the trailing edge.
    strip = []
    for x, y, z, _, pitch in stations:
        turn = math.radians(pitch)
        tail = Vector((x, y - 0.88 * math.cos(turn), z + 0.88 * math.sin(turn)))
        strip.append([tail + Vector(offset) for offset in
                      ((0, 0.012, -0.03), (0, 0.012, 0.075), (0, -0.016, 0.075), (0, -0.016, -0.03))])
    flap = kit.shade(kit.loft("gt_gurney", strip, "AlloyDark"), 30)

    # A swan neck rises ahead of the wing and holds it from above.
    path = _curve([(0.0, SINK, 0.36), (0.03, 0.2, 0.27), (0.1, 0.65, 0.185), (0.1, 1.1, 0.14),
                   (-0.03, 1.42, 0.115), (-0.27, 1.5, 0.1), (-0.46, 1.36, 0.11),
                   (-0.52, 1.18, 0.13)], 2)
    neck = []
    for i, (y, z, half) in enumerate(path):
        before, after = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]
        way = Vector((after[0] - before[0], after[1] - before[1])).normalized()
        if i == 0:
            way = Vector((0, 1))
        across = Vector((way.y, -way.x))
        ring = [(-0.04, -half + 0.018), (-0.022, -half), (0.022, -half), (0.04, -half + 0.018),
                (0.04, half - 0.018), (0.022, half), (-0.022, half), (-0.04, half - 0.018)]
        neck.append([(1.15 + x, y + across.x * s, z + across.y * s) for x, s in ring])
    neck = kit.loft("gt_neck", neck, "AlloyDark")
    for y, z, radius in ((0.025, 0.24, 0.125), (0.07, 0.52, 0.1), (0.1, 0.77, 0.08),
                         (0.105, 0.98, 0.062)):
        cutter = kit.cylinder("cutter", (1.15, y, z), radius, 0.3, "AlloyDark", sides=14)
        kit.subtract(neck, cutter)
        kit.delete(cutter)
    kit.shade(neck, 30)

    foot = kit.box("gt_foot", (0.97, 1.33), (-0.46, 0.46), (SINK, 0.035), "AlloyDark", 0.02, 1)
    parts = [neck, kit.shade(foot, 30)]
    for y in (-0.4, 0.4):
        for x in (1.04, 1.26):
            bolt = kit.cylinder("gt_bolt", (x, y, 0.04), 0.032, 0.05, "AlloyDark", "Z", 6)
            parts.append(kit.shade(bolt, 30))

    outline = _rounded([(0.0, 1.5), (-0.02, 1.12), (-0.3, 0.86), (-0.86, 0.86), (-1.18, 1.12),
                        (-1.24, 1.62), (-0.85, 1.62), (-0.6, 1.5)], 0.14)
    plate = kit.prism("gt_endplate", outline, "X", 2.735, 2.795, "Paint")
    kit.round_edges(plate, 0.014, 1, 60)
    return [wing, flap, *_both_sides(*parts, kit.shade(plate, 30))]


SPOILERS = {
    "spoiler_hoshi_stock": ducktail,
    "spoiler_street_wing": street_wing,
    "spoiler_gt_wing": gt_wing,
}


def build():
    return {asset_id: {"pivot": (0, 0, 0), "objects": make()}
            for asset_id, make in SPOILERS.items()}


def preview(folder):
    deck = 3
    for asset_id, make in SPOILERS.items():
        kit.reset()
        kit.shade(kit.box("deck", (-2.6, 2.6), (-0.75, 2.2), (-0.9, 0), "Paint", 0.08))
        make()
        for obj in kit.bpy.context.scene.objects:
            obj.data.transform(Matrix.Translation((0, 0, deck)))
        for view, angle, height, distance in (("rear", 145, 3, 14), ("front", 50, 2.4, 14),
                                              ("side", 90, 0.4, 9), ("top", 180, 5, 13)):
            kit.render(folder / f"{asset_id}_{view}.png", target=(0, 0, deck + 0.4), angle=angle,
                       height=height, distance=distance, lens=70, size=(1000, 600))
