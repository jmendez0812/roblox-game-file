"""The Solvane GT, an original wide grand tourer, and its parts.

Long hood, low nose, a fastback roof and rear fenders that stand above the deck. As on the
Hoshi RS, one smooth body is cut into panels so that every part meets its neighbours.
"""

import math

import numpy as np
from mathutils import Matrix

import bodywork as bw
import kit
from bodywork import both, cut, curve, grown, inset, keep, line, patch, rounded, shaded

FRONT_AXLE, REAR_AXLE = 5.0, -4.6
ARCH_RADIUS = 1.36
WHEEL_RADIUS = 1.2
WHEEL_X = 2.77
GAP = 0.018

# --- The body's shape: functions of the distance along the car, nose at +Y ---------------------

NOSE, TAIL = 7.9, -7.95
STATIONS = [7.9, 7.6, 7.1, 6.4, 5.7, 5.0, 4.2, 3.3, 2.2, 1.0, -0.4, -1.8, -3.0, -3.9, -4.7,
            -5.5, -6.3, -7.0, -7.55, -7.95]
BOW = curve({7.9: 1.3, 7.1: 1.1, 6.4: 0.72, 5.0: 0.15, 3.5: 0, -5.0: 0.0, -6.3: 0.2, -7.2: 0.5,
             -7.95: 0.72})
FLOOR = curve({7.9: 0.82, 7.3: 0.58, 6.4: 0.5, -5.5: 0.52, -6.6: 0.66, -7.4: 0.86, -7.95: 1.08})
# Each line is (half width, height).
LINES = {
    "rocker": (curve({7.9: 2.3, 7.1: 2.68, 6.0: 2.76, 3.0: 2.74, 0: 2.74, -3: 2.8, -6: 2.7,
                      -7.2: 2.45, -7.95: 2.1}), None),
    "low": (curve({7.9: 2.52, 7.1: 2.92, 6.0: 3.04, 5.0: 3.06, 3.0: 3.0, 1.0: 2.98, -1.0: 3.0,
                   -3: 3.08, -4.6: 3.14, -6: 2.98, -7.2: 2.7, -7.95: 2.36}),
            curve({7.9: 1.12, 5.0: 1.0, 3: 0.98, 0: 1.12, -2.5: 1.36, -5: 1.3, -7.95: 1.4})),
    "waist": (curve({7.9: 2.6, 7.1: 2.97, 6.0: 3.08, 5.0: 3.1, 3.2: 2.9, 1.5: 2.76, -0.5: 2.76,
                     -2.2: 2.92, -4.6: 3.2, -6: 3.06, -7.2: 2.8, -7.95: 2.5}),
              curve({7.9: 1.46, 5.0: 1.5, 2: 1.4, -1: 1.62, -2.5: 1.82, -5: 1.95, -7.95: 1.9})),
    "shoulder": (curve({7.9: 2.56, 7.1: 2.92, 6.0: 3.07, 5.0: 3.12, 3.2: 3.02, 1.5: 2.93,
                        -0.5: 2.93, -2.2: 3.06, -4.6: 3.26, -6: 3.14, -7.2: 2.9, -7.95: 2.62}),
                 curve({7.9: 1.8, 7.1: 1.98, 6.0: 2.2, 5.0: 2.32, 2: 2.36, -1: 2.43, -4.6: 2.62,
                        -7.95: 2.45})),
    "crown": (curve({7.9: 2.24, 7.1: 2.48, 6.0: 2.57, 5.0: 2.58, 3.2: 2.54, 1.0: 2.52, -1.5: 2.54,
                     -3.2: 2.62, -4.6: 2.7, -6: 2.62, -7.2: 2.45, -7.95: 2.28}),
              curve({7.9: 2.03, 7.1: 2.32, 6.0: 2.72, 5.0: 2.9, 4.0: 2.93, 2: 2.9, 0: 2.9,
                     -2: 2.98, -3.4: 3.12, -4.6: 3.2, -6: 3.17, -7.2: 3.05, -7.95: 2.86})),
    "valley": (curve({7.9: 1.62, 6.0: 1.86, 4.0: 1.9, 0: 1.9, -5: 1.95, -7.95: 1.7}),
               curve({7.9: 2.12, 7.1: 2.37, 6.0: 2.63, 5.0: 2.76, 3.5: 2.88, 2: 2.97, 0: 3.0,
                      -3: 3.04, -5: 3.1, -6.3: 3.12, -7.2: 3.08, -7.95: 2.93})),
    "ridge": (curve({7.9: 1.02, 6.0: 1.16, 4.0: 1.26, 2: 1.34, -5: 1.2, -7.95: 1.0}),
              curve({7.9: 2.17, 7.1: 2.43, 6.0: 2.72, 5.0: 2.87, 3.5: 2.99, 2: 3.06, 0: 3.06,
                     -3: 3.08, -5: 3.13, -6.3: 3.15, -7.2: 3.11, -7.95: 2.96})),
    "centre": (None, curve({7.9: 2.2, 7.1: 2.45, 6.0: 2.72, 5.0: 2.86, 3.5: 2.99, 2: 3.07,
                            0: 3.08, -3: 3.1, -5: 3.14, -6.3: 3.16, -7.2: 3.12, -7.95: 2.97})),
}


def half_section(y):
    floor = FLOOR(y)
    points = [(0, floor), (LINES["ridge"][0](y), floor), (LINES["rocker"][0](y), floor + 0.08)]
    for name in ("low", "waist", "shoulder", "crown", "valley", "ridge"):
        width, height = LINES[name]
        points.append((width(y), height(y)))
    points.append((0, LINES["centre"][1](y)))
    sign = 1 if y > 0 else -1
    return [(x, y - sign * BOW(y) * (x / 2.9) ** 2, z) for x, z in points]


