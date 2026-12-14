"""The Hoshi RS, an original compact coupe, and its body kits.

One smooth master body is cut into panels, so every stock panel meets its neighbours
exactly. Kit parts start from the same cut and add or remove shapes.
"""

import math

import numpy as np
from mathutils import Matrix

import kit

AXLE_Y = 4.5
ARCH_RADIUS = 1.3
WHEEL_Z = 1.1
GAP = 0.018

# Attachment positions of the slots, which are the pivots of the parts. Z is up.
PIVOTS = {
    "FrontBumper": (0, 6.6, 1.45),
    "RearBumper": (0, -6.6, 1.5),
    "SideSkirts": (0, 0, 0.7),
    "Hood": (0, 4.7, 2.95),
}

# Cross sections of the lower body, nose to tail. `bow` is how far the corners trail the
# centre line. Widths are half widths.
#  y,     bow,  floor, sill, (mid z, w),    (line z, w),   (shoulder z, w), (top z, w), centre
SECTIONS = [
    (7.36, 1.15, 0.80, 2.15, (1.20, 2.42), (1.72, 2.44), (2.06, 2.36), (2.19, 1.75), 2.22),
    (6.95, 1.00, 0.62, 2.45, (1.18, 2.68), (1.80, 2.70), (2.22, 2.56), (2.36, 1.95), 2.40),
    (6.20, 0.60, 0.52, 2.60, (1.20, 2.84), (1.92, 2.86), (2.44, 2.70), (2.58, 2.10), 2.60),
    (5.30, 0.25, 0.50, 2.66, (1.22, 2.90), (2.02, 2.93), (2.63, 2.78), (2.75, 2.18), 2.74),
    (4.20, 0.05, 0.50, 2.68, (1.22, 2.90), (2.08, 2.94), (2.78, 2.80), (2.87, 2.22), 2.86),
    (3.00, 0.00, 0.50, 2.66, (1.20, 2.84), (2.12, 2.89), (2.88, 2.75), (2.96, 2.28), 2.97),
    (1.50, 0.00, 0.50, 2.64, (1.18, 2.78), (2.16, 2.84), (2.95, 2.69), (3.02, 2.35), 3.06),
    (0.00, 0.00, 0.50, 2.64, (1.18, 2.77), (2.20, 2.83), (2.99, 2.68), (3.06, 2.35), 3.10),
    (-1.60, 0.00, 0.50, 2.66, (1.20, 2.80), (2.26, 2.86), (3.04, 2.70), (3.11, 2.35), 3.15),
    (-3.00, 0.00, 0.50, 2.70, (1.24, 2.88), (2.32, 2.94), (3.10, 2.77), (3.17, 2.35), 3.21),
    (-4.40, 0.05, 0.52, 2.72, (1.28, 2.95), (2.36, 3.00), (3.15, 2.82), (3.21, 2.35), 3.25),
    (-5.50, 0.18, 0.58, 2.70, (1.30, 2.92), (2.36, 2.96), (3.15, 2.79), (3.21, 2.32), 3.24),
    (-6.50, 0.42, 0.70, 2.60, (1.32, 2.82), (2.32, 2.85), (3.10, 2.68), (3.17, 2.25), 3.20),
    (-7.20, 0.62, 0.92, 2.35, (1.36, 2.60), (2.22, 2.66), (2.98, 2.50), (3.07, 2.10), 3.10),
]


def _loop(row, shrink=1.0, push=0.0):
    y, bow, floor, sill, mid, line, shoulder, top, centre = row
    half = [(0, floor), (sill * 0.6, floor), (sill, floor + 0.06), (mid[1], mid[0]),
            (line[1], line[0]), (shoulder[1], shoulder[0]), (top[1], top[0]),
            (top[1] * 0.5, (top[0] + centre * 2) / 3), (0, centre)]
    middle = (floor + centre) / 2
    sign = 1 if y >= 0 else -1
    loop = []
    for x, z in half + [(-x, z) for x, z in half[-2:0:-1]]:
        x, z = x * shrink, middle + (z - middle) * shrink
        loop.append((x, y + push - sign * bow * (abs(x) / 2.7) ** 2, z))
    return loop


