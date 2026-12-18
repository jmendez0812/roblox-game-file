"""Engine wing parts with baked textures: an engine block, a coilover and its spring, a bucket seat and a
steering wheel. No real manufacturer's design.

Each asset is built around its own origin; body.build() then centers it, standing on Z 0, front toward -Y.
Materials name the layers of the Painter recipe; Paint is pale, so each place's tint gives its color.
"""

import math

import kit
from garage.engine_bay import COILOVER_X, SPRING_HIGH, SPRING_LOW
from mathutils import Matrix, Vector


def _tube(name, points, radius, mat, sides=8, closed=False):
    """A round tube along a path of points."""
    points = [Vector(p) for p in points]
    count = len(points)
    sections = []
    for i, point in enumerate(points):
        if closed:
            ahead, behind = points[(i + 1) % count], points[i - 1]
        else:
            ahead, behind = points[min(i + 1, count - 1)], points[max(i - 1, 0)]
        way = (ahead - behind).normalized()
        side = way.cross(Vector((0, 0, 1)))
        if side.length < 1e-3:
            side = way.cross(Vector((1, 0, 0)))
        side.normalize()
        up = side.cross(way)
        sections.append([point + radius * (math.cos(2 * math.pi * s / sides) * side
                                           + math.sin(2 * math.pi * s / sides) * up)
                         for s in range(sides)])
    if closed:
        sections.append(sections[0])
    return kit.loft(name, sections, mat, closed_ends=not closed)


# --- Engine block -------------------------------------------------------------------------

def engine_block():
    """A V8-style block, 2.85 long (crank along X, pulleys at +X), 2.8 wide and 3.45 high."""
    objs = [kit.box("pan", (-1.1, 1.0), (-0.85, 0.85), (0.0, 0.5), "AlloyDark", 0.06),
            kit.box("block", (-1.25, 1.15), (-1.0, 1.0), (0.5, 1.95), "Alloy", 0.05)]
    for x in (-0.9, -0.3, 0.3, 0.9):  # Ribs along the block.
        for y in (-1.0, 1.0):
            objs.append(kit.box("rib", (x - 0.05, x + 0.05), (y - 0.06, y + 0.06), (0.55, 1.85),
                                "Alloy"))
    for side in (-1, 1):
        tilt = Matrix.Translation((0, side * 0.82, 1.95)) @ Matrix.Rotation(math.radians(side * -28),
                                                                             4, "X")
        head = kit.box("head", (-1.2, 1.1), (-0.42, 0.42), (0.0, 0.7), "Alloy", 0.04)
        cover = kit.box("cover", (-1.12, 1.02), (-0.36, 0.36), (0.7, 1.02), "Paint", 0.09)
        objs += [kit.transform(head, tilt), kit.transform(cover, tilt)]
        for x in (-0.7, -0.25, 0.2, 0.65):  # Cover bolts.
            bolt = kit.cylinder("bolt", (x, 0.3, 1.04), 0.05, 0.06, "Chrome", "Z", 6)
            objs.append(kit.transform(bolt, tilt))
        for k in range(4):  # Exhaust runners down the outside of each head.
            x = -0.85 + 0.55 * k
            y = side * 1.25
            objs.append(_tube("runner", [(x, side * 1.05, 2.25), (x, y, 2.05), (x + 0.15, y, 1.4)],
                              0.09, "AlloyDark", 6))
        objs.append(_tube("collector", [(-0.85, side * 1.25, 1.4), (1.2, side * 1.25, 1.4)],
                          0.12, "AlloyDark", 8))
    objs.append(kit.box("valley", (-1.0, 0.95), (-0.42, 0.42), (1.95, 2.45), "AlloyDark", 0.04))
    objs.append(kit.box("plenum", (-0.9, 0.9), (-0.38, 0.38), (2.45, 3.1), "AlloyDark", 0.12))
    objs.append(kit.cylinder("throttle", (1.15, 0, 2.85), 0.26, 0.5, "Chrome", "X", 16))
    for k in range(4):
        objs.append(kit.box("fin", (-0.8 + 0.42 * k, -0.6 + 0.42 * k), (-0.36, 0.36), (3.1, 3.18),
                            "AlloyDark"))
    # Front of the engine: crank, water pump and alternator pulleys, and a belt.
    pulleys = ((0.0, 0.85, 0.36), (0.0, 1.6, 0.26), (-0.6, 2.05, 0.2), (0.6, 1.9, 0.22))
    for y, z, r in pulleys:
        objs.append(kit.cylinder("pulley", (1.33, y, z), r, 0.18, "Chrome", "X", 16))
        objs.append(kit.cylinder("hub", (1.45, y, z), r * 0.35, 0.08, "AlloyDark", "X", 8))
    objs.append(kit.box("alternator", (1.0, 1.25), (-0.85, -0.35), (1.8, 2.3), "Alloy", 0.08))
    belt = [(1.33, y + r * math.cos(a), z + r * math.sin(a)) for y, z, r in pulleys
            for a in (0.0,)]
    objs.append(_tube("belt", belt, 0.03, "Rubber", 4, closed=True))
    return objs


