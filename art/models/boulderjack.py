"""The Boulderjack 4x4, an original crew-cab pickup, and its parts.

A tall body with a full-width dark face, squared wheel arches and an open bed. The bumpers are
separate steel pieces, so they are built on their own instead of being cut from the body.
"""

import math

import numpy as np
from mathutils import Matrix

import bodywork as bw
import kit
from bodywork import both, cut, curve, grown, inset, keep, line, patch, rounded, shaded

FRONT_AXLE, REAR_AXLE = 5.6, -5.6
WHEEL_RADIUS = 1.55
WHEEL_X = 2.98
ARCH = {"radius": 1.86, "square": 2.7}
GAP = 0.022
FLOOR_Z = 1.6
BED_FLOOR = 3.0

PIVOTS = {
    "FrontBumper": (0, 8.6, 2.2),
    "RearBumper": (0, -8.9, 2.2),
    "SideSkirts": (0, 0, 1.6),
    "Hood": (0, 6.0, 4.3),
    "Exhaust": (0, -7.6, 1.7),
    "Accessories": (0, -3.5, 4.4),
}

STATIONS = [8.75, 8.5, 8.0, 7.2, 6.2, 5.2, 4.2, 3.2, 1.6, 0.0, -1.5, -2.7, -3.8, -4.8, -5.8, -6.8,
            -7.8, -8.5, -8.8]
BOW = curve({8.75: 0.62, 7.6: 0.5, 6.0: 0.2, 4: 0, -7.0: 0, -8.8: 0.12})
LINES = {
    "rocker": (curve({8.75: 2.7, 7.5: 2.85, 5: 2.95, -8: 2.95, -8.8: 2.86}), None),
    "low": (curve({8.75: 2.94, 7.5: 3.08, 5.6: 3.2, 3: 3.16, 0: 3.14, -3: 3.16, -5.6: 3.22,
                   -8: 3.14, -8.8: 3.04}),
            curve({8.75: 2.1, 3: 2.06, 0: 2.1, -8.8: 2.16})),
    "waist": (curve({8.75: 2.96, 7.5: 3.1, 5.6: 3.22, 3: 3.04, 0: 3.0, -2.6: 3.04, -5.6: 3.24,
                     -8: 3.14, -8.8: 3.05}),
              curve({8.75: 2.6, 3: 2.5, 0: 2.56, -8.8: 2.6})),
    "shoulder": (curve({8.75: 2.97, 7.5: 3.12, 5.6: 3.26, 3: 3.2, 0: 3.18, -2.6: 3.2, -5.6: 3.3,
                        -8: 3.2, -8.8: 3.08}),
                 curve({8.75: 3.42, 5.6: 3.58, 3: 3.62, -5.6: 3.72, -8.8: 3.66})),
    "crown": (curve({8.75: 2.82, 7.5: 2.94, 5.6: 3.04, 3: 3.02, 0: 3.02, -2.6: 3.04, -5.6: 3.12,
                     -8: 3.04, -8.8: 2.94}),
              curve({8.75: 3.84, 8.0: 3.98, 5.6: 4.13, 3: 4.2, 0: 4.24, -2.6: 4.3, -5.6: 4.4,
                     -8.8: 4.36})),
    "valley": (curve({8.75: 2.2, 3: 2.34, -2: 2.7, -8.8: 2.7}),
               curve({8.75: 3.88, 8.0: 4.04, 5.6: 4.2, 3: 4.32, 0: 4.32, -2.6: 4.34, -5.6: 4.43,
                      -8.8: 4.4})),
    "ridge": (curve({8.75: 1.5, 3: 1.66, -2: 1.8, -8.8: 1.8}),
              curve({8.75: 3.92, 8.0: 4.12, 5.6: 4.36, 3: 4.48, 0: 4.4, -2.6: 4.34, -5.6: 4.43,
                     -8.8: 4.4})),
    "centre": (None, curve({8.75: 3.93, 8.0: 4.14, 5.6: 4.4, 3: 4.53, 0: 4.45, -2.6: 4.34,
                            -5.6: 4.43, -8.8: 4.4})),
}


def half_section(y):
    floor = FLOOR_Z
    points = [(0, floor), (LINES["ridge"][0](y), floor), (LINES["rocker"][0](y), floor + 0.05)]
    for name in ("low", "waist", "shoulder", "crown", "valley", "ridge"):
        width, height = LINES[name]
        points.append((width(y), height(y)))
    points.append((0, LINES["centre"][1](y)))
    sign = 1 if y > 0 else -1
    return [(x, y - sign * BOW(y) * (x / 3.0) ** 2, z) for x, z in points]


def master_body():
    halves = [half_section(y) for y in STATIONS]
    return bw.shell("master", halves, {3: 0.6, 5: 0.65, 6: 0.6, 7: 0.3, 8: 0.6}, bulge=0.04)


CABIN = [
    # z, front, rear, half width
    (4.00, 3.75, -3.28, 2.96),
    (4.40, 3.25, -3.27, 2.92),
    (5.00, 2.42, -3.24, 2.80),
    (5.60, 1.62, -3.19, 2.66),
    (6.10, 0.94, -3.12, 2.50),
    (6.42, 0.36, -2.98, 2.30),
]


def master_cabin():
    rings = []
    for z, front, rear, width in CABIN:
        long = front - rear
        half = [(0, front), (width * 0.6, front - 0.08), (width * 0.93, front - 0.34),
                (width, front - long * 0.2), (width * 1.01, front - long * 0.45),
                (width * 1.0, front - long * 0.75), (width * 0.96, rear + 0.16),
                (width * 0.7, rear), (0, rear)]
        rings.append([(x, y, z) for x, y in half + [(-x, y) for x, y in half[-2:0:-1]]])
    rings.append([(x * 0.6, -1.3 + (y + 1.3) * 0.6, 6.52) for x, y, _ in rings[-1]])
    return kit.subdivide(kit.loft("cabin", rings, "Paint"), 2)


# --- Panels --------------------------------------------------------------------------------------


def across(half):
    """A whole outline from its right half."""
    return half + [(-x, z) for x, z in half[::-1] if x]


def front_space(g=0.0):
    """Where the front bumper goes. The body stops short of it."""
    return kit.prism("front", [(7.15, 0), (10, 0), (10, 2.62 + g), (7.15, 2.62 + g)], "X", -4, 4,
                     "Trim")