def _flare(points):
    """Pushes the side out around each wheel, fading into the doors and bumpers."""
    x, y, z = points.T
    for axle, amount in ((AXLE_Y, 0.2), (-AXLE_Y, 0.2)):
        distance = np.hypot(y - axle, (z - WHEEL_Z) * 0.95)
        ring = np.clip((2.35 - distance) / 1.05, 0, 1)
        ring = ring * ring * (3 - 2 * ring)
        side = np.clip((np.abs(x) - 2.2) / 0.5, 0, 1)
        x += np.sign(x) * ring * side * amount
    # A shallow scoop along the doors gives the light something to follow.
    door = np.clip(1 - (y / 3.4) ** 2, 0, 1) * np.exp(-(((z - 1.62) / 0.3) ** 2))
    x -= np.sign(x) * door * np.clip((np.abs(x) - 2.2) / 0.4, 0, 1) * 0.1
    return np.stack([x, y, z], axis=1)


def crease_rows(cage, strengths):
    """Sharpens lines that run along the car. Keys are positions in the half section."""
    count = 16
    # Same order as the loft's vertices, which mesh() keeps because none coincide.
    creases = cage.data.attributes.new("crease_edge", "FLOAT", "EDGE")
    for index, edge in enumerate(cage.data.edges):
        a, b = edge.vertices
        row = a % count
        if row == b % count and a // count not in (0, len(SECTIONS) + 1):
            creases.data[index].value = strengths.get(min(row, count - row), 0)


def master_body():
    sections = [_loop(SECTIONS[0], 0.8, 0.08)]
    sections += [_loop(row) for row in SECTIONS]
    sections.append(_loop(SECTIONS[-1], 0.82, -0.07))
    cage = kit.loft("master", sections, "Paint")
    crease_rows(cage, {5: 0.45, 4: 0.3})
    body = kit.subdivide(cage, 2)
    return kit.deform(body, _flare)


def master_cabin():
    rings = []
    #    z,    front, rear,  half width
    for z, front, rear, width in (
        (2.70, 3.25, -5.75, 2.46),
        (3.08, 2.72, -5.15, 2.42),
        (3.50, 1.88, -4.30, 2.28),
        (3.95, 0.98, -3.30, 2.06),
        (4.28, 0.22, -2.35, 1.80),
        (4.42, -0.35, -1.60, 1.42),
    ):
        length = front - rear
        half = [(0, front), (width * 0.55, front - 0.1), (width * 0.9, front - 0.42),
                (width, front - length * 0.22), (width * 1.01, front - length * 0.5),
                (width * 0.98, rear + length * 0.22), (width * 0.86, rear + 0.42),
                (width * 0.52, rear + 0.1), (0, rear)]
        rings.append([(x, y, z) for x, y in half + [(-x, y) for x, y in half[-2:0:-1]]])
    rings.append([(x * 0.5, -0.95 + (y + 0.95) * 0.5, 4.47) for x, y, _ in rings[-1]])
    return kit.subdivide(kit.loft("cabin", rings, "Paint"), 2)


def inset(obj, amount, mat):
    """A copy of a closed surface pulled inward, for glass and lamps behind an opening."""
    other = kit.set_material(kit.copy(obj), mat)
    normals = [v.normal.copy() for v in other.data.vertices]
    for vertex, normal in zip(other.data.vertices, normals):
        vertex.co -= normal * amount
    other.data.update()
    return other


def both(points):
    return [points, [(-a, b) for a, b in points][::-1]]


def line(points, width, axis, low, high, closed=False):
    """Thin cutters along a 2D path, for panel gaps."""
    pairs = list(zip(points, points[1:] + points[:1] if closed else points[1:]))
    cutters = []
    for (ax, ay), (bx, by) in pairs:
        dx, dy = bx - ax, by - ay
        length = math.hypot(dx, dy)
        dx, dy = dx / length * width / 2, dy / length * width / 2
        quad = [(ax - dx - dy, ay - dy + dx), (bx + dx - dy, by + dy + dx),
                (bx + dx + dy, by + dy - dx), (ax - dx + dy, ay - dy - dx)]
        cutters.append(kit.prism("gap", quad, axis, low, high, "Trim"))
    return cutters


def cut(obj, *cutters):
    kit.subtract(obj, *cutters)
    kit.delete(*cutters)
    return obj


def keep(obj, volume):
    kit.intersect(obj, volume)
    kit.delete(volume)
    return obj