def arch_shape(points):
    """Lifts a lip around each wheel."""
    x, y, z = points.T
    outer = bw.smoothstep((np.abs(x) - 2.3) / 0.5)
    for axle, amount in ((FRONT_AXLE, 0.17), (REAR_AXLE, 0.15)):
        distance = np.hypot(y - axle, z - WHEEL_RADIUS)
        x += np.sign(x) * bw.smoothstep((2.05 - distance) / 0.7) * outer * amount
    return np.stack([x, y, z], axis=1)


def master_body():
    halves = [half_section(y) for y in STATIONS]
    body = bw.shell("master", halves, {3: 0.5, 5: 0.4, 6: 0.3, 8: 0.35}, bulge=0.07)
    return kit.deform(body, arch_shape)


CABIN = [
    # z, front, rear, half width, half width at the rear
    (2.66, 3.0, -7.05, 2.56, 1.8),
    (3.04, 2.25, -6.45, 2.47, 1.68),
    (3.44, 1.48, -5.15, 2.32, 1.54),
    (3.82, 0.74, -3.95, 2.12, 1.42),
    (4.10, 0.08, -2.95, 1.88, 1.3),
    (4.25, -0.45, -2.15, 1.5, 1.08),
]


def master_cabin():
    rings = []
    for z, front, rear, width, tail in CABIN:
        long = front - rear
        half = [(0, front), (width * 0.55, front - 0.1), (width * 0.9, front - 0.48),
                (width, front - long * 0.24), (width * 0.99, front - long * 0.46),
                (width + (tail - width) * 0.42, front - long * 0.68),
                (width + (tail - width) * 0.9, front - long * 0.88), (tail * 0.62, rear + 0.1),
                (0, rear)]
        rings.append([(x, y, z) for x, y in half + [(-x, y) for x, y in half[-2:0:-1]]])
    rings.append([(x * 0.5, -1.25 + (y + 1.25) * 0.5, 4.3) for x, y, _ in rings[-1]])
    return kit.subdivide(kit.loft("cabin", rings, "Paint"), 2)


# --- Panels. `grow` widens a volume to leave a gap around the panel ---------------------------

# Mounting points, which are the pivots of the parts. Z is up.
PIVOTS = {
    "FrontBumper": (0, 7.0, 1.5),
    "RearBumper": (0, -7.0, 1.5),
    "SideSkirts": (0, 0.2, 0.7),
    "Hood": (0, 4.9, 2.9),
    "Exhaust": (0, -7.3, 1.36),
    "Spoiler": (0, -7.05, 3.1),
}

HEADLIGHT = [(1.46, 2.02), (2.1, 2.04), (2.95, 2.27), (2.98, 2.47), (2.35, 2.36), (1.66, 2.21)]
TAILLIGHT = [(0, 2.5), (1.8, 2.5), (3.1, 2.42), (3.1, 2.68), (2.0, 2.74), (0, 2.72)]
SIDE_WINDOW = [(1.36, 3.17), (1.22, 3.28), (0.12, 3.88), (-0.6, 4.03), (-1.5, 4.0), (-2.6, 3.74),
               (-3.75, 3.34), (-3.4, 3.2), (-1.0, 3.13)]
EXHAUST_BAY = rounded([(1.22, 1.16), (2.2, 1.2), (2.12, 1.56), (1.3, 1.56)], 0.1, 2)


def front_volume(g=0.0):
    return kit.prism("front", [(5.4 - g, 0), (9, 0), (9, 2.26 + g), (7.0 - g, 2.26 + g),
                               (6.5 - g, 2.04 + g), (5.4 - g, 2.0 + g)], "X", -4, 4, "Trim")


def rear_volume(g=0.0):
    return kit.prism("rear", [(-5.2 + g, 0), (-5.35 + g, 2.16 + g), (-9, 2.16 + g), (-9, 0)],
                     "X", -4, 4, "Trim")


def skirt_volume(g=0.0):
    return kit.prism("skirt", [(-3.1 - g, 0), (3.5 + g, 0), (3.45 + g, 0.8 + g),
                               (-3.05 - g, 0.92 + g)], "X", -4, 4, "Trim")


def hood_volume(g=0.0):
    half = [(0, 7.28), (0.7, 7.25), (1.25, 7.1), (1.62, 6.72), (1.9, 6.0), (2.12, 4.8),
            (2.2, 3.6), (2.18, 2.75), (1.2, 2.64), (0, 2.62)]
    outline = half + [(-x, y) for x, y in half[-2:0:-1]]
    return kit.prism("hood", grown(outline, g) if g else outline, "Z", 2.3 - g, 4, "Trim")


def wheel_cutters():
    return [kit.cylinder("arch", (side * 3.1, y, WHEEL_RADIUS), ARCH_RADIUS, 2.2, "Trim", sides=56)
            for side in (-1, 1) for y in (FRONT_AXLE, REAR_AXLE)]


def across(half):
    """A whole outline from its right half, which starts and ends near the centre line."""
    return half + [(-x, z) for x, z in half[::-1] if x]


def emblem(y, z, size, sign):
    """Two offset chevrons, the mark of Solvane."""
    parts = []
    for lift, width in ((0.0, 1.0), (0.55, 0.72)):
        arrow = [(0, -0.75 + lift), (width, 0.15 + lift), (width * 0.72, 0.42 + lift),
                 (0, -0.2 + lift), (-width * 0.72, 0.42 + lift), (-width, 0.15 + lift)]
        points = [(x * size, z + h * size * 0.8) for x, h in arrow]
        parts.append(kit.prism("emblem", points, "Y", *sorted((y, y + sign * 0.05)), "Chrome"))
    return shaded(*parts)


# --- Base car ------------------------------------------------------------------------------------


