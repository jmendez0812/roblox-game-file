"""The Engine wing's boards, stands and frames, on the workshop trim sheet. Sizes match the props they dress.

Axes are the prop's own: +X right, front toward -Y, back (the wall) toward +Y, floor at Z 0. What hangs or
stands on them (coilovers, wheels, seats, engines, cages) is separate, in engine_body.py. Each function
returns (textured objects, glowing objects), as in structure.py.
"""

from garage import parts as p
from garage import structure
from garage.engine_bay import COILOVER_X, SEAT_TOP, SEAT_X, WHEEL_X, WHEEL_Z



def _board(width, low, high):
    """Pegboard in a steel frame, `width` wide from `low` to `high` up the wall, and the LED under its top."""
    half = width / 2
    objs = [p.box((-half + 0.1, half - 0.1), (-0.02, 0.1), (low + 0.1, high - 0.1), "board", 0, rows=2)]
    for z in (low + 0.1, high - 0.1):
        objs.append(p.box((-half, half), (-0.2, 0.1), (z - 0.1, z + 0.1), "steel"))
    for x in (-half + 0.1, half - 0.1):
        objs.append(p.box((x - 0.1, x + 0.1), (-0.2, 0.1), (low + 0.2, high - 0.2), "steel"))
    glow = [p.light((-half + 0.4, half - 0.4), (-0.2, -0.1), (high - 0.45, high - 0.3))]
    return objs, glow


def coilover_board():
    """Pegboard 8 wide, 3 to 9 up the wall, with a hook for each of six coilovers."""
    objs, glow = _board(8.0, 3.0, 9.0)
    for x in COILOVER_X:
        objs.append(p.rod((x, -0.02, 8.0), (x, -0.42, 8.0), 0.04))
        objs.append(p.rod((x, -0.42, 7.98), (x, -0.42, 8.22), 0.035))
        objs.append(p.box((x - 0.12, x + 0.12), (-0.08, -0.02), (7.85, 8.15), "metal", 0))
    return objs, glow


def steering_board():
    """Pegboard 6 wide, 4 to 9 up the wall, with a peg for each of six steering wheels."""
    objs, glow = _board(6.0, 4.0, 9.0)
    for x in WHEEL_X:
        for z in WHEEL_Z:
            objs.append(p.rod((x, -0.02, z), (x, -0.3, z), 0.07, "metal", 8))
            objs.append(p.box((x - 0.14, x + 0.14), (-0.08, -0.02), (z - 0.14, z + 0.14), "steel", 0))
    return objs, glow


def seat_stand():
    """Display platform 9 x 3.5 x 0.8, tread on top, an LED along its front and rails for three seats."""
    objs = [p.box((-4.5, 4.5), (-1.75, 1.75), (0.05, 0.74), "steel", 0.03, rows=0),
            p.box((-4.45, 4.45), (-1.7, 1.7), (0.74, 0.8), "deck", 0, rows=1),
            p.box((-4.35, 4.35), (-1.6, 1.6), (0.0, 0.05), "rubber", 0)]
    for x in SEAT_X:
        for side in (-0.55, 0.55):
            objs.append(p.box((x + side - 0.06, x + side + 0.06), (-0.9, 0.5), (0.8, SEAT_TOP), "metal", 0))
        objs.append(p.box((x - 0.62, x + 0.62), (-0.86, -0.74), (0.8, 0.9), "steel", 0))
        objs.append(p.box((x - 0.62, x + 0.62), (0.36, 0.48), (0.8, 0.9), "steel", 0))
    glow = [p.light((-4.3, 4.3), (-1.85, -1.75), (0.5, 0.65))]
    return objs, glow


def pallet_base():
    """Wooden pallet 4.4 x 4.4 x 0.55: bottom boards, blocks, cross boards and a slatted deck."""
    objs = []
    for y in (-1.95, 0.0, 1.95):
        objs.append(p.box((-2.2, 2.2), (y - 0.3, y + 0.3), (0.0, 0.1), "wood", 0.01))
        for x in (-1.95, 0.0, 1.95):
            objs.append(p.box((x - 0.25, x + 0.25), (y - 0.25, y + 0.25), (0.1, 0.32), "wood", 0.01))
    for x in (-1.95, 0.0, 1.95):
        objs.append(p.box((x - 0.3, x + 0.3), (-2.2, 2.2), (0.32, 0.42), "wood", 0.01))
    for k in range(7):
        y = -1.95 + 0.65 * k
        objs.append(p.box((-2.2, 2.2), (y - 0.25, y + 0.25), (0.42, 0.55), "wood", 0.01))
    return objs, []