# --- Panel volumes. `grow` widens a volume to leave a gap around the panel. --------------


def front_volume(grow=0.0):
    g = grow
    return kit.prism("front", [(5.35 - g, 0), (8.5, 0), (8.5, 2.3 + g), (6.98 - g, 2.3 + g),
                               (6.7 - g, 1.98 + g), (5.5 - g, 1.98 + g)],
                     "X", -4, 4, "Trim")


def rear_volume(grow=0.0):
    g = grow
    return kit.prism("rear", [(-5.4 + g, 0), (-5.55 + g, 2.12 + g), (-8.5, 2.12 + g), (-8.5, 0)],
                     "X", -4, 4, "Trim")


def skirt_volume(grow=0.0):
    g = grow
    return kit.prism("skirt", [(-3.35 - g, 0), (3.35 + g, 0), (3.25 + g, 0.86 + g),
                               (-3.25 - g, 0.95 + g)], "X", -4, 4, "Trim")


def hood_volume(grow=0.0):
    g = grow
    outline = [(2.2 + g, 2.72 - g), (2.16 + g, 4.6), (1.95 + g, 6.0), (1.62 + g, 6.94 + g)]
    outline += [(-x, y) for x, y in outline[::-1]]
    return kit.prism("hood", outline, "Z", 2.31 - g, 4, "Trim")


HEADLIGHT = [(1.02, 2.0), (2.1, 1.99), (2.9, 2.12), (2.9, 2.42), (2.2, 2.33), (1.2, 2.16)]
TAILLIGHT = [(0, 2.36), (2.0, 2.38), (2.95, 2.48), (2.95, 2.82), (2.2, 2.78), (0, 2.72)]


def grown(points, amount):
    """Moves an outline's points away from its middle."""
    cx = sum(p[0] for p in points) / len(points)
    cy = sum(p[1] for p in points) / len(points)
    result = []
    for x, y in points:
        distance = math.hypot(x - cx, y - cy)
        scale = (distance + amount) / distance
        result.append((cx + (x - cx) * scale, cy + (y - cy) * scale))
    return result


def wheel_cutters():
    return [kit.cylinder("arch", (side * 3.0, y, WHEEL_Z), ARCH_RADIUS, 2.3, "Trim", sides=64)
            for side in (-1, 1) for y in (AXLE_Y, -AXLE_Y)]


def finish(obj, reference):
    pieces = kit.separate_materials(obj)
    for piece in pieces:
        painted = piece.data.materials[0].name == "Paint"
        kit.shade(piece, 32, reference if painted else None)
    return pieces


def shaded(*objs):
    for obj in objs:
        kit.shade(obj)
    return list(objs)


# --- Base car ------------------------------------------------------------------------------