def interior():
    parts = []
    for x in (-0.98, 0.98):
        parts += bw.seat(x, -1.35, 1.62)
    dash = [[(x, 2.35, 2.2), (x, 2.3, 2.98), (x, 1.75, 3.0), (x, 1.42, 2.84), (x, 1.5, 2.5),
             (x, 1.9, 2.2)] for x in (-2.12, 2.12)]
    parts.append(kit.loft("dash", dash, "Trim"))
    parts.append(kit.box("console", (-0.3, 0.3), (-1.6, 1.7), (1.2, 2.0), "Trim", 0.08, 1))
    parts.append(kit.box("screen", (-0.3, 0.3), (1.36, 1.42), (2.62, 2.94), "Glass"))
    hood = [(-1.35, 2.82), (-0.6, 2.82), (-0.68, 3.05), (-1.27, 3.05)]
    parts.append(kit.prism("binnacle", hood, "Y", 1.5, 1.95, "Trim"))
    parts += bw.steering_wheel(-0.98, 1.12, 2.62)
    return shaded(*parts)


def glasshouse(cabin):
    """Painted pillars around tinted glass, with a dark roof panel."""
    objects = []
    walls = kit.copy(cabin, "walls")
    hollow = inset(cabin, 0.12, "Trim")
    cut(walls, hollow)
    keep(walls, kit.box("above", (-4, 4), (-8, 5), (2.98, 5), "Paint"))
    cut(walls, kit.prism("window", SIDE_WINDOW, "X", -4, 4, "Trim"))
    cut(walls, kit.prism("window", [(-2.2, 2.5), (2.2, 2.5), (2.06, 3.2), (1.6, 3.98),
                                    (1.4, 4.25), (-1.4, 4.25), (-1.6, 3.98), (-2.06, 3.2)],
                         "Y", 0.1, 5, "Trim"))
    backlight = [(1.12, -2.7), (1.3, -3.6), (1.38, -5.0), (1.36, -5.75), (0.8, -5.98)]
    cut(walls, kit.prism("window", across(backlight), "Z", 3.0, 5, "Trim"))
    panel = across([(1.42, 0.6), (1.44, -0.4), (1.36, -1.6), (1.12, -2.75)])
    roof = keep(kit.copy(walls, "roof"), kit.prism("panel", panel, "Z", 3.9, 5, "Glass"))
    kit.set_material(roof, "Glass")
    cut(walls, kit.prism("panel", panel, "Z", 3.9, 5, "Glass"))
    kit.shade(roof, 32, cabin)
    objects += [roof] + bw.finish(walls, cabin)

    glass = inset(cabin, 0.035, "Window")
    keep(glass, kit.box("above", (-4, 4), (-8, 5), (3.0, 4.14), "Window"))
    objects += shaded(kit.reduce(glass, 0.6))

    surface = bw.Surface(cabin)
    edge = [(surface.side(y, z) - 0.005, y, z) for y, z in rounded(SIDE_WINDOW, 0.12, 2)]
    frame = kit.shade(bw.tube("frame", edge, 0.028, "Chrome", 5, True))
    pillar = kit.prism("pillar", [(-1.72, 3.1), (-1.52, 3.1), (-1.42, 4.1), (-1.62, 4.1)], "X",
                       1.4, 2.7, "Trim")
    keep(pillar, inset(cabin, 0.025, "Trim"))
    return objects + bw.mirror_all([frame] + shaded(pillar))


def door_mirror():
    housing = kit.loft("mirror", [
        [(x * w, y, z * h) for x, z in ((-1, -0.45), (-0.75, -0.95), (0.7, -1), (1, -0.55),
                                        (0.96, 0.35), (0.6, 0.95), (-0.6, 0.8), (-1, 0.3))]
        for y, w, h in ((0.36, 0.16, 0.06), (0.26, 0.3, 0.13), (0.02, 0.38, 0.18),
                        (-0.16, 0.39, 0.185))], "Paint")
    kit.round_edges(housing, 0.03, 2, 40)
    face = kit.box("face", (-0.33, 0.33), (-0.175, -0.15), (-0.13, 0.13), "Chrome")
    lamp = kit.box("repeater", (0.06, 0.395), (0.0, 0.12), (-0.03, 0.0), "Indicator")
    place = Matrix.Translation((2.98, 1.42, 3.3)) @ Matrix.Rotation(0.12, 4, "Z")
    for part in (housing, face, lamp):
        kit.transform(part, place)
    arm = kit.loft("arm", [[(2.42, 1.3, 2.98), (2.42, 1.66, 2.98), (2.42, 1.66, 3.06),
                            (2.42, 1.3, 3.06)],
                           [(2.8, 1.34, 3.14), (2.8, 1.54, 3.14), (2.8, 1.54, 3.2),
                            (2.8, 1.34, 3.2)]], "Trim")
    return shaded(housing, face, lamp, arm)


