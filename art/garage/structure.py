"""Workshop furniture and building steel for the garage. Sizes match the props they replace.

Each function returns (textured objects, glowing objects). Glowing objects are Neon parts in game.
"""

import math

import kit
from garage import parts as p
from mathutils import Matrix, Vector

RACK_DECKS = (0.5, 4.4, 8.3)  # Top of each deck, from AeroShelf in garage_kit/stages/s3_aero.py.


def rack():
    """Pallet rack, 10 x 4 x 12, open front and back. Stock is separate."""
    objs = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            objs.append(p.centered(sx * 4.825, sy * 1.825, 6.0, 0.35, 0.35, 12.0, "perforated"))
            objs.append(p.box((sx * 4.4, sx * 4.99), (sy * 1.4, sy * 1.99), (0, 0.07), "metal", 0))
        for z in (*[d - 0.15 for d in RACK_DECKS], 11.8):
            objs.append(p.centered(sx * 4.825, 0, z, 0.16, 3.3, 0.3, "beam", 0))
        # Braces run front to back between decks, turning at each deck as on the reference.
        for (low, high), way in zip(((0.65, 4.0), (4.55, 7.9), (8.45, 11.6)), (1, -1, 1)):
            objs.append(p.strut((sx * 4.87, -way * 1.6, low), (sx * 4.87, way * 1.6, high), 0.22, 0.07))
    for top in RACK_DECKS:
        objs.append(p.box((-4.65, 4.65), (-1.86, 1.86), (top - 0.12, top), "deck", 0, rows=1))
        for y in (-1.92, 1.92):
            objs.append(p.box((-4.65, 4.65), (y - 0.07, y + 0.07), (top - 0.4, top + 0.06), "beam"))
        for x in (-1.6, 1.6):
            objs.append(p.box((x - 0.08, x + 0.08), (-1.85, 1.85), (top - 0.3, top - 0.12), "steel", 0))
    for y in (-1.92, 1.92):
        objs.append(p.box((-4.65, 4.65), (y - 0.07, y + 0.07), (11.6, 11.95), "beam"))
    for low, high in ((4.5, 7.9), (8.5, 11.6)):
        for way in (-1, 1):
            objs.append(p.strut((-4.65 * way, 1.95, low), (4.65 * way, 1.95, high), 0.14, 0.04,
                                "metal"))
    glow = [p.light((-4.4, 4.4), (-1.8, -1.66), (z - 0.5, z - 0.4)) for z in RACK_DECKS[1:]]
    glow.append(p.light((-4.4, 4.4), (-1.8, -1.66), (11.5, 11.6)))
    return objs, glow


def fender_board():
    """Pegboard with a glowing frame, 8 wide, 3 to 9 studs up the wall."""
    objs = [p.box((-3.9, 3.9), (-0.02, 0.1), (3.1, 8.9), "board", 0, rows=2)]
    for z in (3.1, 8.9):
        objs.append(p.box((-4, 4), (-0.2, 0.1), (z - 0.1, z + 0.1), "steel"))
    for x in (-3.9, 3.9):
        objs.append(p.box((x - 0.1, x + 0.1), (-0.2, 0.1), (3.2, 8.8), "steel"))
    for x in (-2.0, 2.0):
        for z in (5.35, 8.15):
            for side in (-0.5, 0.5):
                objs.append(p.rod((x + side, -0.02, z), (x + side, -0.3, z + 0.05), 0.035))
    glow = [p.light((-3.72, 3.72), (-0.14, -0.04), (z - 0.05, z + 0.05)) for z in (3.28, 8.72)]
    glow += [p.light((x - 0.05, x + 0.05), (-0.14, -0.04), (3.33, 8.67)) for x in (-3.72, 3.72)]
    return objs, glow


def bumper_stand():
    """The inspection stand: two feet, posts, rails and rubber pads. Its bumper is separate."""
    objs = []
    for sx in (-1, 1):
        x = sx * 2.1
        objs.append(p.centered(x, 0, 0.12, 0.28, 1.96, 0.24, "beam"))
        for sy in (-1, 1):
            objs.append(p.centered(x, sy * 0.55, 1.2, 0.2, 0.2, 2.0, "steel"))
            objs.append(p.centered(x, sy * 0.86, 0.02, 0.36, 0.24, 0.04, "rubber", 0))
        objs.append(p.centered(x, 0, 2.2, 0.24, 1.5, 0.2, "beam"))
        objs.append(p.centered(x, 0, 2.34, 0.3, 1.5, 0.1, "rubber"))
        objs.append(p.strut((x, -0.5, 0.3), (x, 0.5, 2.0), 0.12, 0.06, "steel"))
    for y, z in ((-0.55, 0.5), (0.55, 0.5), (0.55, 1.9)):
        objs.append(p.centered(0, y, z, 4.0, 0.16, 0.16, "steel"))
    return objs, []