def rear_space(g=0.0):
    return kit.prism("rear", [(-7.3, 0), (-7.3, 2.46 + g), (-10, 2.46 + g), (-10, 0)], "X", -4, 4,
                     "Trim")


def hood_volume(g=0.0):
    half = [(0, 8.2), (1.2, 8.14), (2.0, 7.98), (2.26, 7.7), (2.34, 6.0), (2.38, 3.95), (1.2, 4.05),
            (0, 4.08)]
    outline = half + [(-x, y) for x, y in half[-2:0:-1]]
    return kit.prism("hood", grown(outline, g) if g else outline, "Z", 3.8 - g, 6, "Trim")


def wheel_cutters():
    cutters = []
    for axle in (FRONT_AXLE, REAR_AXLE):
        outline = bw.arch(axle, WHEEL_RADIUS, **ARCH, start=-70, end=250, steps=36)
        for side in (-1, 1):
            cutters.append(kit.prism("arch", outline, "X", *sorted((side * 2.0, side * 4)), "Trim"))
    return cutters


def mark(y, z, size, sign):
    """A hexagon with two peaks, the mark of Boulderjack."""
    hexagon = [(math.sin(a) * size, z + math.cos(a) * size)
               for a in (math.pi / 3 * k for k in range(6))]
    plate = kit.prism("mark", hexagon, "Y", *sorted((y, y + sign * 0.05)), "AlloyDark")
    peaks = [(-0.66, -0.4), (-0.2, 0.42), (0.02, 0.05), (0.22, 0.3), (0.66, -0.4)]
    top = kit.prism("peaks", [(x * size, z + h * size) for x, h in peaks], "Y",
                    *sorted((y + sign * 0.04, y + sign * 0.08)), "Chrome")
    return shaded(plate, top)


# --- Base truck -----------------------------------------------------------------------------------

FACE = across([(0, 3.72), (2.1, 3.72), (2.9, 3.64), (2.98, 3.3), (2.9, 2.84), (2.0, 2.78),
               (0, 2.78)])
SIDE_WINDOWS = [
    [(2.48, 4.42), (1.05, 5.82), (0.75, 5.98), (0.06, 6.02), (0.0, 4.42)],
    [(-0.26, 4.42), (-0.2, 6.02), (-2.2, 6.0), (-2.56, 5.82), (-2.72, 4.6), (-2.6, 4.42)],
]


def interior():
    parts = []
    for x in (-1.2, 1.2):
        parts += bw.seat(x, -0.6, 3.4, 1.15) + bw.seat(x, -2.35, 3.4, 1.05)
    dash = [[(x, 3.5, 3.4), (x, 3.45, 4.4), (x, 2.5, 4.4), (x, 2.15, 4.2), (x, 2.25, 3.7),
             (x, 2.7, 3.4)] for x in (-2.6, 2.6)]
    parts.append(kit.loft("dash", dash, "Trim"))
    parts.append(kit.box("console", (-0.4, 0.4), (-0.8, 2.4), (2.6, 3.5), "Trim", 0.08, 1))
    parts.append(kit.box("screen", (-0.45, 0.45), (2.08, 2.14), (3.95, 4.45), "Glass"))
    parts += bw.steering_wheel(-1.2, 1.75, 4.3, 0.42)
    return shaded(*parts)


def chassis():
    """What shows below a tall truck: frame rails, axles, springs and a driveshaft."""
    parts = [kit.box("rail", sorted((side * 1.1, side * 1.4)), (-8.3, 7.9), (1.42, 1.75), "Trim")
             for side in (-1, 1)]
    parts.append(kit.box("plate", (-1.9, 1.9), (-3.4, 3.4), (1.5, 1.8), "Trim"))
    parts.append(bw.tube("shaft", [(0.2, -5.6, 1.5), (0.2, 4.6, 1.6)], 0.1, "AlloyDark", 8))
    for axle in (FRONT_AXLE, REAR_AXLE):
        parts.append(kit.cylinder("axle", (0, axle, WHEEL_RADIUS), 0.16, 5.0, "AlloyDark", "X", 10))
        parts.append(kit.cylinder("diff", (0.2, axle, WHEEL_RADIUS), 0.42, 0.5, "AlloyDark", "Y",
                                  12))
        for side in (-1, 1):
            parts.append(bw.tube("spring", [(side * 1.95, axle - 0.35, 1.5),
                                            (side * 1.7, axle - 0.2, 2.8)], 0.17, "Brake", 8))
            parts.append(bw.tube("damper", [(side * 2.05, axle + 0.3, 1.5),
                                            (side * 1.8, axle + 0.3, 2.8)], 0.1, "Alloy", 8))
    return shaded(*parts)


def glasshouse(cabin):
    objects = []
    walls = kit.copy(cabin, "walls")
    cut(walls, inset(cabin, 0.13, "Trim"))
    keep(walls, kit.box("above", (-4, 4), (-5, 5), (4.2, 7), "Paint"))
    for outline in SIDE_WINDOWS:
        cut(walls, kit.prism("window", rounded(outline, 0.12, 2), "X", -4, 4, "Trim"))
    cut(walls, kit.prism("window", rounded([(-2.62, 3.6), (2.62, 3.6), (2.4, 4.9), (2.02, 6.12),
                                            (-2.02, 6.12), (-2.4, 4.9)], 0.2), "Y", 0.6, 5, "Trim"))
    cut(walls, kit.prism("window", rounded([(-2.1, 4.6), (2.1, 4.6), (1.9, 5.85), (-1.9, 5.85)],
                                           0.15), "Y", -4, -2.0, "Trim"))
    objects += bw.finish(walls, cabin)
    glass = inset(cabin, 0.05, "Window")
    keep(glass, kit.box("above", (-4, 4), (-4, 5), (4.22, 6.2), "Window"))
    objects += shaded(kit.reduce(glass, 0.6))
    pillar = kit.prism("pillar", [(-0.3, 4.36), (0.04, 4.36), (0.1, 6.06), (-0.24, 6.06)], "X", 1.8,
                       3.4, "Trim")
    keep(pillar, inset(cabin, -0.012, "Trim"))
    cut(pillar, inset(cabin, 0.1, "Trim"))
    return objects + bw.mirror_all(shaded(pillar))