def base(master, cabin):
    objects = []
    body = kit.copy(master, "body")
    cut(body, *wheel_cutters(), front_volume(GAP), rear_volume(GAP), skirt_volume(GAP),
        hood_volume(GAP))

    # Lamps: dark lenses set just inside the body, with light strips behind.
    lens = inset(master, 0.035, "Glass")
    for outline in both(HEADLIGHT):
        cut(body, kit.prism("lamp", outline, "Y", 5.2, 8.5, "Trim"))
        objects += shaded(keep(kit.copy(lens, "lens"),
                               kit.prism("lamp", grown(outline, -0.012), "Y", 5.6, 8.5, "Trim")))
    half = TAILLIGHT[1:-1]
    for outline in [half + [(-x, z) for x, z in half[::-1]]]:
        cut(body, kit.prism("lamp", outline, "Y", -8.5, -5.9, "Trim"))
        objects += shaded(keep(kit.copy(lens, "lens"),
                               kit.prism("lamp", outline, "Y", -8.5, -6.1, "Trim")))
    # Dark smoked panel with a full-width light bar and a brighter hook at each end.
    strip = inset(master, 0.022, "Headlight")
    for outline in both([(1.28, 2.07), (2.1, 2.07), (2.85, 2.18), (2.85, 2.235), (2.1, 2.125),
                         (1.28, 2.125)]):
        objects += shaded(keep(kit.copy(strip, "drl"),
                               kit.prism("lamp", outline, "Y", 5.75, 8.5, "Trim")))
    for side in (-1, 1):
        for x in (1.62, 2.0):
            lamp = kit.cylinder("projector", (side * x, 6.62 - (x - 1.6) * 0.45, 2.17), 0.075,
                                0.6, "Headlight", "Y", 16)
            keep(lamp, kit.copy(strip, "limit"))
            objects += shaded(lamp)
    kit.set_material(strip, "Taillight")
    glow = kit.prism("lamp", [(-3, 2.52), (3, 2.52), (3, 2.62), (-3, 2.62)], "Y", -8.5, -6.2,
                     "Trim")
    objects += shaded(keep(strip, glow))
    kit.delete(lens)

    # Doors, fuel cap and trunk lid are narrow gaps.
    for side in (-1, 1):
        low, high = sorted((side * 2.6, side * 3.4))
        door = [(2.3, 3.2), (2.42, 2.4), (2.3, 1.0), (-1.55, 1.08), (-2.05, 1.7), (-2.12, 3.3)]
        cut(body, *line(door, 0.035, "X", low, high))
    for side in (-1, 1):
        cut(body, *line([(side * 2.2, -4.9), (side * 2.12, -6.2), (side * 1.95, -7.4)], 0.035,
                        "Z", 2.86, 4))
    objects += finish(body, master)

    # Cabin: painted pillars and roof around a dark glass core.
    glass = inset(cabin, 0.045, "Glass")
    shell = kit.copy(cabin, "shell")
    side_window = [(1.72, 3.2), (0.28, 4.06), (-0.5, 4.2), (-1.35, 4.16), (-2.2, 3.9),
                   (-3.2, 3.38), (-3.1, 3.3)]
    cut(shell, kit.prism("window", side_window, "X", -4, 4, "Trim"))
    cut(shell, kit.prism("window", [(-2.1, 2.9), (2.1, 2.9), (1.62, 4.16), (1.2, 4.24),
                                    (-1.2, 4.24), (-1.62, 4.16)], "Y", 0.0, 5, "Trim"))
    cut(shell, kit.prism("window", [(-1.85, 3.36), (1.85, 3.36), (1.45, 4.1), (1.1, 4.2),
                                    (-1.1, 4.2), (-1.45, 4.1)], "Y", -7, -2.0, "Trim"))
    objects += finish(shell, cabin)
    keep(glass, kit.box("visible", (-3, 3), (-7, 5), (3.02, 4.34), "Trim"))
    objects += shaded(glass)

    for side in (-1, 1):
        pillar = kit.prism("pillar", [(-1.32, 3.15), (-1.12, 3.15), (-0.95, 4.2), (-1.15, 4.2)],
                           "X", *sorted((side * 1.5, side * 2.6)), "Trim")
        objects += shaded(keep(pillar, inset(cabin, 0.02, "Trim")))

        mirror = kit.loft("mirror", [
            [(x * w, y, z * h) for x, z in ((-1, -0.7), (-0.8, -1), (0.75, -0.9), (1, -0.4),
                                            (0.95, 0.6), (0.7, 1), (-0.8, 0.8), (-1, 0.5))]
            for y, w, h in ((0.3, 0.2, 0.08), (0.22, 0.3, 0.15), (0.0, 0.36, 0.2),
                            (-0.16, 0.37, 0.21))], "Paint")
        kit.round_edges(mirror, 0.03, 2, 40)
        place = Matrix.Translation((side * 2.86, 1.5, 3.36)) @ Matrix.Rotation(side * 0.14, 4, "Z")
        if side < 0:
            place = place @ Matrix.Scale(-1, 4, (1, 0, 0))
        kit.transform(mirror, place)
        face = kit.transform(kit.box("face", (-0.31, 0.31), (-0.175, -0.15), (-0.15, 0.15),
                                     "Glass"), place)
        arm = kit.prism("arm", [(2.3, 3.1), (2.75, 3.22), (2.75, 3.3), (2.3, 3.22)], "Y", 1.42,
                        1.62, "Trim")
        if side < 0:
            kit.transform(arm, Matrix.Scale(-1, 4, (1, 0, 0)))
        handle = kit.box("handle", sorted((side * 2.78, side * 2.9)), (-1.72, -1.1),
                         (2.5, 2.6), "Paint", 0.03)
        objects += shaded(mirror, face, arm, handle)

    cowl = kit.prism("cowl", [(-2.25, 2.4), (2.25, 2.4), (2.18, 2.86), (-2.18, 2.86)], "Z", 2.6,
                     2.99, "Trim")
    under = kit.box("under", (-1.85, 1.85), (-6.7, 6.6), (0.45, 1.2), "Trim")
    objects += shaded(cowl, under)
    return objects