def base(master, cabin):
    objects = []
    body = kit.copy(master, "body")
    cut(body, *wheel_cutters(), front_volume(GAP), rear_volume(GAP), skirt_volume(GAP),
        hood_volume(GAP))
    # Room for the seats, and a dark shelf below the rear window.
    cut(body, kit.prism("tub", across([(1.5, 2.3), (2.16, 1.95), (2.2, -2.6), (1.95, -3.2)]), "Z",
                        1.3, 4, "Trim"))
    cut(body, kit.prism("shelf", across([(1.9, -2.8), (1.72, -4.2), (1.45, -5.9), (0.8, -6.2)]),
                        "Z", 2.7, 4, "Trim"))

    # Headlights: a dark lens with two blades of light, and projectors between them.
    for outline in both(HEADLIGHT):
        cut(body, kit.prism("lamp", outline, "Y", 5.5, 9, "Trim"))
    lens = patch(master, 0.04, grown(HEADLIGHT, -0.01), "Y", 5.7, 9, "Glass")
    blades = [
        patch(master, 0.025, [(1.6, 2.065), (2.1, 2.085), (2.92, 2.31), (2.92, 2.345),
                              (2.1, 2.125), (1.6, 2.105)], "Y", 5.8, 9, "Headlight"),
        patch(master, 0.025, [(1.95, 2.215), (2.4, 2.28), (2.92, 2.41), (2.92, 2.435),
                              (2.4, 2.315), (1.95, 2.25)], "Y", 5.8, 9, "Headlight"),
    ]
    for x, z in ((2.06, 2.168), (2.3, 2.212)):
        blades.append(patch(master, 0.022, [(x - 0.085, z - 0.028), (x + 0.085, z - 0.004),
                                            (x + 0.085, z + 0.03), (x - 0.085, z + 0.006)],
                            "Y", 5.8, 9, "Headlight"))
    objects += bw.mirror_all(shaded(lens, *blades))

    # Tail lights: one smoked band with paired blades that echo the front.
    cut(body, kit.prism("lamp", across(TAILLIGHT), "Y", -9, -5.6, "Trim"))
    band = patch(master, 0.045, across(TAILLIGHT), "Y", -9, -5.8, "Glass")
    bar = patch(master, 0.03, across([(0, 2.655), (1.95, 2.665), (3.05, 2.61), (3.05, 2.65),
                                      (1.95, 2.705), (0, 2.69)]), "Y", -9, -5.8, "Taillight")
    hooks = patch(master, 0.03, [(1.5, 2.54), (1.8, 2.535), (3.05, 2.46), (3.05, 2.51),
                                 (1.82, 2.6), (1.62, 2.605)], "Y", -9, -5.8, "Taillight")
    objects += shaded(band, bar) + bw.mirror_all(shaded(hooks))

    # Fender vents: a slash behind the front wheel with a bright blade through it.
    vent = [(3.42, 2.06), (2.62, 2.12), (2.5, 2.02), (2.78, 1.86), (2.92, 1.42), (3.1, 1.36)]
    for side in (-1, 1):
        cut(body, kit.prism("vent", vent, "X", *sorted((side * 2.62, side * 4)), "Trim"))
    surface = bw.Surface(master)
    blade = [[(surface.side(y, z) + out, y, z) for out, z in
              ((-0.1, middle - half), (0.012, middle - half), (0.012, middle + half),
               (-0.1, middle + half))]
             for y, middle, half in ((3.34, 2.0, 0.012), (2.9, 2.0, 0.035), (2.4, 2.02, 0.035),
                                     (1.5, 2.06, 0.008))]
    objects += bw.mirror_all(shaded(kit.loft("vent_blade", blade, "Chrome")))

    # Doors, handles, fuel cap and the edge of the boot lid are narrow gaps.
    door = [(2.28, 3.2), (2.36, 2.4), (2.3, 1.3), (2.12, 0.98), (-1.5, 1.14), (-1.98, 1.8),
            (-2.06, 2.5), (-1.92, 3.2)]
    for side in (-1, 1):
        low, high = sorted((side * 2.55, side * 3.6))
        cut(body, *line(door, 0.034, "X", low, high))
        cut(body, kit.prism("handle", rounded([(-1.66, 2.4), (-0.98, 2.36), (-0.98, 2.5),
                                               (-1.66, 2.54)], 0.05, 2), "X",
                            *sorted((side * 2.84, side * 3.6)), "Trim"))
        cut(body, *line([(side * 1.62, -6.15), (side * 1.82, -6.9), (side * 1.9, -8.0)], 0.034,
                        "Z", 2.85, 4))
    grip = patch(master, 0.012, rounded([(-1.62, 2.425), (-1.0, 2.39), (-1.0, 2.475),
                                         (-1.62, 2.51)], 0.03, 1), "X", 2.7, 4, "Paint")
    side = surface.side(-3.55, 2.46)
    cap = kit.cylinder("cap", (side - 0.004, -3.55, 2.46), 0.2, 0.02, "Trim", "X", 20)
    lid = kit.cylinder("cap", (side - 0.006, -3.55, 2.46), 0.175, 0.04, "Paint", "X", 20)
    objects += bw.mirror_all(shaded(grip)) + shaded(cap, lid)
    objects += bw.finish(body, master, 0.72)

    objects += glasshouse(cabin) + interior()
    objects += bw.mirror_all(door_mirror())
    for x, tip in ((-0.2, -1.5), (1.45, 0.15)):
        wiper = bw.tube("wiper", [(x, 2.5, 3.1), (x - 0.3, 2.28, 3.14), (tip, 2.1, 3.2)], 0.022,
                        "Trim", 4)
        objects += shaded(wiper)
    objects += shaded(kit.box("under", (-1.85, 1.85), (-7.0, 6.9), (0.48, 1.15), "Trim"))
    objects += emblem(surface.rear(0, 2.3) + 0.02, 2.3, 0.12, -1)
    return objects


# --- Front bumpers --------------------------------------------------------------------------------

MOUTHS = {
    "stock": [(-1.18, 1.9), (1.18, 1.9), (1.73, 1.5), (1.46, 0.98), (-1.46, 0.98), (-1.73, 1.5)],
    "sport": [(-1.28, 1.92), (1.28, 1.92), (1.9, 1.36), (1.78, 0.92), (-1.78, 0.92),
              (-1.9, 1.36)],
    "track": [(-1.6, 1.88), (1.6, 1.88), (1.86, 1.6), (1.95, 0.9), (-1.95, 0.9), (-1.86, 1.6)],
    "heritage": [(-1.33, 1.92), (1.33, 1.92), (1.63, 1.66), (1.5, 1.04), (-1.5, 1.04),
                 (-1.63, 1.66)],
}
CORNERS = {
    "stock": [(2.28, 1.72), (2.52, 1.78), (2.68, 1.2), (2.36, 1.02)],
    "sport": [(2.14, 1.66), (2.7, 1.84), (2.78, 1.06), (2.1, 0.92)],
    "track": [(2.16, 1.78), (2.78, 1.86), (2.82, 0.96), (2.18, 0.9)],
    "heritage": [(2.02, 1.36), (2.66, 1.46), (2.66, 1.26), (2.1, 1.16)],
}