def door_mirror():
    housing = kit.box("mirror", (-0.36, 0.36), (-0.2, 0.2), (-0.3, 0.3), "Trim", 0.09, 2)
    cap = kit.box("cap", (-0.3, 0.375), (-0.02, 0.215), (-0.05, 0.315), "Paint", 0.07, 2)
    face = kit.box("glass", (-0.29, 0.29), (-0.215, -0.19), (-0.23, 0.23), "Chrome")
    lamp = kit.box("lamp", (0.1, 0.375), (0.06, 0.213), (-0.16, -0.1), "Indicator")
    place = Matrix.Translation((3.5, 2.2, 4.66)) @ Matrix.Rotation(0.1, 4, "Z")
    for part in (housing, cap, face, lamp):
        kit.transform(part, place)
    arm = kit.box("arm", (2.75, 3.3), (2.12, 2.4), (4.38, 4.5), "Trim", 0.03, 1)
    return shaded(housing, cap, face, lamp, arm)


def lamps(master):
    """The full-width face: mesh in the middle and stacked lamps at each end."""
    surface = bw.Surface(master)
    objects = []

    def face(x, z, back=0.16):
        return surface.front(max(-2.8, min(2.8, x)), max(2.8, min(3.7, z))) - back

    grille = across([(0, 3.46), (1.72, 3.46), (1.86, 3.14), (1.72, 2.84), (0, 2.84)])
    objects.append(bw.honeycomb(grille, face, 0.44, 0.28, 0.045, 0.12))
    rail = [[(x, face(x, 3.5, 0.2), 3.55), (x, face(x, 3.5, 0.03), 3.565),
             (x, face(x, 3.5, 0.03), 3.635), (x, face(x, 3.5, 0.2), 3.65)]
            for x in (-1.85, -1, 0, 1, 1.85)]
    objects.append(kit.shade(kit.loft("bar", rail, "Headlight"), 30))
    objects += mark(face(0, 3.15, 0.1), 3.15, 0.27, 1)

    housing = [(1.98, 3.64), (2.84, 3.58), (2.9, 3.3), (2.83, 2.9), (2.04, 2.86)]
    right = [patch(master, 0.12, housing, "Y", 6.6, 10, "Glass")]
    for z in (3.04, 3.36):
        for x in (2.16, 2.42):
            y = face(x, z, 0.1)
            right.append(kit.box("projector", (x - 0.1, x + 0.1), (y - 0.2, y + 0.02),
                                 (z - 0.1, z + 0.1), "Headlight", 0.03, 1))
    bracket = [(2.58, 3.56), (2.8, 3.54), (2.86, 3.3), (2.79, 2.94), (2.56, 2.92), (2.56, 2.99),
               (2.72, 3.01), (2.78, 3.3), (2.73, 3.47), (2.58, 3.49)]
    right.append(patch(master, 0.07, bracket, "Y", 6.6, 10, "Indicator"))
    return objects + bw.mirror_all(shaded(*right))


def base(master, cabin):
    objects = []
    body = kit.copy(master, "body")
    cut(body, *wheel_cutters(), front_space(GAP), rear_space(GAP), hood_volume(GAP))
    cut(body, kit.box("tub", (-2.68, 2.68), (-3.08, 3.4), (2.7, 7), "Trim"))
    cut(body, kit.box("bed", (-2.72, 2.72), (-8.46, -3.6), (BED_FLOOR, 7), "Trim", 0.06, 1))
    cut(body, kit.prism("face", rounded(FACE, 0.14), "Y", 7.95, 10, "Trim"))
    # The cab and the bed are separate, with daylight between them.
    cut(body, kit.box("split", (-4, 4), (-3.46, -3.37), (2.0, 7), "Trim"))

    lamp = [(2.5, 4.16), (3.3, 4.14), (3.3, 3.06), (2.62, 3.06), (2.62, 3.42), (2.5, 3.5)]
    for outline in both(lamp):
        cut(body, kit.prism("lamp", outline, "Y", -10, -8.1, "Trim"))
    right = [patch(master, 0.04, lamp, "Y", -10, -8.2, "Glass")]
    # Three stacked bars, the middle one for reversing.
    for low, high, inner, mat in ((3.78, 4.04, 2.62, "Taillight"), (3.48, 3.68, 2.74, "Headlight"),
                                  (3.14, 3.38, 2.74, "Taillight")):
        bar = [(inner, low), (3.3, low), (3.3, high), (inner, high)]
        right.append(patch(master, 0.02, bar, "Y", -10, -8.25, mat))
    objects += bw.mirror_all(shaded(*right))

    for side in (-1, 1):
        low, high = sorted((side * 2.75, side * 3.6))
        front_door = [(2.62, 4.4), (2.7, 3.6), (2.62, 1.98), (-0.1, 1.98), (-0.14, 4.4)]
        rear_door = [(-0.1, 1.98), (-3.02, 1.98), (-3.06, 2.5), (-3.06, 4.4)]
        cut(body, *line(front_door, 0.045, "X", low, high), *line(rear_door, 0.045, "X", low, high))
        # A vent in the fender, behind the front wheel.
        vent = [(3.5, 3.86), (3.16, 3.9), (3.0, 3.2), (3.14, 2.9), (3.24, 2.96), (3.3, 3.4)]
        cut(body, kit.prism("vent", vent, "X", *sorted((side * 2.95, side * 4)), "Trim"))
    tailgate = [(-2.44, 4.6), (-2.4, 2.66), (2.4, 2.66), (2.44, 4.6)]
    cut(body, *line(tailgate, 0.045, "Y", -10, -8.5))
    cut(body, kit.prism("latch", rounded([(-0.5, 3.86), (0.5, 3.86), (0.42, 4.08), (-0.42, 4.08)],
                                         0.05, 2), "Y", -10, -8.68, "Trim"))
    surface = bw.Surface(master)
    for y in (0.36, -2.6):
        grip = kit.box("grip", (3.17, 3.3), (y - 0.3, y + 0.3), (3.78, 3.9), "Trim", 0.035, 1)
        objects += bw.mirror_all(shaded(grip))
    objects += bw.finish(body, master, 0.7)
    objects += mark(surface.rear(0, 3.3) + 0.02, 3.3, 0.22, -1)

    # Tubs over the rear wheels, which rise through the bed floor.
    tub = kit.prism("tub", bw.arch(REAR_AXLE, WHEEL_RADIUS, ARCH["radius"] + 0.1, ARCH["square"],
                                   0, 180, 24), "X", 1.85, 2.8, "Trim")
    cut(tub, kit.prism("arch", bw.arch(REAR_AXLE, WHEEL_RADIUS, **ARCH, start=-70, end=250,
                                       steps=36), "X", 1.95, 3, "Trim"),
        kit.box("below", (1, 3), (-9, -2), (0, BED_FLOOR - 0.1), "Trim"))
    objects += bw.mirror_all(shaded(tub))

    # Ribs on the bed floor, and caps on its sides.
    ribs = [kit.box("rib", (x - 0.1, x + 0.1), (-8.4, -3.66), (BED_FLOOR, BED_FLOOR + 0.05),
                    "Trim") for x in (-2.0, -1.2, -0.4, 0.4, 1.2, 2.0)]
    objects += shaded(*ribs)
    cap = [[(2.66, y, surface.top(2.86, y) - 0.06), (2.66, y, surface.top(2.86, y) + 0.05),
            (3.0, y, surface.top(2.96, y) + 0.04), (3.06, y, surface.top(2.96, y) - 0.04)]
           for y in (-3.5, -4.8, -6.5, -8.4)]
    objects += bw.mirror_all(shaded(kit.loft("bed_cap", cap, "Trim")))

    objects += lamps(master) + glasshouse(cabin) + interior() + chassis()
    objects += bw.mirror_all(door_mirror())
    cowl = kit.prism("cowl", [(-2.3, 3.4), (2.3, 3.4), (2.3, 4.02), (-2.3, 4.02)], "Z", 4.2, 4.46,
                     "Trim")
    return objects + shaded(cowl)