# --- Body kits ----------------------------------------------------------------------------


def mesh_grille(outline, y, spacing=0.16):
    """Horizontal slats in front of a dark backing."""
    low = min(p[1] for p in outline)
    high = max(p[1] for p in outline)
    half = max(abs(p[0]) for p in outline)
    slats = []
    z = low + spacing
    while z < high - 0.03:
        slats.append(kit.box("slat", (-half, half), (y - 0.1, y), (z - 0.018, z + 0.018),
                             "AlloyDark"))
        z += spacing
    return slats


def blade(master, z, thickness, reach, y_from, mat, side_limit=4.0):
    """A flat splitter that follows the outline of the car at floor level."""
    ring = []
    for index in range(33):
        x = -2.75 + 5.5 * index / 32
        y = 7.5 - 1.2 * (abs(x) / 2.7) ** 2.2 + reach
        ring.append((max(-side_limit, min(side_limit, x * (1 + reach * 0.12))), y))
    outline = ring + [(ring[-1][0], y_from), (ring[0][0], y_from)]
    return kit.round_edges(kit.prism("blade", outline, "Z", z - thickness, z, mat),
                           thickness * 0.3, 1)


def front(master, style):
    bumper = kit.copy(master, "front")
    keep(bumper, front_volume())
    cut(bumper, *wheel_cutters())
    for outline in both(HEADLIGHT):
        cut(bumper, kit.prism("lamp", grown(outline, GAP), "Y", 5.2, 8.5, "Trim"))
    cut(bumper, kit.prism("slot", [(-0.98, 2.02), (0.98, 2.02), (1.1, 2.12), (-1.1, 2.12)], "Y",
                          6.9, 8.5, "Trim"))

    openings = {
        "stock": [(-1.35, 1.5), (1.35, 1.5), (1.62, 1.0), (1.4, 0.84), (-1.4, 0.84),
                  (-1.62, 1.0)],
        "street": [(-1.2, 1.66), (1.2, 1.66), (1.72, 0.98), (1.55, 0.8), (-1.55, 0.8),
                   (-1.72, 0.98)],
        "track": [(-1.5, 1.74), (1.5, 1.74), (1.78, 1.3), (1.7, 0.78), (-1.7, 0.78),
                  (-1.78, 1.3)],
    }
    mouth = openings[style]
    cut(bumper, kit.prism("mouth", mouth, "Y", 6.75, 8.5, "Trim"))
    vents = {
        "stock": [(1.98, 1.42), (2.4, 1.5), (2.42, 1.12), (2.1, 1.0)],
        "street": [(1.86, 1.62), (2.5, 1.72), (2.5, 0.98), (2.02, 0.86)],
        "track": [(1.98, 1.72), (2.6, 1.78), (2.6, 0.84), (1.9, 0.8)],
    }
    for outline in both(vents[style]):
        cut(bumper, kit.prism("vent", outline, "Y", 6.0, 8.5, "Trim"))

    extras = mesh_grille(mouth, 6.95, 0.17 if style == "stock" else 0.13)
    kept = []
    for slat in extras:
        keep(slat, kit.prism("mouth", mouth, "Y", 6, 8, "Trim"))
        kept.append(slat)
    extras = shaded(*kept)

    if style == "stock":
        extras += shaded(blade(master, 0.66, 0.12, -0.05, 5.6, "Trim"))
    elif style == "street":
        extras += shaded(blade(master, 0.62, 0.1, 0.14, 5.6, "Trim"))
        for side in (-1, 1):
            fin = kit.prism("fin", [(2.18, 1.66), (2.24, 1.66), (2.3, 0.9), (2.24, 0.9)], "Y",
                            6.0, 6.6, "Trim")
            if side < 0:
                kit.transform(fin, Matrix.Scale(-1, 4, (1, 0, 0)))
            extras += shaded(fin)
    else:
        extras += shaded(blade(master, 0.56, 0.09, 0.26, 5.5, "Carbon"))
        for side in (-1, 1):
            for z, length in ((1.12, 1.0), (1.5, 0.8)):
                # Canards: small angled wings on the corners.
                canard = kit.mesh("canard", [
                    (2.45, 6.35, z), (3.1, 6.05 - length * 0.35, z + 0.22),
                    (2.75, 5.95 - length * 0.35, z + 0.3), (2.6, 5.85 - length * 0.3, z + 0.3),
                    (2.45, 6.35, z + 0.05), (3.1, 6.05 - length * 0.35, z + 0.27),
                    (2.75, 5.95 - length * 0.35, z + 0.35), (2.6, 5.85 - length * 0.3, z + 0.35),
                ], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6),
                    (3, 0, 4, 7)], "Carbon")
                plate_x = sorted((side * 2.82, side * 2.88))
                if side < 0:
                    kit.transform(canard, Matrix.Scale(-1, 4, (1, 0, 0)))
                extras += shaded(canard)
            extras += shaded(kit.prism("plate", [(5.6, 0.5), (6.55, 0.5), (6.3, 0.86),
                                                 (5.6, 0.95)], "X", *plate_x, "Carbon"))
    return finish(bumper, master) + extras