def splitter(surface, z, thickness, reach, mat, limit=2.6):
    """A flat blade that follows the nose."""
    ring = []
    for index in range(29):
        x = -limit + 2 * limit * index / 28
        ring.append((x * (1 + reach * 0.16), surface.front(x, 1.3) - 0.06 + reach))
    outline = ring + [(2.4, 6.3), (-2.4, 6.3)]
    return kit.round_edges(kit.prism("splitter", outline, "Z", z - thickness, z, mat),
                           thickness * 0.3, 1, 60)


def canard(y, z, reach, length):
    """A small angled wing on the corner of the bumper."""
    top = [(2.45, y, z), (2.95 + reach, y - length * 0.5, z + 0.14),
           (3.06 + reach, y - length, z + 0.28), (2.75, y - length, z + 0.28)]
    verts = top + [(a, b, c - 0.035) for a, b, c in top]
    return kit.mesh("canard", verts, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5),
                                      (2, 3, 7, 6), (3, 0, 4, 7)], "Carbon")


def front(master, surface, style):
    bumper = kit.copy(master, "front")
    keep(bumper, front_volume())
    cut(bumper, *wheel_cutters())
    for outline in both(HEADLIGHT):
        cut(bumper, kit.prism("lamp", grown(outline, GAP), "Y", 5.2, 9, "Trim"))
    mouth = rounded(MOUTHS[style], 0.16, 2)
    cut(bumper, kit.prism("mouth", mouth, "Y", 6.95, 9, "Trim"))
    corner = rounded(CORNERS[style], 0.07, 2)
    for outline in both(corner):
        cut(bumper, kit.prism("corner", outline, "Y", 5.9, 9, "Trim"))

    extras = []

    def face(x, z, back=0.1):
        return surface.front(max(-2.85, min(2.85, x)), max(1.0, min(1.9, z))) - back

    if style == "heritage":
        for index in range(15):
            x = (index - 7) * 0.195
            y = face(x, 1.5, 0.05)
            slat = kit.loft("slat", [[(x - 0.02, y + lean, z), (x, y + lean + 0.03, z),
                                      (x + 0.02, y + lean, z), (x, y + lean - 0.16, z)]
                                     for z, lean in ((0.98, 0), (1.94, -0.03))], "Chrome")
            extras += shaded(keep(slat, kit.prism("mouth", mouth, "Y", 5, 9, "Chrome")))
    elif style == "track":
        core = (face(0, 1.2, 0.5), face(0, 1.2, 0.4))
        extras += shaded(kit.box("cooler", (-1.45, 1.45), core, (0.98, 1.62), "Alloy"))
        for index in range(7):
            z = 1.04 + index * 0.09
            extras += shaded(kit.box("fin", (-1.44, 1.44), (core[1], core[1] + 0.03),
                                     (z - 0.02, z + 0.02), "AlloyDark"))
        extras.append(bw.honeycomb(mouth, lambda x, z: face(x, z, 0.12), 0.44, 0.3, 0.026))
    else:
        size = (0.36, 0.23) if style == "stock" else (0.42, 0.27)
        extras.append(bw.honeycomb(mouth, face, *size, 0.034))
    rim = [(x, surface.front(x, z) - 0.012, z) for x, z in mouth]
    if style in ("stock", "heritage"):
        extras += shaded(bw.tube("rim", rim, 0.034,
                                 "Chrome" if style == "heritage" else "AlloyDark", 6, True))
    if style != "track":
        extras += emblem(surface.front(0, 2.09) - 0.02, 2.09, 0.14, 1)
    if style in ("stock", "sport"):
        for outline in both(corner):
            extras.append(bw.honeycomb(outline, lambda x, z: face(x, z, 0.16), 0.2, 0.13, 0.02))

    if style == "stock":
        extras += shaded(splitter(surface, 0.72, 0.1, 0.0, "Trim"))
    elif style == "heritage":
        extras += shaded(splitter(surface, 0.74, 0.07, -0.02, "Chrome"))
        lamp = patch(master, 0.06, grown(corner, -0.07), "Y", 5.9, 9, "Headlight")
        extras += bw.mirror_all(shaded(lamp))
    elif style == "sport":
        extras += shaded(splitter(surface, 0.7, 0.08, 0.13, "Carbon"))
        strake = [(2.2, 0.95), (2.26, 0.95), (2.32, 1.76), (2.26, 1.74)]
        extras += bw.mirror_all(shaded(
            kit.prism("strake", strake, "Y", face(2.26, 1.3, 0.5), face(2.26, 1.3, 0.03),
                      "Carbon")))
        for x in (-0.85, 0.85):
            post = kit.prism("post", [(x - 0.03, 0.6), (x + 0.03, 0.6), (x + 0.03, 0.98),
                                      (x - 0.03, 0.98)], "Y", 7.2, surface.front(x, 1.0) + 0.02,
                             "Carbon")
            extras += shaded(post)
    else:
        extras += shaded(splitter(surface, 0.64, 0.07, 0.3, "Carbon"))
        plate = kit.prism("plate", [(5.95, 0.57), (6.9, 0.57), (6.6, 0.9), (6.2, 1.0)], "X",
                          2.78, 2.84, "Carbon")
        extras += bw.mirror_all(shaded(canard(7.0, 1.02, 0.16, 0.8), canard(6.9, 1.46, 0.12, 0.72),
                                       plate))
        for x in (-1.0, 1.0):
            nose = surface.front(x, 1.0)
            rod = bw.tube("rod", [(x, nose + 0.2, 0.62), (x, nose - 0.02, 1.0)], 0.022, "Chrome", 6)
            extras += shaded(rod)
    return bw.finish(bumper, master, 0.8) + extras