# --- Front and rear bumpers --------------------------------------------------------------------------


def wrap(name, profile, mat, half_width=3.2, corner=0.9, sweep=0.95, bevel=0.03):
    """A steel bumper: an outline in (distance ahead, height) bent around the front of the truck.

    It runs straight across the middle and angles back at the corners.
    """
    path = [(-half_width, -sweep), (-half_width + corner, -0.2), (-1.1, 0), (1.1, 0),
            (half_width - corner, -0.2), (half_width, -sweep)]
    sections = [[(x, back + ahead, z) for ahead, z in profile] for x, back in path]
    return kit.round_edges(kit.loft(name, sections, mat), bevel, 1, 25)


def hooks(y, z, x=1.35):
    """A pair of tow hooks."""
    path = [(x, y - 0.5, z), (x, y + 0.1, z), (x + 0.12, y + 0.22, z), (x + 0.3, y + 0.22, z),
            (x + 0.36, y + 0.1, z)]
    return bw.mirror_all([kit.shade(bw.tube("hook", path, 0.055, "Brake", 6))])


def light_bar(name, width, place, height=0.14, sign=1):
    """A slim LED bar, facing the nose when `sign` is 1."""
    x, y, z = place
    front_y, glow = sorted((y - sign * 0.16, y + sign * 0.04)), sorted((y, y + sign * 0.055))
    parts = [kit.box(name, (x - width / 2, x + width / 2), front_y, (z, z + height), "Trim", 0.02,
                     1)]
    cells = max(2, round(width / 0.55))
    step = (width - 0.08) / cells
    for index in range(cells):
        left = x - width / 2 + 0.04 + index * step
        parts.append(kit.box("cells", (left + 0.02, left + step - 0.02), glow,
                             (z + 0.03, z + height - 0.03), "Headlight"))
    return shaded(*parts)


def round_lamp(x, y, z, radius=0.2):
    body = kit.cylinder("lamp", (x, y - 0.12, z), radius, 0.26, "Trim", "Y", 18)
    glow = kit.cylinder("glow", (x, y + 0.01, z), radius * 0.82, 0.04, "Headlight", "Y", 18)
    guard = kit.box("guard", (x - 0.018, x + 0.018), (y + 0.02, y + 0.05), (z - radius, z + radius),
                    "Trim")
    return shaded(body, glow, guard)


def shackle(x, y, z, sign=1):
    plate = kit.box("shackle_plate", (x - 0.05, x + 0.05), sorted((y - sign * 0.1, y + sign * 0.2)),
                    (z - 0.15, z + 0.15), "AlloyDark", 0.02, 1)
    ring = [(x + 0.13 * math.sin(a), y + sign * (0.16 + 0.04 * (1 - math.cos(a))),
             z - 0.1 - 0.15 * (1 - math.cos(a)))
            for a in (2 * math.pi * k / 10 for k in range(10))]
    return shaded(plate) + [kit.shade(bw.tube("shackle", ring, 0.036, "Brake", 6, True))]


def skid(y, low, high, mat, width=1.5):
    """A ribbed plate that curves under the nose."""
    plate = kit.loft("skid", [[(-w, yy, z), (w, yy, z), (w, yy - 0.06, z - 0.05),
                               (-w, yy - 0.06, z - 0.05)]
                              for yy, z, w in ((y, high, width), (y - 0.25, low + 0.16, width * 0.95),
                                               (y - 0.8, low, width * 0.82), (y - 1.7, low, 1.1))],
                     mat)
    ribs = [kit.prism("rib", [(y + 0.02, high - 0.06), (y - 0.22, low + 0.16), (y - 0.8, low + 0.02),
                              (y - 0.8, low - 0.06), (y - 0.26, low + 0.06), (y + 0.03, high - 0.12)],
                      "X", x - 0.06, x + 0.06, "AlloyDark") for x in (-0.8, 0, 0.8)]
    return shaded(plate, *ribs)