def rear(master, style):
    bumper = kit.copy(master, "rear")
    keep(bumper, rear_volume())
    cut(bumper, *wheel_cutters())
    cut(bumper, kit.prism("plate", [(-0.85, 1.55), (0.85, 1.55), (0.78, 1.95), (-0.78, 1.95)],
                          "Y", -8.5, -6.9, "Trim"))
    width = {"stock": 1.95, "street": 2.15, "track": 2.3}[style]
    top = {"stock": 1.2, "street": 1.32, "track": 1.42}[style]
    cut(bumper, kit.prism("diffuser", [(-width, 0), (width, 0), (width - 0.25, top),
                                       (-width + 0.25, top)], "Y", -8.5, -6.45, "Trim"))
    extras = []
    if style != "stock":
        for outline in both([(2.28, 1.85), (2.62, 1.8), (2.56, 1.3), (2.36, 1.2)]):
            cut(bumper, kit.prism("vent", outline, "Y", -8.5, -6.3, "Trim"))

    mat = "Carbon" if style == "track" else "Trim"
    reach = {"stock": -6.95, "street": -7.1, "track": -7.25}[style]
    count = {"stock": 3, "street": 5, "track": 7}[style]
    # A ramp rising to the rear, with fins that follow the bumper's curve.
    ramp = [(-5.9, 0.45), (reach + 0.25, 0.86), (reach + 0.25, 0.93), (-5.9, 0.55)]
    extras += shaded(kit.prism("ramp", ramp, "X", -width + 0.5, width - 0.5, mat))
    for index in range(count):
        x = (index - (count - 1) / 2) * (2 * (width - 0.45) / max(count - 1, 1))
        end = reach + 0.45 * (abs(x) / 2.4) ** 2
        drop = 0.5 if style == "track" else 0.58
        extras += shaded(kit.prism("fin", [(-6.1, drop), (end + 0.12, drop + 0.1),
                                           (end, drop + 0.25), (end + 0.14, top),
                                           (-6.4, top)], "X", x - 0.025, x + 0.025, mat))

    def pipe(x, z, radius, end):
        profile = [(-0.5, radius), (0.5, radius), (0.52, radius - 0.02), (0.5, radius - 0.04),
                   (-0.3, radius - 0.05), (-0.3, 0.005), (-0.5, 0.005)]
        tip = kit.revolve("pipe", profile, "Chrome", 16)
        return kit.transform(tip, Matrix.Translation((x, end + 0.5, z))
                             @ Matrix.Rotation(math.radians(-90), 4, "Z"))

    if style == "stock":
        extras += shaded(pipe(-1.3, 1.04, 0.15, -7.04), pipe(1.3, 1.04, 0.15, -7.04))
    elif style == "street":
        extras += shaded(*[pipe(x, 1.1, 0.15, -7.12) for x in (-1.62, -1.24, 1.24, 1.62)])
    else:
        extras += shaded(pipe(-0.19, 1.18, 0.16, -7.32), pipe(0.19, 1.18, 0.16, -7.32))
    return finish(bumper, master) + extras