# --- Coilover and spring ------------------------------------------------------------------

COILOVER_HEIGHT = 4.4


def coilover(x=0.0):
    """A coilover without its spring: body, threaded sleeve, perches, shaft and mounts. 4.4 tall."""
    return [kit.cylinder("eye", (x, 0, 0.18), 0.17, 0.3, "AlloyDark", "Y", 8),
            kit.cylinder("body", (x, 0, 1.3), 0.17, 2.2, "Chrome", "Z", 10),
            kit.cylinder("sleeve", (x, 0, 1.45), 0.22, 0.8, "AlloyDark", "Z", 10),
            kit.cylinder("perch", (x, 0, SPRING_LOW - 0.04), 0.4, 0.08, "AlloyDark", "Z", 12),
            kit.cylinder("shaft", (x, 0, 3.1), 0.07, 1.6, "Chrome", "Z", 8),
            kit.cylinder("top_perch", (x, 0, SPRING_HIGH + 0.04), 0.4, 0.08, "AlloyDark", "Z", 12),
            kit.cylinder("mount", (x, 0, 4.05), 0.24, 0.3, "AlloyDark", "Z", 8),
            kit.cylinder("top_eye", (x, 0, 4.27), 0.12, 0.18, "AlloyDark", "Y", 8)]


def coilover_row():
    """The six coilovers of a coilover board, as one model: one part in the game instead of six."""
    return [obj for x in COILOVER_X for obj in coilover(x)]


def spring(turns=6.5):
    """The coil spring, sized to sit between the coilover's perches."""
    steps = int(turns * 10)
    radius = 0.31
    points = [(radius * math.cos(2 * math.pi * turns * k / steps),
               radius * math.sin(2 * math.pi * turns * k / steps),
               (SPRING_HIGH - SPRING_LOW - 0.14) * k / steps + 0.07) for k in range(steps + 1)]
    return [_tube("coil", points, 0.065, "Paint", 5)]


# --- Bucket seat --------------------------------------------------------------------------

def bucket_seat():
    """A racing bucket seat 2.3 wide and 3.25 high, facing -Y: a fabric shell with tall side bolsters."""
    back = Matrix.Translation((0, 0.75, 0.55)) @ Matrix.Rotation(math.radians(-12), 4, "X")
    objs = [kit.box("pan", (-0.8, 0.8), (-1.05, 0.75), (0.3, 0.65), "Trim", 0.12),
            kit.transform(kit.box("back", (-0.8, 0.8), (-0.12, 0.18), (0.0, 2.65), "Trim", 0.12),
                          back)]
    for side in (-1, 1):
        x0, x1 = sorted((side * 0.78, side * 1.15))
        objs.append(kit.box("thigh", (x0, x1), (-1.05, 0.7), (0.25, 1.0), "Paint", 0.14))
        objs.append(kit.transform(kit.box("wing", (x0, x1), (-0.5, 0.18), (0.25, 2.1), "Paint",
                                          0.14), back))
        objs.append(kit.transform(kit.box("head", (side * 0.35 - 0.16 * side, side * 0.85),
                                          (-0.3, 0.18), (2.3, 2.7), "Paint", 0.1), back))
        objs.append(kit.box("bracket", sorted((side * 0.55, side * 0.68)), (-0.85, 0.5), (0.0, 0.3),
                            "AlloyDark", 0.02))
    for x in (-0.3, 0.3):  # Harness slots, as dark bars on the back.
        objs.append(kit.transform(kit.box("slot", (x - 0.12, x + 0.12), (-0.16, -0.12),
                                          (1.95, 2.15), "Rubber"), back))
    return objs


# --- Steering wheel -----------------------------------------------------------------------