def front(style):
    if style == "stock":
        lower = [(7.95, 1.6), (8.67, 1.62), (8.81, 1.8), (8.81, 2.08), (8.69, 2.2), (7.95, 2.2)]
        upper = [(7.95, 2.2), (8.71, 2.2), (8.85, 2.28), (8.85, 2.5), (8.71, 2.6), (7.95, 2.6)]
        bar, top = wrap("bumper", lower, "Trim"), wrap("bumper_top", upper, "Paint")
        opening = rounded([(-1.1, 1.74), (1.1, 1.74), (1.22, 2.12), (-1.22, 2.12)], 0.06, 2)
        cut(bar, kit.prism("intake", opening, "Y", 8.4, 10, "Trim"))
        extras = [bw.honeycomb(opening, lambda x, z: 8.76, 0.3, 0.18, 0.03, 0.1)]
        extras += skid(8.78, 1.3, 1.64, "AlloyDark", 1.35) + hooks(8.66, 1.72)
        extras += bw.mirror_all(shaded(kit.transform(
            kit.box("fog", (-0.26, 0.26), (-0.1, 0.03), (1.85, 2.01), "Headlight", 0.02, 1),
            Matrix.Translation((2.56, 8.395, 0)) @ Matrix.Rotation(math.radians(-39.8), 4, "Z"))))
        return bw.finish(bar) + bw.finish(top) + extras

    if style == "winch":
        plate = [(7.85, 1.72), (8.75, 1.72), (8.95, 1.92), (8.99, 2.3), (8.87, 2.56), (7.85, 2.56)]
        bar = wrap("bumper", plate, "Trim", 3.3, 1.1, 0.9, 0.04)
        cut(bar, kit.box("well", (-0.86, 0.86), (8.5, 10), (1.95, 2.42), "Trim"))
        for x in (-2.05, 2.05):
            cut(bar, kit.box("slot", (x - 0.34, x + 0.34), (8.62, 10), (2.1, 2.34), "Trim"))
        extras = [kit.shade(kit.cylinder("drum", (0, 8.76, 2.2), 0.17, 1.2, "Alloy", "X", 16))]
        for x in (-0.68, 0.68):
            extras += shaded(kit.box("motor", (x - 0.14, x + 0.14), (8.52, 8.96), (1.98, 2.4),
                                     "AlloyDark", 0.04, 1))
        extras += shaded(kit.box("fairlead", (-0.34, 0.34), (8.98, 9.04), (1.97, 2.08), "Alloy", 0.02,
                                 1))
        extras.append(kit.shade(bw.tube("winch_hook", [(0.05, 9.04, 2.03), (0.05, 9.18, 1.98),
                                                       (0.0, 9.2, 1.82), (-0.1, 9.16, 1.8)], 0.04,
                                        "Brake", 6)))
        hoop = bw.bend([(-1.5, 8.82, 2.5), (-1.28, 8.98, 3.3), (1.28, 8.98, 3.3), (1.5, 8.82, 2.5)],
                       0.35)
        extras.append(kit.shade(bw.tube("hoop", hoop, 0.085, "Trim", 10)))
        extras += shaded(bw.tube("cross", [(-1.36, 8.94, 2.95), (1.36, 8.94, 2.95)], 0.06, "Trim", 8))
        extras += light_bar("bar", 1.9, (0, 8.98, 2.99))
        extras += shackle(-1.2, 9.0, 2.12) + shackle(1.2, 9.0, 2.12)
        for x in (-2.05, 2.05):
            extras += light_bar("fog", 0.6, (x, 8.72, 2.15))
        extras += skid(8.9, 1.28, 1.76, "Alloy", 1.3)
        return bw.finish(bar) + extras

    # Prerunner: bent tubes around a tall skid plate and three round lamps.
    extras = []
    for z, reach, width in ((1.75, 0.15, 1.9), (2.5, 0.05, 2.7)):
        path = bw.bend([(-width - 0.25, 7.35, z + 0.1), (-width, 8.45, z), (-0.95, 8.95 + reach, z),
                        (0.95, 8.95 + reach, z), (width, 8.45, z), (width + 0.25, 7.35, z + 0.1)], 0.3)
        extras.append(kit.shade(bw.tube("tube", path, 0.095, "Trim", 10)))
    for x in (-1.5, -0.85, 0.85, 1.5):
        top_y = 9.0 if abs(x) < 1 else 8.8
        extras.append(kit.shade(bw.tube("upright", [(x, top_y + 0.07, 1.75), (x, top_y, 2.5)], 0.06,
                                        "Trim", 8)))
    upper = bw.bend([(-1.15, 8.95, 2.5), (-0.95, 8.9, 3.02), (0.95, 8.9, 3.02), (1.15, 8.95, 2.5)], 0.25)
    extras.append(kit.shade(bw.tube("hoop", upper, 0.075, "Trim", 8)))
    for x in (-0.55, 0, 0.55):
        extras += round_lamp(x, 9.02, 2.76, 0.21)
    extras += skid(9.12, 1.3, 2.38, "Alloy", 0.95) + hooks(8.72, 1.76, 1.12)
    valance = [(7.4, 2.1), (8.25, 2.1), (8.35, 2.3), (8.32, 2.6), (7.4, 2.6)]
    return extras + bw.finish(wrap("valance", valance, "Trim", 3.05))