def skirts(master, style):
    sill = kit.copy(master, "skirts")
    keep(sill, skirt_volume())
    cut(sill, *wheel_cutters(), kit.box("middle", (-1.9, 1.9), (-4, 4), (0, 2), "Trim"))
    extras = []
    for side in (-1, 1):
        if style == "stock":
            shape, mat = [(2.5, 0.46), (2.82, 0.46), (2.84, 0.6), (2.5, 0.62)], "Trim"
        elif style == "street":
            shape, mat = [(2.5, 0.4), (3.02, 0.4), (3.02, 0.47), (2.8, 0.62), (2.5, 0.62)], "Trim"
        else:
            shape, mat = [(2.5, 0.36), (3.16, 0.36), (3.16, 0.42), (2.8, 0.46), (2.5, 0.6)], \
                "Carbon"
        lip = kit.prism("lip", shape, "Y", -3.15, 3.15, mat)
        parts = [lip]
        if style == "street":
            parts.append(kit.prism("fin", [(-2.0, 0.44), (-3.1, 0.44), (-3.12, 0.98),
                                           (-2.9, 0.98)], "X", 2.9, 2.97, mat))
        elif style == "track":
            for y in (-2.9, 2.35):
                parts.append(kit.prism("fin", [(y + 0.5, 0.4), (y - 0.15, 0.4), (y - 0.15, 0.86),
                                               (y, 0.86)], "X", 3.1, 3.16, mat))
        if side < 0:
            for part in parts:
                kit.transform(part, Matrix.Scale(-1, 4, (1, 0, 0)))
        extras += shaded(*parts)
    return finish(sill, master) + extras


def hood(master, style):
    panel = kit.copy(master, "hood")
    if style == "scoop":
        # Raised centre, fading to nothing at the edges.
        def lift(points):
            x, y, z = points.T
            across = np.clip((1.15 - np.abs(x)) / 0.35, 0, 1)
            along = np.clip((y - 2.9) / 0.6, 0, 1) * np.clip((5.9 - y) / 1.4, 0, 1)
            top = np.clip((z - 2.2) / 0.2, 0, 1)
            return np.stack([x, y, z + across * along * top * 0.12], axis=1)
        kit.deform(panel, lift)
    else:
        def crease(points):
            x, y, z = points.T
            ridge = np.exp(-(((np.abs(x) - 1.25) / 0.28) ** 2)) * np.clip((y - 2.2) / 1, 0, 1)
            return np.stack([x, y, z + ridge * np.clip((z - 2.2) / 0.2, 0, 1) * 0.07], axis=1)
        kit.deform(panel, crease)
    reference = kit.copy(panel, "hood_reference")
    keep(panel, hood_volume())
    extras = []
    if style == "vented":
        for outline in both([(0.45, 4.1), (1.2, 4.35), (1.2, 5.1), (0.45, 4.85)]):
            cut(panel, kit.prism("vent", outline, "Z", 2.52, 4, "Trim"))
        for side in (-1, 1):
            for index in range(3):
                y = 4.36 + index * 0.22
                slat = kit.mesh("slat", [
                    (0.45, y - 0.12, 2.89), (1.2, y + 0.13, 2.87), (1.2, y + 0.3, 2.74),
                    (0.45, y + 0.05, 2.76), (0.45, y - 0.12, 2.92), (1.2, y + 0.13, 2.9),
                    (1.2, y + 0.3, 2.77), (0.45, y + 0.05, 2.79),
                ], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6),
                    (3, 0, 4, 7)], "Carbon")
                if side < 0:
                    kit.transform(slat, Matrix.Scale(-1, 4, (1, 0, 0)))
                extras += shaded(slat)
    elif style == "scoop":
        sections = []
        for y, width, height in ((5.35, 0.72, 0.3), (5.1, 0.78, 0.36), (4.4, 0.78, 0.36),
                                 (3.6, 0.66, 0.2), (3.0, 0.5, 0.02)):
            floor = 2.55
            surface = 2.97 - (y - 3) * 0.085
            rise = surface + height
            sections.append([(-width - 0.14, y, floor), (-width - 0.1, y, surface),
                             (-width, y, rise - 0.06), (-width * 0.8, y, rise),
                             (width * 0.8, y, rise), (width, y, rise - 0.06),
                             (width + 0.1, y, surface), (width + 0.14, y, floor)])
        scoop = kit.round_edges(kit.loft("scoop", sections, "Paint"), 0.04, 2, 25)
        mouth = [(-0.62, 2.83), (0.62, 2.83), (0.6, 3.0), (0.5, 3.04), (-0.5, 3.04), (-0.6, 3.0)]
        cut(scoop, kit.prism("mouth", mouth, "Y", 4.7, 6, "Trim"))
        extras += finish(scoop, None)
    pieces = finish(panel, reference)
    kit.delete(reference)
    return pieces + extras


