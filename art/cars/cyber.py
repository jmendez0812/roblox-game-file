"""Shared pieces of the cyber cars: materials, wheels, interior, braided lines, LED strips.

Same axes and units as art/kit.py: studs, +Y is the nose, +Z is up, ground at Z = 0.
A wheel is modelled at the Hoshi RS wheel size (2.2 studs high) with its outer face toward
+X, because the game scales and turns wheels when it fits them.
"""

import math

from mathutils import Matrix, Vector

import bodywork as bw
import kit

# New looks for these cars. Each needs an entry in scripts/models/MaterialStyles.luau.
# name: (hex color, metallic, roughness, emission strength)
for name, value in {
    "Window": ("#10161C", 0.0, 0.03, 0),
    "Leather": ("#8E2A1E", 0.0, 0.5, 0),
    "Cyan": ("#5FE6FF", 0.0, 0.2, 6),
    "Amber": ("#FFA51F", 0.0, 0.3, 3),
    "ExhaustGlow": ("#FF5A14", 0.0, 0.3, 8),
    "Copper": ("#B8733A", 1.0, 0.3, 0),
    "Braid": ("#8D949B", 0.9, 0.45, 0),
    "Hose": ("#2D6CD8", 0.0, 0.45, 0),
}.items():
    kit.MATERIALS.setdefault(name, value)

WHEEL_RADIUS = 1.1  # Hoshi RS size; the game scales to each car's wheelDiameter.


def spin(name, profile, mat, sides=40, angle=40):
    return kit.shade(kit.revolve(name, profile, mat, sides), angle)


def at(obj, x=0.0, y=0.0, z=0.0):
    return kit.transform(obj, Matrix.Translation((x, y, z)))


def polar(x, radius, angle):
    return (x, radius * math.sin(angle), radius * math.cos(angle))


# --- Wheels ---------------------------------------------------------------------------------