def rear(style):
    if style == "tube":
        extras = []
        for z, reach in ((1.8, 0.0), (2.34, 0.1)):
            path = bw.bend([(-2.9, -7.6, z), (-2.7, -8.7, z), (-1.2, -9.05 - reach, z),
                            (1.2, -9.05 - reach, z), (2.7, -8.7, z), (2.9, -7.6, z)], 0.3)
            extras.append(kit.shade(bw.tube("tube", path, 0.095, "Trim", 10)))
        for x in (-1.9, -0.7, 0.7, 1.9):
            y = -9.07 if abs(x) < 1 else -8.95
            extras.append(kit.shade(bw.tube("upright", [(x, y, 1.8), (x, y - 0.03, 2.34)], 0.06,
                                            "Trim", 8)))
        panel = kit.box("panel", (-2.7, 2.7), (-8.6, -8.0), (1.95, 2.44), "Trim", 0.04, 1)
        return extras + shaded(panel) + light_bar("rear_bar", 1.1, (0, -9.12, 2.0), 0.14, -1)

    mat = "Trim" if style == "stock" else "AlloyDark"
    profile = {"stock": [(0.95, 1.86), (0.02, 1.86), (-0.12, 2.0), (-0.12, 2.3), (0.0, 2.42),
                         (0.95, 2.42)],
               "steel": [(1.0, 1.7), (0.0, 1.7), (-0.3, 1.95), (-0.32, 2.3), (-0.2, 2.44),
                         (1.0, 2.44)]}[style]
    path = [(-3.2, 0.5), (-2.75, 0.04), (-1.2, 0), (1.2, 0), (2.75, 0.04), (3.2, 0.5)]
    bar = kit.loft("bumper", [[(x, -8.85 + back + a, z) for a, z in profile] for x, back in path], mat)
    kit.round_edges(bar, 0.03, 1, 25)
    cut(bar, kit.prism("plate", [(-0.75, 1.98), (0.75, 1.98), (0.75, 2.3), (-0.75, 2.3)], "Y", -10,
                       -8.88, "Trim"))
    extras = shaded(kit.box("hitch", (-0.2, 0.2), (-9.02, -8.2), (1.5, 1.8), "AlloyDark", 0.03, 1))
    if style == "stock":
        for x in (-2.0, 2.0):
            extras += shaded(kit.box("step", (x - 0.45, x + 0.45), (-8.95, -8.5), (2.4, 2.45),
                                     "AlloyDark", 0.015, 1))
            extras += shaded(kit.box("reflector", (x - 0.25, x + 0.25), (-8.985, -8.9), (2.06, 2.14),
                                     "Taillight"))
    else:
        for x in (-1.15, 1.15):
            extras += shackle(x, -9.12, 2.1, -1)
        for x in (-2.05, 2.05):
            extras += light_bar("work", 0.6, (x, -9.12, 2.06), 0.15, -1)
    return bw.finish(bar) + extras


# --- Sides ---------------------------------------------------------------------------------------------


def flare(surface, axle, rise, wide, mat, bolted):
    """A squared wheel arch cover that follows the body."""
    inner = bw.arch(axle, WHEEL_RADIUS, 1.84, 2.7, 3, 177, 26)
    outer = bw.arch(axle, WHEEL_RADIUS, 1.84 + wide, 2.9, 3, 177, 26)
    sections, bolts = [], []

    def side(y, z):
        return surface.side(y, max(1.95, min(3.95, z)))

    for index, ((iy, iz), (oy, oz)) in enumerate(zip(inner, outer)):
        my, mz = iy + (oy - iy) * 0.7, iz + (oz - iz) * 0.7
        sections.append([(side(iy, iz) + rise - 0.03, iy, iz), (side(my, mz) + rise, my, mz),
                         (side(oy, oz) + 0.04, oy, oz), (side(oy, oz) - 0.1, oy, oz),
                         (side(iy, iz) - 0.12, iy, iz)])
        if bolted and index % 4 == 1:
            bolts.append(kit.cylinder("bolt", (side(my, mz) + rise * 0.86, my, mz), 0.05, 0.1, "Alloy",
                                      "X", 6))
    return [kit.shade(kit.loft("flare", sections, mat), 28)] + shaded(*bolts)


def sides(surface, style):
    parts = []
    if style == "stock":
        for axle in (FRONT_AXLE, REAR_AXLE):
            parts += flare(surface, axle, 0.16, 0.24, "Trim", False)
        parts += shaded(kit.box("step", (2.75, 3.42), (-3.1, 3.1), (1.5, 1.62), "Trim", 0.04, 1))
        for index in range(7):
            y = -2.5 + index * 0.83
            parts += shaded(kit.box("tread", (2.95, 3.36), (y - 0.26, y + 0.26), (1.61, 1.645),
                                    "AlloyDark"))
    elif style == "street":
        for axle in (FRONT_AXLE, REAR_AXLE):
            parts += flare(surface, axle, 0.2, 0.2, "Paint", False)
        board = [(2.7, 1.3), (3.34, 1.3), (3.42, 1.42), (3.34, 1.62), (2.7, 1.78)]
        parts += shaded(kit.round_edges(kit.prism("board", board, "Y", -3.3, 3.3, "Paint"), 0.03, 1))
        parts += shaded(kit.box("strip", (3.3, 3.43), (-3.1, 3.1), (1.36, 1.4), "Chrome"))
    else:
        for axle in (FRONT_AXLE, REAR_AXLE):
            parts += flare(surface, axle, 0.3, 0.3, "Trim", True)
        rail = bw.bend([(2.6, 3.35, 1.6), (3.4, 3.05, 1.5), (3.4, -3.05, 1.5), (2.6, -3.35, 1.6)], 0.3)
        parts.append(kit.shade(bw.tube("slider", rail, 0.1, "Trim", 10)))
        parts.append(kit.shade(bw.tube("slider", [(2.95, 3.1, 1.5), (2.95, -3.1, 1.5)], 0.08, "Trim",
                                       8)))
        for y in (-2.6, -1.3, 0, 1.3, 2.6):
            parts.append(kit.shade(bw.tube("strut", [(2.1, y, 1.62), (3.4, y, 1.5)], 0.06, "Trim", 6)))
        armour = [[(surface.side(y, 2.1) + out, y, z) for out, z in
                   ((-0.05, 1.72), (0.03, 1.72), (0.05, 2.16), (-0.05, 2.2))]
                  for y in (-3.0, -1.5, 0, 1.5, 3.0)]
        parts += shaded(kit.loft("armour", armour, "Trim"))
    return bw.mirror_all(parts)


# --- Hoods ------------------------------------------------------------------------------------------------