# --- Rear bumpers, skirts and hoods ----------------------------------------------------------------


def rear(master, surface, style):
    bumper = kit.copy(master, "rear")
    keep(bumper, rear_volume())
    cut(bumper, *wheel_cutters())
    cut(bumper, kit.prism("plate", rounded([(-0.85, 1.62), (0.85, 1.62), (0.95, 2.02),
                                            (-0.95, 2.02)], 0.06, 2), "Y", -9, -7.55, "Trim"))
    for outline in both(EXHAUST_BAY):
        cut(bumper, kit.prism("bay", outline, "Y", -9, -6.9, "Trim"))
    width, top = {"stock": (1.12, 1.36), "sport": (1.14, 1.48), "track": (1.16, 1.56)}[style]
    cut(bumper, kit.prism("diffuser", [(-width, 0), (width, 0), (width - 0.14, top),
                                       (-width + 0.14, top)], "Y", -9, -6.7, "Trim"))
    extras = []
    corner = {"sport": [(2.34, 1.9), (2.62, 1.96), (2.68, 1.34), (2.44, 1.28)],
              "track": [(2.3, 1.98), (2.66, 2.04), (2.72, 1.26), (2.38, 1.2)]}.get(style)
    if corner:
        for outline in both(corner):
            cut(bumper, kit.prism("vent", outline, "Y", -9, -6.2, "Trim"))
        for z in (1.5, 1.72):
            fin = patch(master, 0.05, [(2.3, z), (2.72, z + 0.02), (2.72, z + 0.055),
                                       (2.3, z + 0.035)], "Y", -9, -6.4, "Trim")
            extras += bw.mirror_all(shaded(fin))

    mat = "Trim" if style == "stock" else "Carbon"
    reach = {"stock": 0.02, "sport": 0.14, "track": 0.34}[style]
    back = surface.rear(0, 1.6)
    count = {"stock": 4, "sport": 6, "track": 8}[style]
    ramp = [(-6.0, 0.5), (back + 0.12, 1.02), (back + 0.12, 1.1), (-6.0, 0.6)]
    extras += shaded(kit.prism("ramp", ramp, "X", -1.1, 1.1, mat))
    spread = {"stock": 0.9, "sport": 0.98, "track": 1.04}[style]
    for index in range(count):
        x = (index - (count - 1) / 2) * 2 * spread / (count - 1)
        low = 0.62 if style == "track" else 0.74
        fin = [(-6.3, 0.55), (back - reach + 0.2, low), (back - reach, low + 0.2),
               (back - reach * 0.4 + 0.04, top - 0.02), (-6.7, top - 0.02)]
        extras += shaded(kit.prism("fin", fin, "X", x - 0.022, x + 0.022, mat))
    # A blade under the exhausts closes the bumper's lower edge.
    edge = []
    for index in range(9):
        t = index / 8
        x = 1.08 + t * 1.2
        y = surface.rear(x, 1.6)
        out = y - (reach * 0.7 + 0.02) * (1 - t**3) + 0.1 * t**3
        edge.append([(x, y + 0.5, 0.94), (x, out, 1.06), (x, out, 1.12), (x, y + 0.5, 1.16)])
    extras += bw.mirror_all(shaded(kit.loft("edge", edge, mat)))
    if style == "track":
        fog = kit.prism("fog", [(-0.13, 1.16), (0.13, 1.16), (0.09, 1.42), (-0.09, 1.42)], "Y",
                        back - 0.04, back + 0.3, "Taillight")
        extras += shaded(fog)
    return bw.finish(bumper, master, 0.8) + extras


def flare(surface, axle, rise=0.2):
    """A bolt-on wheel arch that follows the body it is fitted to."""
    sections, bolts = [], []
    steps = 22
    for step in range(steps + 1):
        angle = math.radians(-14 + 208 * step / steps)
        ring = []
        for radius, out in ((1.3, rise - 0.05), (1.33, rise + 0.02), (1.4, rise + 0.02),
                            (1.56, 0.04), (1.6, -0.08), (1.3, -0.1)):
            y, z = axle + math.cos(angle) * radius, WHEEL_RADIUS + math.sin(angle) * radius
            ring.append((surface.side(y, min(2.72, max(0.95, z))) + out, y, z))
        sections.append(ring)
        if step % 3 == 2 and step < steps:
            y, z = axle + math.cos(angle) * 1.5, WHEEL_RADIUS + math.sin(angle) * 1.5
            x = surface.side(y, min(2.72, max(0.95, z))) + 0.085
            bolts.append(kit.cylinder("bolt", (x, y, z), 0.035, 0.06, "Chrome", "X", 6))
    return [kit.shade(kit.loft("flare", sections, "Paint"), 40)] + shaded(*bolts)


def skirts(master, surface, style):
    sill = kit.copy(master, "skirts")
    keep(sill, skirt_volume())
    cut(sill, *wheel_cutters(), kit.box("middle", (-2.0, 2.0), (-4, 4), (0, 2), "Trim"))
    reach, z, mat = {"stock": (0.0, 0.5, "Trim"), "sport": (0.14, 0.45, "Carbon"),
                     "track": (0.3, 0.4, "Carbon"), "wide": (0.26, 0.42, "Carbon")}[style]
    lip = [(2.4, z), (2.92 + reach, z), (2.94 + reach, z + 0.07), (2.8, z + 0.2), (2.4, z + 0.22)]
    parts = shaded(kit.round_edges(kit.prism("lip", lip, "Y", -3.0, 3.42, mat), 0.015, 1, 60))
    if style == "sport":
        parts += shaded(kit.prism("fin", [(-1.9, z), (-3.02, z), (-3.06, 1.1), (-2.8, 1.02)], "X",
                                  3.0, 3.06, mat))
    elif style == "track":
        for y in (-2.85, -0.4, 2.2):
            parts += shaded(kit.prism("fin", [(y + 0.7, z), (y - 0.1, z), (y - 0.14, 0.9),
                                              (y + 0.06, 0.9)], "X", 3.12, 3.17, mat))
    elif style == "wide":
        parts += flare(surface, FRONT_AXLE) + flare(surface, REAR_AXLE, 0.24)
    return bw.finish(sill, master) + bw.mirror_all(parts)