def _spanner(x, y, z, length):
    half = 0.035
    return [p.box((x - half, x + half), (y - 0.03, y), (z - length + 0.14, z - 0.14), "metal", 0),
            kit.shade(p.rod((x, y - 0.04, z - 0.1), (x, y, z - 0.1), 0.12, "metal", 6)),
            p.rod((x, y - 0.04, z - length + 0.1), (x, y, z - length + 0.1), 0.1, "metal", 6)]


def workbench(width=10.0, depth=4.0):
    """Workbench 10 x 4 x 7: drawers on both sides, a beech top, pegboard, tools and a vise. Another
    width or depth resizes the same bench."""
    objs = [p.box((-5, 5), (-2, 2), (2.95, 3.2), "wood", 0.03, rows=1)]
    for low, high, heights in ((-4.85, -1.85, (0.38, 0.38, 0.5, 0.5, 0.64)),
                               (1.85, 4.85, (0.5, 0.8, 1.1))):
        objs.append(p.box((low, high), (-1.75, 1.85), (0.3, 2.95), "steel", 0.03, rows=2))
        objs += p.drawers((low + 0.1, high - 0.1), (0.4, 2.85), -1.75, heights)
        objs.append(p.box((low + 0.1, high - 0.1), (-1.6, 1.8), (0, 0.3), "steel", 0))
    objs.append(p.box((-1.85, 1.85), (-1.6, 1.8), (0.55, 0.68), "deck", 0, rows=1))
    objs.append(p.box((-1.85, 1.85), (1.7, 1.8), (0.68, 2.95), "steel", 0, rows=2))
    # Toolbox and bins on the shelf.
    objs.append(p.box((-1.5, -0.1), (-1.2, 0.2), (0.68, 1.5), "steel", 0.05))
    objs.append(p.rod((-1.2, -0.5, 1.66), (-0.4, -0.5, 1.66), 0.05))
    for x in (0.55, 1.3):
        objs.append(p.box((x - 0.3, x + 0.3), (-1.2, 0.2), (0.68, 1.15), "rubber", 0.04))
    # Board behind the bench.
    for x in (-4.9, 4.9):
        objs.append(p.box((x - 0.1, x + 0.1), (1.75, 2.0), (3.2, 7.0), "perforated", 0))
    objs.append(p.box((-4.8, 4.8), (1.86, 1.98), (3.2, 6.8), "board", 0, rows=2))
    objs.append(p.box((-4.8, 4.8), (1.6, 2.0), (6.8, 7.0), "beam"))
    for index, (x, length) in enumerate(((-4.2, 1.7), (-3.75, 1.5), (-3.3, 1.35), (-2.85, 1.2),
                                         (-2.45, 1.05), (-2.1, 0.95))):
        objs += _spanner(x, 1.86, 6.45, length)
    # Hammers and pliers.
    for x in (-1.2, -0.6):
        objs.append(p.rod((x, 1.78, 4.9), (x, 1.78, 6.2), 0.05, "wood"))
        objs.append(p.box((x - 0.25, x + 0.25), (1.7, 1.86), (6.15, 6.4), "metal", 0.03))
    for x in (0.2, 0.7, 1.2):
        objs.append(p.rod((x, 1.8, 5.3), (x, 1.8, 5.9), 0.07, "rubber"))
        objs.append(p.rod((x, 1.8, 5.9), (x, 1.8, 6.5), 0.03))
    # A shelf of small bins on the right.
    objs.append(p.box((2.0, 4.6), (1.2, 1.86), (4.9, 4.98), "steel", 0))
    for k in range(5):
        x = 2.28 + 0.5 * k
        objs.append(p.box((x - 0.21, x + 0.21), (1.25, 1.8), (4.98, 5.35), "rubber", 0.03))
    # The bench stands in the open, so its back is seen too: spanners and grinding discs.
    for x, length in ((3.6, 1.6), (3.15, 1.4), (2.7, 1.2), (2.3, 1.05)):
        for piece in _spanner(x, 0, 6.4, length):
            objs.append(kit.transform(piece, Matrix.Translation((0, 1.98, 0))
                                      @ Matrix.Rotation(math.pi, 4, "Z")))
    for x, z, size in ((-0.2, 5.75, 0.55), (1.15, 5.8, 0.45), (2.2, 5.85, 0.35)):
        objs.append(p.rod((x, 1.98, z), (x, 2.04, z), size, "rubber", 20))
        objs.append(p.rod((x, 2.04, z), (x, 2.07, z), size * 0.35, "metal", 12))
    for x in (-3.35, 3.35):
        objs.append(p.box((x - 1.3, x + 1.3), (1.85, 1.9), (0.55, 2.7), "steel", 0.02, rows=2))
    # Vise.
    objs.append(p.box((3.4, 4.3), (-1.7, -0.7), (3.2, 3.34), "steel", 0.02))
    objs.append(p.box((3.55, 4.15), (-1.25, -0.8), (3.34, 4.0), "metal", 0.05))
    objs.append(p.box((3.55, 4.15), (-1.75, -1.4), (3.5, 4.0), "metal", 0.05))
    objs.append(p.rod((3.85, -2.0, 3.62), (3.85, -1.2, 3.62), 0.07))
    objs.append(p.rod((3.55, -1.95, 3.62), (4.15, -1.95, 3.62), 0.035))
    glow = [p.light((-4.5, 4.5), (1.62, 1.76), (6.7, 6.8))]
    if (width, depth) != (10.0, 4.0):
        p.resized(objs, width / 10.0, depth / 4.0)
        p.resized(glow, width / 10.0, depth / 4.0)
    return objs, glow