ENGINE_ON_STAND = (-0.2, 0.0, 1.4)  # Where an engine block sits on the stand, its base center.


def engine_stand_frame():
    """Rolling engine stand, 4 x 2.6 x 3.1: an H base on casters, a post, a head and four mounting arms."""
    objs = []
    for y in (-1.1, 1.1):
        objs.append(p.box((-3.0, 1.0), (y - 0.13, y + 0.13), (0.32, 0.58), "steel"))
        for x in (-2.85, 0.85):
            objs += p.caster(x, y, 0.32)
    objs.append(p.box((-2.75, -2.45), (-1.0, 1.0), (0.32, 0.58), "steel"))
    objs.append(p.box((-2.75, -2.45), (-0.15, 0.15), (0.58, 3.0), "steel"))
    objs.append(p.strut((-1.4, 0.0, 0.58), (-2.45, 0.0, 2.0), 0.2, 0.12, "steel"))
    objs.append(p.rod((-2.45, 0.0, 2.75), (-1.75, 0.0, 2.75), 0.16, "steel", 10))
    objs.append(p.box((-1.75, -1.6), (-0.55, 0.55), (2.2, 3.3), "steel"))
    for y, z in ((-0.95, 1.85), (0.95, 1.85), (-0.95, 3.65), (0.95, 3.65)):
        objs.append(p.strut((-1.6, y * 0.4, 2.75 + (z - 2.75) * 0.4), (-1.5, y, z), 0.14, 0.08, "steel"))
    objs.append(p.rod((-2.6, -0.15, 2.75), (-2.6, -0.9, 2.75), 0.05))
    objs.append(p.rod((-2.6, -0.9, 2.75), (-2.6, -0.9, 3.15), 0.07, "rubber", 8))
    return objs, []


def cage_frame():
    """Display plinth 9 x 13.5 x 0.5 for a roll cage, tread on top and an LED along its front."""
    objs = [p.box((-4.5, 4.5), (-6.5, 7.0), (0.04, 0.44), "steel", 0.03, rows=1),
            p.box((-4.45, 4.45), (-6.45, 6.95), (0.44, 0.5), "deck", 0, rows=1),
            p.box((-4.35, 4.35), (-6.35, 6.85), (0.0, 0.04), "rubber", 0)]
    for x in (-2.95, 2.95):
        for y in (-4.5, 6.1):
            objs.append(p.box((x - 0.3, x + 0.3), (y - 0.3, y + 0.3), (0.5, 0.56), "metal", 0))
    glow = [p.light((-4.3, 4.3), (-6.6, -6.5), (0.15, 0.35))]
    return objs, glow


def cage_jig():
    """Welding table 10 x 5 x 3 with a holed top, and clamp blocks that hold a half cage."""
    objs = []
    for x in (-4.7, 4.7):
        for y in (-2.2, 2.2):
            objs.append(p.box((x - 0.15, x + 0.15), (y - 0.15, y + 0.15), (0.1, 2.8), "steel"))
            objs.append(p.box((x - 0.22, x + 0.22), (y - 0.22, y + 0.22), (0.0, 0.1), "rubber", 0))
        objs.append(p.box((x - 0.12, x + 0.12), (-2.05, 2.05), (0.45, 0.65), "steel", 0))
    for y in (-2.2, 2.2):
        objs.append(p.box((-4.55, 4.55), (y - 0.12, y + 0.12), (2.5, 2.8), "beam"))
        objs.append(p.box((-4.55, 4.55), (y - 0.1, y + 0.1), (0.45, 0.65), "steel", 0))
    objs.append(p.box((-5.0, 5.0), (-2.5, 2.5), (2.8, 3.0), "board", 0, rows=1))
    for x in (-2.85, 2.85):
        objs.append(p.box((x - 0.4, x + 0.4), (0.1, 0.9), (3.0, 3.55), "steel"))
        objs.append(p.box((x - 0.15, x + 0.15), (0.2, 0.8), (3.55, 3.7), "metal", 0))
        objs.append(p.rod((x, 0.5, 3.7), (x, 0.5, 4.05), 0.05))
    return objs, []


ASSETS = {
    "Workbench8x3": lambda: structure.workbench(8.0, 3.0),
    "ToolChest": lambda: structure.tool_cabinet(4.0, 2.0, 4.0),
    "CoiloverBoard": coilover_board,
    "SteeringBoard": steering_board,
    "SeatStand": seat_stand,
    "PalletBase": pallet_base,
    "EngineStandFrame": engine_stand_frame,
    "CageFrame": cage_frame,
    "CageJig": cage_jig,
}