def hood(master, style):
    panel = kit.copy(master, "hood")

    def shape(points):
        x, y, z = points.T
        top = bw.smoothstep((z - 2.25) / 0.15)
        front_end, back = bw.smoothstep((7.1 - y) / 1.4), bw.smoothstep((y - 2.5) / 0.9)
        if style == "dome":
            lift = bw.smoothstep((1.12 - np.abs(x)) / 0.28) * 0.17
        else:
            # Two creases that run from the nose to the windscreen.
            lift = np.exp(-(((np.abs(x) - (0.75 + (7.1 - y) * 0.11)) / 0.2) ** 2)) * 0.065
        return np.stack([x, y, z + top * front_end * back * lift], axis=1)

    kit.deform(panel, shape)
    reference = kit.copy(panel, "hood_reference")
    surface = bw.Surface(panel)
    keep(panel, hood_volume())
    extras = []

    def vents(outline, count, lean=0.12, mat="Trim"):
        """Openings on both sides with slanted louvres."""
        for side in both(outline):
            cut(panel, kit.prism("vent", side, "Z", 2.62, 4, "Trim"))
        low, high = min(p[1] for p in outline), max(p[1] for p in outline)
        left, right = min(p[0] for p in outline), max(p[0] for p in outline)
        louvres = []
        for index in range(count):
            y = low + (high - low) * (index + 0.5) / count
            rows = []
            for x in (left - 0.05, right + 0.05):
                z = surface.top(x, y) - 0.03
                rows.append([(x, y + lean, z - 0.13), (x, y - lean, z), (x, y - lean, z + 0.03),
                             (x, y + lean, z - 0.1)])
            louvre = kit.loft("louvre", rows, mat)
            louvres += shaded(keep(louvre, kit.prism("vent", outline, "Z", 2, 4, mat)))
        return bw.mirror_all(louvres)

    if style == "stock":
        extras += vents([(1.2, 3.3), (1.62, 3.42), (1.6, 4.3), (1.36, 4.1)], 3)
    elif style == "vented":
        extras += vents([(0.5, 3.9), (1.5, 4.25), (1.46, 5.5), (0.5, 5.1)], 6, mat="Carbon")
    elif style == "dome":
        cut(panel, kit.prism("slot", across([(0.86, 5.7), (0.78, 6.05), (0.3, 6.14)]), "Z", 2.6, 4,
                             "Trim"))
        extras += vents([(1.36, 3.2), (1.8, 3.3), (1.8, 4.5), (1.5, 4.3)], 4)
    else:
        extras += vents([(0.18, 4.6), (1.3, 4.9), (1.2, 6.0), (0.18, 5.75)], 4, 0.16)
        pins = []
        for x, y in ((1.1, 6.6), (1.85, 3.1)):
            z = surface.top(x, y)
            pins.append(kit.cylinder("pin", (x, y, z + 0.005), 0.075, 0.03, "Chrome", "Z", 14))
        extras += bw.mirror_all(shaded(*pins))
    pieces = bw.finish(panel, reference, 0.85)
    if style == "carbon":
        for piece in pieces:
            if piece.data.materials[0].name == "Paint":
                piece.data.materials[0] = kit.material("Carbon")
    kit.delete(reference)
    return pieces + extras


# --- Spoilers and exhausts ---------------------------------------------------------------------------


def lid_lip(surface, style):
    """A spoiler along the edge of the boot that follows its curve."""
    rise, depth, mat, width = {"stock": (0.13, 0.5, "Paint", 2.3),
                               "arc": (0.42, 0.85, "Carbon", 2.4)}[style]
    sections = []
    steps = 22
    for i in range(steps + 1):
        t = math.sin(math.pi / 2 * (2 * i / steps - 1))
        x = width * t
        tail = surface.rear(x, 2.8)
        height = rise * (1 - abs(t) ** 4 * 0.75)
        row = []
        for along, up in ((depth, 0), (depth * 0.6, 0.16), (depth * 0.3, 0.5),
                          (0.08, 0.95), (0.02, 1.0)):
            y = tail + 0.06 + along
            row.append((x, y, surface.top(x, y) + height * up - (0.02 if up == 0 else 0)))
        top = row[-1]
        row += [(x, top[1] - 0.1, top[2] - 0.02), (x, top[1] - 0.09, top[2] - 0.06),
                (x, tail + 0.08, surface.top(x, tail + 0.12) - 0.05),
                (x, tail + 0.08 + depth * 0.9, surface.top(x, tail + 0.08 + depth * 0.9) - 0.12)]
        sections.append(row)
    return [kit.shade(kit.loft("lip", sections, mat), 40)]