def hood(master, style):
    panel = kit.copy(master, "hood")
    if style == "scoop":
        def shape(points):
            x, y, z = points.T
            lift = (bw.smoothstep((1.18 - np.abs(x)) / 0.22) * bw.smoothstep((y - 3.9) / 0.5)
                    * bw.smoothstep((7.0 - y) / 0.35) * bw.smoothstep((z - 3.8) / 0.15))
            return np.stack([x, y, z + lift * 0.26], axis=1)
        kit.deform(panel, shape)
    reference = kit.copy(panel, "hood_reference")
    surface = bw.Surface(panel)
    keep(panel, hood_volume())
    extras = []

    def slats(outline, count, mat="Trim"):
        for side in both(outline):
            cut(panel, kit.prism("vent", side, "Z", 4.0, 6, "Trim"))
        xs, ys = [p[0] for p in outline], [p[1] for p in outline]
        made = []
        for index in range(count):
            y = min(ys) + (max(ys) - min(ys)) * (index + 0.5) / count
            rows = []
            for x in (min(xs) - 0.04, max(xs) + 0.04):
                z = surface.top(x, y) - 0.03
                rows.append([(x, y + 0.14, z - 0.14), (x, y - 0.14, z), (x, y - 0.14, z + 0.035),
                             (x, y + 0.14, z - 0.1)])
            slat = kit.loft("slat", rows, mat)
            made += shaded(keep(slat, kit.prism("vent", outline, "Z", 3, 6, mat)))
        return bw.mirror_all(made)

    if style == "scoop":
        mouth = [(-0.94, 4.33), (0.94, 4.33), (0.9, 4.5), (-0.9, 4.5)]
        cut(panel, kit.prism("mouth", mouth, "Y", 6.3, 9, "Trim"))
        extras += slats([(1.4, 4.6), (2.05, 4.75), (2.05, 5.7), (1.5, 5.55)], 4)
        extras.append(bw.honeycomb(mouth, lambda x, z: 6.62, 0.22, 0.12, 0.02, 0.08))
    elif style == "extractor":
        extras += slats([(0.3, 4.9), (1.9, 5.3), (1.8, 7.0), (0.3, 6.7)], 7, "AlloyDark")
        pin = kit.cylinder("pin", (1.95, 7.6, surface.top(1.95, 7.6) + 0.01), 0.09, 0.05, "Chrome",
                           "Z", 14)
        extras += bw.mirror_all(shaded(pin))
    else:
        extras += slats([(1.35, 4.5), (1.98, 4.62), (1.95, 5.2), (1.45, 5.1)], 2)
    pieces = bw.finish(panel, reference, 0.85)
    if style == "extractor":
        # A flat black panel between the fenders, against glare.
        for piece in pieces:
            if piece.data.materials[0].name == "Paint":
                piece.data.materials[0] = kit.material("Carbon")
    kit.delete(reference)
    return pieces + extras


# --- Exhausts and bed equipment ---------------------------------------------------------------------------


def exhaust(style):
    if style == "stacks":
        parts = []
        path = bw.bend([(2.3, -3.85, BED_FLOOR), (2.3, -3.85, 6.5), (2.3, -4.17, 7.0)], 0.4)
        parts.append(kit.shade(bw.tube("stack", path, 0.17, "Chrome", 14)))
        parts.append(kit.shade(bw.tube("shield", [(2.3, -3.85, 4.6), (2.3, -3.85, 5.9)], 0.215,
                                       "AlloyDark", 14)))
        mouth = kit.cylinder("mouth", (0, 0, 0), 0.14, 0.02, "Rubber", "Z", 14)
        turn = Matrix.Translation((2.3, -4.175, 7.008)) @ Matrix.Rotation(math.radians(32.6), 4, "X")
        parts.append(kit.shade(kit.transform(mouth, turn)))
        parts += shaded(kit.box("flange", (2.04, 2.56), (-4.11, -3.64), (BED_FLOOR, BED_FLOOR + 0.1),
                                "AlloyDark", 0.02, 1))
        return bw.mirror_all(parts)

    def side_exit(mat, radius):
        """Leaves the body behind the rear wheel, angled outward."""
        place = Matrix.Translation((3.02, -8.05, 1.62)) @ Matrix.Rotation(math.radians(58), 4, "Z")
        tip = bw.exhaust_tip(0, 0, 0, radius, mat, 1.0, 0.9)
        pipe = bw.tube("pipe", bw.bend([(1.6, -6.9, 1.75), (1.75, -7.6, 1.66), (2.5, -7.73, 1.62)], 0.3),
                       radius * 0.75, "AlloyDark", 10)
        return [kit.shade(kit.transform(tip, place)), kit.shade(pipe)]

    if style == "stock":
        return side_exit("Alloy", 0.16)
    return bw.mirror_all(side_exit("Chrome", 0.21))