def build():
    master, cabin = master_body(), master_cabin()
    for obj in (master, cabin):
        kit.shade(obj)
    assets = {"tuner_coupe_01": {"pivot": (0, 0, 0), "objects": base(master, cabin)}}
    for style in ("stock", "street", "track"):
        for name, slot, make in (("front", "FrontBumper", front), ("rear", "RearBumper", rear),
                                 ("skirts", "SideSkirts", skirts)):
            assets[f"{name}_hoshi_{style}"] = {"pivot": PIVOTS[slot],
                                               "objects": make(master, style)}
    for style in ("stock", "vented", "scoop"):
        assets[f"hood_hoshi_{style}"] = {"pivot": PIVOTS["Hood"], "objects": hood(master, style)}
    kit.delete(master, cabin)
    return assets


def mount(rim, wing):
    """Copies a spoiler and four wheels into place on the car."""
    places = [(wing, Matrix.Translation(SPOILER_MOUNT))]
    for side in (-1, 1):
        for y in (AXLE_Y, -AXLE_Y):
            turn = Matrix.Rotation(math.pi if side < 0 else 0, 4, "Z")
            places.append((rim, Matrix.Translation((side * WHEEL_X, y, WHEEL_Z)) @ turn))
    placed = []
    for asset, matrix in places:
        for obj in asset["objects"]:
            other = kit.copy(obj)
            other.matrix_world = matrix
            placed.append(other)
    return placed


def stock_car():
    """Leaves only the complete car with its factory parts in the scene."""
    from models import spoilers, wheels

    assets = build() | wheels.build() | spoilers.build()
    for asset_id, asset in assets.items():
        asset["objects"] = list(kit.finish_asset(asset_id, asset["objects"]).values())
    body = [o for asset_id in FACTORY_BODY for o in assets[asset_id]["objects"]]
    unused = {o for asset in assets.values() for o in asset["objects"]} - set(body)
    mount(assets["wheels_hoshi_stock"], assets["spoiler_hoshi_stock"])
    kit.delete(*unused)


def preview(folder):
    assets = build()
    from models import spoilers, wheels

    rims, wings = wheels.build(), spoilers.build()
    for assets_group in (assets, rims, wings):
        for asset_id, asset in assets_group.items():
            joined = kit.finish_asset(asset_id, asset["objects"])
            asset["objects"] = list(joined.values())
            print(asset_id, len(joined), sum(kit.triangles(o) for o in joined.values()))

    looks = {
        "stock": ("stock", "stock", "wheels_hoshi_stock", "spoiler_hoshi_stock"),
        "street": ("street", "vented", "wheels_apex_five", "spoiler_street_wing"),
        "track": ("track", "scoop", "wheels_bronze_eight", "spoiler_gt_wing"),
    }
    everything = [o for g in (assets, rims, wings) for a in g.values() for o in a["objects"]]
    for look, (style, hood_style, rim, wing) in looks.items():
        shown = ["tuner_coupe_01", f"front_hoshi_{style}", f"rear_hoshi_{style}",
                 f"skirts_hoshi_{style}", f"hood_hoshi_{hood_style}"]
        visible = {o for asset_id in shown for o in assets[asset_id]["objects"]}
        for obj in everything:
            obj.hide_render = obj not in visible
        extras = mount(rims[rim], wings[wing])
        for obj in extras:
            obj.hide_render = False
        for view, angle, height in (("front", 38, 3.5), ("side", 90, 1.2), ("rear", 145, 4.5),
                                    ("nose", 5, 2.0)):
            kit.render(folder / f"hoshi_{look}_{view}.png", angle=angle, height=height,
                       distance=26, target=(0, 0, 1.9), size=(1000, 560))
        kit.delete(*extras)


FACTORY_BODY = ("tuner_coupe_01", "front_hoshi_stock", "rear_hoshi_stock", "skirts_hoshi_stock",
                "hood_hoshi_stock")
WHEEL_X = 2.62
SPOILER_MOUNT = (0, -6.5, 3.17)