def tool_cabinet(width=3.6, depth=2.0, height=4.3):
    """Rolling tool cabinet, 3.6 x 2 x 4.3. Another size resizes the same cabinet."""
    objs = [p.box((-1.7, 1.7), (-0.9, 0.95), (0.5, 4.0), "steel", 0.04, rows=2)]
    objs += p.drawers((-1.6, 1.6), (0.6, 3.9), -0.9, (0.36, 0.36, 0.46, 0.46, 0.7, 0.96))
    objs.append(p.box((-1.75, 1.75), (-1.0, 1.0), (4.0, 4.1), "rubber"))
    for x in (-1.7, 1.7):
        objs.append(p.box((x - 0.04, x + 0.04), (-1.0, 1.0), (4.1, 4.2), "steel", 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            objs += p.caster(sx * 1.4, sy * 0.65, 0.5)
    objs.append(p.rod((1.95, -0.6, 3.5), (1.95, 0.6, 3.5), 0.06))
    for y in (-0.6, 0.6):
        objs.append(p.rod((1.7, y, 3.5), (1.95, y, 3.5), 0.045))
    # A socket case and a can left on top.
    objs.append(p.box((-1.3, -0.2), (-0.4, 0.4), (4.1, 4.36), "steel", 0.04))
    objs.append(p.rod((0.8, 0.2, 4.1), (0.8, 0.2, 4.65), 0.16, "metal", 12))
    if (width, depth, height) != (3.6, 2.0, 4.3):
        p.resized(objs, width / 3.6, depth / 2.0, height / 4.3)
    return objs, []


def tool_cart():
    """Three-tray cart, 3 x 1.9 x 3.6, with a few parts on it."""
    objs = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            objs.append(p.centered(sx * 1.4, sy * 0.85, 1.9, 0.12, 0.12, 2.9, "steel", 0))
            objs += p.caster(sx * 1.35, sy * 0.8, 0.45)
    for z in (0.6, 1.9, 3.2):
        objs.append(p.box((-1.4, 1.4), (-0.85, 0.85), (z, z + 0.06), "deck", 0, rows=1))
        for y in (-0.86, 0.86):
            objs.append(p.box((-1.4, 1.4), (y - 0.04, y + 0.04), (z, z + 0.28), "steel", 0))
        for x in (-1.41, 1.41):
            objs.append(p.box((x - 0.04, x + 0.04), (-0.85, 0.85), (z, z + 0.28), "steel", 0))
    objs.append(p.box((-1.1, 0.1), (-0.5, 0.4), (1.96, 2.5), "steel", 0.04))
    for x, y in ((0.6, -0.3), (0.95, 0.1), (0.6, 0.35)):
        objs.append(p.rod((x, y, 1.96), (x, y, 2.65), 0.14, "metal", 10))
    objs.append(p.box((-1.0, -0.2), (-0.4, 0.4), (0.66, 1.2), "rubber", 0.04))
    objs.append(p.box((-0.8, 0.5), (-0.35, 0.2), (3.26, 3.46), "steel", 0.03))
    objs.append(p.rod((0.75, -0.4, 3.32), (1.1, 0.5, 3.32), 0.05))
    return objs, []


TRUSS_LENGTH = 17.5
TRUSS_HEIGHT = 2.6


def truss():
    """One roof truss segment along X, hanging down from Z 0."""
    half, objs = TRUSS_LENGTH / 2, []
    for z in (-0.2, -TRUSS_HEIGHT + 0.2):
        objs.append(p.centered(0, 0, z, TRUSS_LENGTH, 0.5, 0.12, "steel", 0))
        objs.append(p.centered(0, 0, z - math.copysign(0.2, z + 1), TRUSS_LENGTH, 0.12, 0.4, "beam", 0))
    panels, low, high = 6, -TRUSS_HEIGHT + 0.35, -0.35
    step = TRUSS_LENGTH / panels
    for k in range(panels):
        x = -half + k * step
        a, b = ((x, 0, low), (x + step, 0, high)) if k % 2 else ((x, 0, high), (x + step, 0, low))
        for y in (-0.12, 0.12):
            objs.append(p.strut((a[0], y, a[2]), (b[0], y, b[2]), 0.26, 0.08, "beam"))
        objs.append(p.box((x - 0.35, x + 0.35), (-0.05, 0.05), (a[2] - 0.3, a[2] + 0.3), "steel", 0))
    return objs, []


DUCT_LENGTH = 11.6


def duct():
    """One air duct segment along X, hanging from Z 0, with a grille underneath."""
    half, objs = DUCT_LENGTH / 2, []
    body = p.box((-half, half), (-1.0, 1.0), (-2.2, -0.6), "deck", 0.03)
    # The duct uses plain painted steel: the tread pattern would look wrong on it.
    p._uv_strip(body, "steel")
    objs.append(body)
    for x in (-half + 0.08, 0, half - 0.08):
        objs.append(p.box((x - 0.08, x + 0.08), (-1.1, 1.1), (-2.3, -0.5), "steel", 0))
    for x in (-half + 1.5, half - 1.5):
        for y in (-1.02, 1.02):
            objs.append(p.box((x - 0.04, x + 0.04), (y - 0.04, y + 0.04), (-0.6, 0), "metal", 0))
        objs.append(p.box((x - 0.9, x + 0.9), (-0.6, 0.6), (-2.26, -2.2), "steel", 0))
        for k in range(4):
            y = -0.42 + 0.28 * k
            objs.append(p.box((x - 0.8, x + 0.8), (y - 0.05, y + 0.05), (-2.32, -2.26), "rubber", 0))
    return objs, []


HEX_RADIUS = 3.6
HEX_DROP = 4.6


def hex_light():
    """A hexagon light hanging from Z 0 on three cables."""
    def ring(radius, width, low, high, mat):
        loops = []
        for r, z in ((radius - width, low), (radius + width, low), (radius + width, high),
                     (radius - width, high)):
            loops.append([Vector((r * math.cos(math.radians(60 * k)), r * math.sin(
                math.radians(60 * k)), z)) for k in range(6)])
        verts = [v for loop in loops for v in loop]
        faces = [(a * 6 + k, a * 6 + (k + 1) % 6, (a + 1) % 4 * 6 + (k + 1) % 6, (a + 1) % 4 * 6 + k)
                 for a in range(4) for k in range(6)]
        return kit.mesh("ring", verts, faces, mat)

    frame = []
    for k in range(6):  # Six straight channels, so each lies along the trim sheet.
        a, b = (Vector((HEX_RADIUS * math.cos(math.radians(60 * q)),
                        HEX_RADIUS * math.sin(math.radians(60 * q)), -HEX_DROP)) for q in (k, k + 1))
        frame.append(p.strut(a, b, 0.3, 0.42, "steel"))
        frame.append(p.centered(a.x, a.y, -HEX_DROP, 0.5, 0.5, 0.34, "steel", 0.04))
    for k in (0, 2, 4):
        x, y = (HEX_RADIUS * f(math.radians(60 * k)) for f in (math.cos, math.sin))
        frame.append(p.rod((x, y, 0.15 - HEX_DROP), (x * 0.5, y * 0.5, 0), 0.03, "steel", 4))
    return frame, [ring(HEX_RADIUS, 0.13, -0.24 - HEX_DROP, -0.14 - HEX_DROP, "Light")]


def _tape_run(length):
    """Striped floor tape along X. Pieces of 8 studs keep the stripes at their real size."""
    objs, x = [], -length / 2
    while x < length / 2 - 0.01:
        end = min(x + 8.0, length / 2)
        objs.append(p.box((x, end), (-0.2, 0.2), (0.0, 0.02), "tape", 0))
        x = end
    return objs, []


def tape_corner():
    return [p.box((-0.2, 2.2), (-0.2, 0.2), (0.0, 0.021), "tape", 0),
            p.box((-0.2, 0.2), (0.2, 2.2), (0.0, 0.021), "tape", 0)], []


ASSETS = {
    "Rack": rack,
    "FenderBoard": fender_board,
    "BumperStand": bumper_stand,
    "Workbench": workbench,
    "ToolCabinet": tool_cabinet,
    "ToolCart": tool_cart,
    "Truss": truss,
    "Duct": duct,
    "HexLight": hex_light,
    "TapeLong": lambda: _tape_run(32.0),
    "TapeShort": lambda: _tape_run(20.0),
    "TapeCorner": tape_corner,
}