def wheel(name, style):
    """A complete wheel. `style` is "aero" (seven-blade aero disc) or "turbine" (five twisted
    spokes). Returns (objects, glow objects): the glow is the cyan ring, kept apart so it can be a
    Neon part in game."""
    objs = []
    tire = [(0.3, 0.8), (0.36, 0.86), (0.39, 0.95), (0.388, 1.02), (0.35, 1.075), (0.28, 1.1),
            (-0.28, 1.1), (-0.35, 1.075), (-0.388, 1.02), (-0.39, 0.95), (-0.36, 0.86),
            (-0.3, 0.8)]
    objs.append(spin(f"{name}_tire", tire, "Rubber", 48))
    lip = [(0.27, 0.76), (0.33, 0.78), (0.355, 0.81), (0.345, 0.84), (0.26, 0.82)]
    objs.append(spin(f"{name}_lip", lip, "AlloyDark", 48))
    barrel = [(0.26, 0.762), (-0.15, 0.73), (-0.15, 0.0), (-0.32, 0.0), (-0.33, 0.8)]
    objs.append(spin(f"{name}_barrel", barrel, "Trim", 40))
    # Brake: a drilled-look disc and a big red caliper at the top.
    disc = [(-0.13, 0.62), (-0.04, 0.62), (-0.04, 0.3), (0.0, 0.2), (0.0, 0.0), (-0.13, 0.0)]
    objs.append(spin(f"{name}_disc", disc, "AlloyDark", 32))
    sections = []
    for degrees, grow in ((-34, -0.03), (-30, 0), (-12, 0.015), (12, 0.015), (30, 0),
                          (34, -0.03)):
        front = 0.06 + grow
        outline = [(-0.12, 0.42), (front - 0.02, 0.42), (front, 0.45), (front, 0.64),
                   (front - 0.04, 0.69), (-0.12, 0.69)]
        sections.append([polar(x, r, math.radians(d)) for x, r in outline for d in (degrees,)])
    objs.append(kit.shade(kit.loft(f"{name}_caliper", sections, "Brake"), 30))

    face_x = 0.2
    if style == "aero":
        # A shallow dished disc with seven curved slots, like a turbine cover.
        dish = [(face_x - 0.06, 0.74), (face_x + 0.02, 0.72), (face_x + 0.06, 0.5),
                (face_x + 0.08, 0.26), (face_x + 0.08, 0.0), (face_x - 0.02, 0.0),
                (face_x - 0.02, 0.74)]
        objs.append(spin(f"{name}_disc_face", dish, "AlloyDark", 56))
        for k in range(7):
            angle = 2 * math.pi * k / 7
            blade = []
            for t in (0.0, 0.25, 0.5, 0.75, 1.0):
                r = 0.3 + 0.38 * t
                a = angle + 0.45 * t
                blade.append((r, a))
            ring = [(face_x + 0.075 + 0.002, *polar(0, r, a)[1:]) for r, a in blade]
            ring += [(face_x + 0.075 + 0.002, *polar(0, r, a + 0.2)[1:]) for r, a in blade[::-1]]
            slot = kit.mesh(f"{name}_slot", [(x, y, z) for x, y, z in ring],
                            [tuple(range(len(ring)))], "Trim")
            objs.append(slot)
    else:
        # Five twisted spokes over a dark barrel.
        hub = [(face_x - 0.05, 0.0), (face_x - 0.05, 0.3), (face_x + 0.06, 0.28),
               (face_x + 0.1, 0.18), (face_x + 0.1, 0.0)]
        objs.append(spin(f"{name}_centre", hub, "AlloyDark", 32))
        for k in range(5):
            base = 2 * math.pi * k / 5
            stations = []
            for t, half, x in ((0.0, 0.17, face_x + 0.06), (0.45, 0.12, face_x + 0.03),
                               (1.0, 0.11, face_x - 0.04)):
                r = 0.26 + 0.5 * t
                twist = base + 0.35 * t
                stations.append([polar(x + dx, r, twist + side * half / r)
                                 for side, dx in ((-1, 0.0), (-1, -0.07), (1, -0.07), (1, 0.0))])
            objs.append(kit.shade(kit.loft(f"{name}_spoke", stations, "AlloyDark"), 30))
    # Centre lock and the cyan ring inside the lip.
    cap = [(face_x + 0.05, 0.0), (face_x + 0.05, 0.11), (face_x + 0.13, 0.09),
           (face_x + 0.15, 0.0)]
    objs.append(spin(f"{name}_cap", cap, "Brake" if style == "aero" else "AlloyDark", 12))
    glow = [(face_x + 0.03, 0.7), (face_x + 0.05, 0.7), (face_x + 0.05, 0.735),
            (face_x + 0.03, 0.735)]
    rings = [spin(f"{name}_ring", glow, "Cyan", 56)]
    inner = [(face_x + 0.1, 0.13), (face_x + 0.115, 0.13), (face_x + 0.115, 0.155),
             (face_x + 0.1, 0.155)]
    rings.append(spin(f"{name}_ring2", inner, "Cyan", 24))
    return objs, rings


def wheel_matrix(side, axle, x, diameter):
    """Where a wheel of this size goes. Left wheels are turned around, as in VehicleRigs."""
    scale = diameter / (2 * WHEEL_RADIUS)
    return (Matrix.Translation((side * x, axle, diameter / 2))
            @ Matrix.Rotation(math.pi if side < 0 else 0, 4, "Z") @ Matrix.Scale(scale, 4))


# --- Cabin ----------------------------------------------------------------------------------