def steering_wheel():
    """A three-spoke wheel 1.7 across, facing -Y, its hub toward the wall."""
    r, steps = 0.82, 24
    rim = [(r * math.cos(2 * math.pi * k / steps), 0, r * math.sin(2 * math.pi * k / steps))
           for k in range(steps)]
    objs = [_tube("rim", rim, 0.085, "Rubber", 6, closed=True),
            kit.cylinder("hub", (0, 0.1, 0), 0.2, 0.28, "AlloyDark", "Y", 16),
            kit.cylinder("cap", (0, -0.05, 0), 0.16, 0.04, "Trim", "Y", 16),
            kit.box("marker", (-0.05, 0.05), (-0.1, 0.1), (r - 0.09, r + 0.09), "Paint")]
    for angle in (0, 180, 270):
        a = math.radians(angle)
        tip = Vector((r * math.cos(a), 0.02, r * math.sin(a)))
        objs.append(_tube("spoke", [(0.18 * math.cos(a), 0.02, 0.18 * math.sin(a)), tip], 0.05,
                          "AlloyDark", 6))
    return objs


# --- Roll cages ---------------------------------------------------------------------------

def _hoop(y, half, height, r):
    """A main hoop across X at `y`: two legs and a bent top bar."""
    return [(-half, y, 0.0), (-half, y, height - 0.65), (-half + 0.55, y, height),
            (half - 0.55, y, height), (half, y, height - 0.65), (half, y, 0.0)]


def roll_cage():
    """A full cage 5.9 wide, 10.9 long and 4.05 high: hoops, A-pillars, roof, door bars and rear stays."""
    half, top, r = 2.95, 4.05, 0.09
    main_y, front_y, rear_y = -1.0, -5.45, 5.45
    objs = [_tube("hoop", _hoop(main_y, half, top, r), r, "Paint"),
            _tube("diagonal", [(-half, main_y, 0.3), (half - 0.55, main_y, top)], r * 0.85, "Paint"),
            _tube("harness", [(-half, main_y, 2.6), (half, main_y, 2.6)], r * 0.85, "Paint"),
            _tube("roof", [(-2.5, -3.0, 3.75), (2.5, -3.0, 3.75)], r * 0.85, "Paint"),
            _tube("rear_bar", [(-half, rear_y, 0.6), (half, rear_y, 0.6)], r * 0.85, "Paint")]
    for side in (-1, 1):
        x = side * half
        objs.append(_tube("pillar", [(x, front_y, 0.0), (side * 2.85, -4.4, 2.2), (side * 2.5, -3.0, 3.75),
                                     (side * 2.4, main_y, top)], r, "Paint"))
        objs.append(_tube("stay", [(side * 2.4, main_y, top - 0.1), (x, rear_y, 0.6), (x, rear_y, 0.0)], r,
                          "Paint"))
        objs.append(_tube("door_bar", [(x, front_y + 0.25, 1.2), (x, main_y, 1.0)], r * 0.85, "Paint"))
        objs.append(_tube("door_x", [(x, front_y + 0.6, 0.35), (x, main_y, 1.9)], r * 0.85, "Paint"))
        for y in (front_y, main_y, rear_y):
            objs.append(kit.box("foot", (x - 0.25, x + 0.25), (y - 0.25, y + 0.25), (0.0, 0.05), "AlloyDark"))
    return objs


def half_cage():
    """A main hoop with its brace and two short rear stays, 5.7 wide and 3.05 high, as on a welding jig."""
    half, top, r = 2.85, 3.05, 0.09
    objs = [_tube("hoop", _hoop(0.0, half, top, r), r, "Paint"),
            _tube("diagonal", [(-half, 0.0, 0.3), (half - 0.55, 0.0, top)], r * 0.85, "Paint"),
            _tube("harness", [(-half, 0.0, 2.0), (half, 0.0, 2.0)], r * 0.85, "Paint")]
    for side in (-1, 1):
        objs.append(_tube("stay", [(side * 2.35, 0.0, top - 0.1), (side * 2.6, 1.8, 0.4)], r, "Paint"))
        objs.append(kit.box("foot", (side * half - 0.25, side * half + 0.25), (-0.25, 0.25), (0.0, 0.05),
                            "AlloyDark"))
    return objs


NEW = {
    "EngineBlock": ("EngineParts", engine_block),
    "CoiloverRow": ("EngineParts", coilover_row),
    "Spring": ("EngineParts", spring),
    "BucketSeat": ("Interior", bucket_seat),
    "SteeringWheel": ("Interior", steering_wheel),
    "RollCage": ("Interior", roll_cage),
    "HalfCage": ("Interior", half_cage),
}