def twin_wing(surface):
    from models.spoilers import _wing

    parts = []
    for level, (y, z, chord, pitch) in enumerate(((-6.95, 4.28, 0.95, 7), (-7.72, 4.5, 0.42, 24))):
        stations = []
        for x in (-2.95, -2.3, -1.5, -0.75, 0, 0.75, 1.5, 2.3, 2.95):
            stations.append((x, y, z + 0.05 * (abs(x) / 2.95) ** 2, 1, pitch))
        parts.append(_wing(f"wing{level}", "Carbon", stations, chord, 0.11, -0.05, 7))
    deck = surface.top(1.3, -6.9)
    neck = kit.prism("neck", rounded([(-6.45, deck - 0.1), (-7.25, deck - 0.1), (-7.3, deck + 0.15),
                                      (-7.12, 4.22), (-7.5, 4.26), (-7.5, 4.36), (-6.98, 4.5),
                                      (-6.78, 4.34), (-6.82, 3.9)], 0.08, 2), "X", 1.27, 1.33,
                     "AlloyDark")
    foot = kit.box("foot", (1.12, 1.48), (-7.35, -6.35), (deck - 0.12, deck + 0.05), "AlloyDark",
                   0.02, 1)
    plate = kit.prism("endplate", rounded([(-6.75, 4.5), (-6.7, 4.1), (-7.2, 3.86), (-7.95, 3.9),
                                           (-8.3, 4.2), (-8.3, 4.92), (-7.7, 4.92)], 0.14), "X",
                      2.93, 2.99, "Paint")
    return parts + bw.mirror_all(shaded(neck, foot, plate))


def exhaust(style):
    def tips(places, radius, mat, squash=1.0, out=0.0):
        return [kit.shade(bw.exhaust_tip(x, -7.74 + 0.085 * x * x - out, z, radius, mat, squash))
                for x, z in places]

    if style == "quad":
        right = tips([(1.5, 1.35), (1.91, 1.37)], 0.175, "Chrome")
    elif style == "oval":
        right = tips([(1.7, 1.36)], 0.27, "Chrome", 0.72)
    elif style == "titan":
        right = tips([(1.46, 1.35), (1.92, 1.37)], 0.2, "Bronze", 1.0, 0.1)
    else:
        outer = rounded([(1.32, 1.2), (2.1, 1.23), (2.02, 1.52), (1.4, 1.51)], 0.07, 2)
        box = kit.prism("box", outer, "Y", -7.62, -7.0, "Carbon")
        cut(box, kit.prism("hole", grown(outer, -0.06), "Y", -7.9, -7.2, "Trim"))
        right = bw.finish(box) + shaded(kit.box("split", (1.69, 1.73), (-7.58, -7.2), (1.22, 1.5),
                                                "Carbon"))
    return bw.mirror_all(right)


# --- Assets ----------------------------------------------------------------------------------------

FRONTS = ("stock", "sport", "track", "heritage")
REARS = ("stock", "sport", "track")
SKIRTS = ("stock", "sport", "track", "wide")
HOODS = ("stock", "vented", "dome", "carbon")
EXHAUSTS = ("quad", "oval", "titan", "box")


def build():
    master, cabin = master_body(), master_cabin()
    for obj in (master, cabin):
        kit.shade(obj)
    surface = bw.Surface(master)
    assets = {"sports_coupe_01": {"pivot": (0, 0, 0), "objects": base(master, cabin)}}

    def add(name, slot, objects):
        assets[name] = {"pivot": PIVOTS[slot], "objects": objects}

    for style in FRONTS:
        add(f"front_solvane_{style}", "FrontBumper", front(master, surface, style))
    for style in REARS:
        add(f"rear_solvane_{style}", "RearBumper", rear(master, surface, style))
    for style in SKIRTS:
        add(f"skirts_solvane_{style}", "SideSkirts", skirts(master, surface, style))
    for style in HOODS:
        add(f"hood_solvane_{style}", "Hood", hood(master, style))
    for style in EXHAUSTS:
        add(f"exhaust_solvane_{style}", "Exhaust", exhaust(style))
    for style in ("stock", "arc"):
        add(f"spoiler_solvane_{style}", "Spoiler", lid_lip(surface, style))
    add("spoiler_solvane_twin", "Spoiler", twin_wing(surface))
    kit.delete(master, cabin)
    return assets


WHEEL_SCALE = 2 * WHEEL_RADIUS / 2.2  # Road wheels are modelled 2.2 studs high.
# Paint, then front, rear, skirts, hood, exhaust, spoiler and wheels: cars for the previews.
LOOKS = {
    "factory": ("#B9BEC3", "stock", "stock", "stock", "stock", "quad", "spoiler_solvane_stock",
                "wheels_solvane_stock"),
    "sport": ("#8E1B22", "sport", "sport", "sport", "vented", "titan", "spoiler_solvane_arc",
              "wheels_split_seven"),
    "track": ("#1F5FBF", "track", "track", "track", "carbon", "box", "spoiler_solvane_twin",
              "wheels_monoblock"),
    "wide": ("#D9A514", "sport", "track", "wide", "dome", "titan", "spoiler_gt_wing",
             "wheels_deep_dish"),
    "heritage": ("#12372A", "heritage", "stock", "stock", "dome", "oval", "spoiler_solvane_stock",
                 "wheels_mesh_fourteen"),
}


def wheel_places():
    for side in (-1, 1):
        for y in (FRONT_AXLE, REAR_AXLE):
            yield (Matrix.Translation((side * WHEEL_X, y, WHEEL_RADIUS))
                   @ Matrix.Rotation(math.pi if side < 0 else 0, 4, "Z")
                   @ Matrix.Scale(WHEEL_SCALE, 4))


def look(name):
    """(paint, [(asset id, matrix or None)]) for one complete car."""
    paint, f, r, s, h, e, spoiler, wheel = LOOKS[name]
    parts = [(asset_id, None) for asset_id in (
        "sports_coupe_01", f"front_solvane_{f}", f"rear_solvane_{r}", f"skirts_solvane_{s}",
        f"hood_solvane_{h}", f"exhaust_solvane_{e}")]
    shared = not spoiler.startswith("spoiler_solvane")
    parts.append((spoiler, Matrix.Translation(PIVOTS["Spoiler"]) if shared else None))
    return paint, parts + [(wheel, place) for place in wheel_places()]


def stock_car():
    """Leaves only the complete car with its factory parts in the scene."""
    from models import more_wheels

    bw.leave_car(build() | more_wheels.build(), look("factory")[1])


def preview(folder):
    bw.preview_looks(folder, "solvane", build(), LOOKS, look)