def interior(seat_y, seat_z, dash_y, width, wheel_y, floor_z):
    """Two bucket seats with red inserts, a dash, a centre console, a wheel and a screen."""
    parts = []
    for x in (-0.95, 0.95):
        parts += bw.seat(x, seat_y, seat_z, 1.0, "Trim")
        # Red inserts, set a little forward of the shell.
        parts += [kit.transform(p, Matrix.Translation((0, 0.05, 0.02)))
                  for p in bw.seat(x, seat_y, seat_z, 0.86, "Leather")]
        # Harness bars across the shoulders.
        parts.append(kit.box("harness", (x - 0.3, x + 0.3), (seat_y - 0.42, seat_y - 0.34),
                             (seat_z + 1.18, seat_z + 1.24), "Brake"))
    dash = [[(x, dash_y + 0.4, seat_z + 0.55), (x, dash_y + 0.36, seat_z + 1.3),
             (x, dash_y - 0.25, seat_z + 1.33), (x, dash_y - 0.5, seat_z + 1.15),
             (x, dash_y - 0.4, seat_z + 0.8), (x, dash_y, seat_z + 0.55)]
            for x in (-width, width)]
    parts.append(kit.loft("dash", dash, "Trim"))
    parts.append(kit.box("console", (-0.28, 0.28), (seat_y - 0.4, dash_y - 0.3),
                         (floor_z, seat_z + 0.35), "Carbon", 0.06, 1))
    parts.append(kit.box("screen", (-0.55, 0.55), (dash_y - 0.47, dash_y - 0.42),
                         (seat_z + 1.0, seat_z + 1.26), "Cyan"))
    parts += bw.steering_wheel(-0.95, wheel_y, seat_z + 0.95, 0.32)
    parts.append(kit.box("tub", (-width, width), (seat_y - 1.0, dash_y + 0.4),
                         (floor_z - 0.05, floor_z), "Trim"))
    return bw.shaded(*parts)


# --- Details ---------------------------------------------------------------------------------


def braided_line(name, points, radius=0.045, fittings=True):
    """A braided steel line with copper fittings at both ends."""
    path = bw.bend(points, 0.25, 4)
    objs = [kit.shade(bw.tube(name, path, radius, "Braid", 8), 60)]
    if fittings:
        for a, b in ((path[0], path[1]), (path[-1], path[-2])):
            way = (Vector(b) - Vector(a)).normalized()
            objs.append(kit.shade(bw.tube(f"{name}_fit", [Vector(a), Vector(a) + way * 0.16],
                                          radius * 1.7, "Copper", 8), 60))
    return objs


def strip(name, points, width, depth, mat):
    """A flat LED or trim strip along a 3D path, standing `depth` out of the surface."""
    path = [Vector(p) for p in points]
    sections = []
    for i, p in enumerate(path):
        way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = way.cross(Vector((0, 0, 1)))
        if side.length < 0.1:
            side = way.cross(Vector((1, 0, 0)))
        side.normalize()
        up = side.cross(way).normalized()
        sections.append([p - up * width / 2, p + up * width / 2,
                         p + up * width / 2 + side * depth, p - up * width / 2 + side * depth])
    return kit.loft(name, sections, mat)


def bolt_ring(name, points, radius=0.05):
    """Hex bolt heads standing on a flare."""
    objs = []
    for i, (p, normal) in enumerate(points):
        head = kit.cylinder(f"{name}_{i}", (0, 0, 0), radius, 0.05, "Chrome", "Z", 6)
        rot = Vector((0, 0, 1)).rotation_difference(Vector(normal)).to_matrix().to_4x4()
        objs.append(kit.transform(head, Matrix.Translation(p) @ rot))
    return objs


def tow_hook(x, y, z, sign=1):
    """A red loop sticking out of the bumper."""
    ring = [(x, y + sign * (0.12 + 0.1 * math.cos(a)), z + 0.1 * math.sin(a))
            for a in (2 * math.pi * k / 12 for k in range(12))]
    return [kit.shade(bw.tube("tow", ring, 0.03, "Brake", 6, True), 60),
            kit.box("tow_base", (x - 0.05, x + 0.05), sorted((y, y + sign * 0.05)),
                    (z - 0.06, z + 0.06), "AlloyDark")]


def louvres(x0, x1, y0, y1, z_at, count, mat="Trim", depth=0.06, tilt=0.6):
    """Slats across a vent opening; `z_at(x, y)` is the surface height."""
    objs = []
    for k in range(count):
        y = y0 + (y1 - y0) * (k + 0.5) / count
        z = z_at((x0 + x1) / 2, y)
        objs.append(kit.prism("louvre", [(y - 0.03, z - depth), (y + 0.03, z - depth),
                                         (y + 0.03 - 0.06 * tilt, z + 0.005),
                                         (y - 0.03 - 0.06 * tilt, z + 0.005)],
                              "X", x0, x1, mat))
    return objs