def accessory(surface, style):
    rim = surface.top(2.86, -3.4)
    if style == "stock":
        # Low rails along the bed.
        path = bw.bend([(2.86, -3.65, rim), (2.86, -3.8, rim + 0.22), (2.86, -8.0, rim + 0.26),
                        (2.86, -8.15, rim + 0.06)], 0.12)
        return bw.mirror_all([kit.shade(bw.tube("rail", path, 0.05, "AlloyDark", 8))])

    if style == "sport":
        # A swept bar behind the cab, with lights on top.
        outline = [(-3.6, rim), (-3.75, 6.25), (-4.07, 6.4), (-4.45, 6.1), (-6.0, rim + 0.02)]
        sail = kit.prism("sail", outline, "X", 2.7, 2.9, "Trim")
        for hole in ([(-3.98, 5.9), (-4.4, 5.75), (-4.65, 5.35), (-3.95, 5.35)],
                     [(-3.93, 5.2), (-4.75, 5.2), (-5.1, 4.7), (-3.88, 4.7)]):
            cut(sail, kit.prism("hole", rounded(hole, 0.07, 2), "X", 2, 4, "Trim"))
        kit.round_edges(sail, 0.03, 1, 40)
        top = kit.box("top", (-2.72, 2.72), (-4.43, -3.79), (6.1, 6.36), "Trim", 0.05, 1)
        stop = kit.box("stop", (-0.6, 0.6), (-4.47, -4.4), (6.18, 6.26), "Taillight")
        return (bw.mirror_all(shaded(sail)) + shaded(top, stop)
                + light_bar("bar", 3.4, (0, -3.85, 6.4), 0.2))

    if style == "cage":
        # A trophy-truck cage with a spare wheel lying in the bed.
        from models.more_wheels import canyon_five

        hoop = bw.bend([(2.4, -3.8, BED_FLOOR), (2.4, -3.8, 5.9), (2.0, -3.8, 6.55), (0, -3.8, 6.55)], 0.4)
        stay = bw.bend([(2.0, -3.8, 6.4), (2.1, -4.9, 6.1), (2.35, -8.1, BED_FLOOR)], 0.4)
        parts = bw.mirror_all(shaded(
            bw.tube("hoop", hoop, 0.1, "Brake", 10), bw.tube("stay", stay, 0.09, "Brake", 10),
            bw.tube("brace", [(2.4, -3.85, 3.3), (2.2, -6.1, 4.95)], 0.07, "Brake", 8)))
        parts += shaded(bw.tube("cross", [(-2.2, -6.1, 5.0), (2.2, -6.1, 5.0)], 0.08, "Brake", 8),
                        bw.tube("cross", [(-2.4, -3.8, 4.9), (2.4, -3.8, 4.9)], 0.08, "Brake", 8))
        lay = (Matrix.Translation((0, -6.2, BED_FLOOR + 0.62))
               @ Matrix.Rotation(math.radians(-18), 4, "X") @ Matrix.Rotation(math.radians(-90), 4, "Y"))
        parts += [kit.transform(part, lay) for part in canyon_five()]
        for x in (-1.5, -0.75, 0, 0.75, 1.5):
            parts += round_lamp(x, -3.6, 6.82, 0.22)
        return parts

    # Expedition: a rack over the bed with cases, jerry cans and an awning.
    right = [kit.box("post", (2.43, 2.57), (y - 0.1, y + 0.1), (rim - 1.3, 6.0), "Trim")
             for y in (-3.85, -5.9, -8.1)]
    right.append(kit.box("beam", (2.42, 2.58), (-8.3, -3.6), (5.92, 6.08), "Trim", 0.02, 1))
    right.append(kit.box("beam", (2.45, 2.55), (-8.1, -3.85), (5.1, 5.2), "Trim"))
    for y in (-4.5, -5.02):
        right.append(kit.box("can", (2.56, 2.84), (y - 0.23, y + 0.23), (4.6, 5.35), "Brake", 0.06, 1))
        right.append(kit.box("cap", (2.64, 2.76), (y - 0.18, y - 0.06), (5.34, 5.42), "AlloyDark"))
    middle = [kit.box("slat", (-2.45, 2.45), (y - 0.07, y + 0.07), (5.98, 6.06), "AlloyDark")
              for y in (-3.9, -4.7, -5.5, -6.3, -7.1, -7.95)]
    for x, y, w, d, h, mat in ((-1.1, -4.75, 1.0, 0.75, 0.62, "Alloy"), (1.1, -4.75, 1.0, 0.75, 0.62, "Alloy"),
                               (0, -6.85, 2.0, 0.95, 0.42, "AlloyDark")):
        middle.append(kit.box("case", (x - w, x + w), (y - d, y + d), (6.07, 6.07 + h), mat, 0.05, 1))
        middle.append(kit.box("lid", (x - w - 0.02, x + w + 0.02), (y - d - 0.02, y + d + 0.02),
                              (6.07 + h * 0.68, 6.07 + h * 0.74), "Trim"))
    middle.append(bw.tube("awning", [(-2.72, -8.2, 6.2), (-2.72, -3.7, 6.2)], 0.17, "Trim", 10))
    return (bw.mirror_all(shaded(*right)) + shaded(*middle)
            + light_bar("bar", 2.6, (0, -3.6, 6.1), 0.18))


# --- Assets ------------------------------------------------------------------------------------------------


def build():
    master, cabin = master_body(), master_cabin()
    for obj in (master, cabin):
        kit.shade(obj)
    surface = bw.Surface(master)
    assets = {"offroad_pickup_01": {"pivot": (0, 0, 0), "objects": base(master, cabin)}}

    def add(name, slot, objects):
        assets[name] = {"pivot": PIVOTS[slot], "objects": objects}

    for style in ("stock", "winch", "prerunner"):
        add(f"front_boulder_{style}", "FrontBumper", front(style))
    for style in ("stock", "steel", "tube"):
        add(f"rear_boulder_{style}", "RearBumper", rear(style))
    for style in ("stock", "street", "rock"):
        add(f"skirts_boulder_{style}", "SideSkirts", sides(surface, style))
    for style in ("stock", "scoop", "extractor"):
        add(f"hood_boulder_{style}", "Hood", hood(master, style))
    for style in ("stock", "dual", "stacks"):
        add(f"exhaust_boulder_{style}", "Exhaust", exhaust(style))
    for style in ("stock", "sport", "cage", "expedition"):
        add(f"bed_boulder_{style}", "Accessories", accessory(surface, style))
    kit.delete(master, cabin)
    return assets


# Paint, then front, rear, sides, hood, exhaust, bed and wheels: trucks for the previews.
LOOKS = {
    "factory": ("#B5562B", "stock", "stock", "stock", "stock", "stock", "stock",
                "wheels_boulder_stock"),
    "expedition": ("#5E6B4A", "winch", "steel", "rock", "stock", "dual", "expedition",
                   "wheels_rally_steel"),
    "desert": ("#D8D3C6", "prerunner", "tube", "rock", "extractor", "dual", "cage",
               "wheels_beadlock_eight"),
    "street": ("#23272D", "stock", "stock", "street", "scoop", "stacks", "sport",
               "wheels_canyon_five"),
}


def look(name):
    """(paint, [(asset id, matrix or None)]) for one complete truck."""
    paint, f, r, s, h, e, bed, wheel = LOOKS[name]
    parts = [(asset_id, None) for asset_id in (
        "offroad_pickup_01", f"front_boulder_{f}", f"rear_boulder_{r}", f"skirts_boulder_{s}",
        f"hood_boulder_{h}", f"exhaust_boulder_{e}", f"bed_boulder_{bed}")]
    for side in (-1, 1):
        for y in (FRONT_AXLE, REAR_AXLE):
            parts.append((wheel, Matrix.Translation((side * WHEEL_X, y, WHEEL_RADIUS))
                          @ Matrix.Rotation(math.pi if side < 0 else 0, 4, "Z")))
    return paint, parts


VIEWS = {
    "front": {"angle": 36, "height": 2.4, "distance": 33, "target": (0, 0, 2.9)},
    "side": {"angle": 90, "height": 0.6, "distance": 36, "target": (0, 0, 2.9)},
    "rear": {"angle": 146, "height": 4.6, "distance": 33, "target": (0, 0, 2.9)},
    "nose": {"angle": 8, "height": 1.0, "distance": 33, "target": (0, 0, 2.9)},
}


def stock_car():
    """Leaves only the complete car with its factory parts in the scene."""
    from models import more_wheels

    bw.leave_car(build() | more_wheels.build(), look("factory")[1])


def preview(folder):
    bw.preview_looks(folder, "boulderjack", build(), LOOKS, look, VIEWS)
