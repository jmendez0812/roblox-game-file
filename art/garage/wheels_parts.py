"""The Wheels wing's racks and boards, on the workshop trim sheet. Sizes match the props they dress.

Axes are the prop's own: +X right, front toward -Y, floor at Z 0. What they hold is in wheels_body.py.
Each function returns (textured objects, glowing objects), as in structure.py.
"""

from garage import parts as p
from garage.engine_parts import _board


def wheel_rack():
    """Steel shelving 8 x 2 x 9.6 with three galvanized decks, back rails and an LED under the top two decks' lips."""
    objs = []
    for x in (-3.85, 3.85):
        for y in (-0.85, 0.85):
            objs.append(p.box((x - 0.15, x + 0.15), (y - 0.15, y + 0.15), (0.0, 9.6), "steel"))
    for z in (3.0, 6.0):
        objs.append(p.box((-3.7, 3.7), (0.75, 1.0), (z, z + 0.4), "beam"))
    for z in (0.4, 3.4, 6.4):
        objs.append(p.box((-3.7, 3.7), (-1.0, 1.0), (z, z + 0.2), "deck", 0, rows=1))
    glow = [p.light((-3.6, 3.6), (-1.0, -0.86), (z - 0.15, z)) for z in (3.4, 6.4)]
    return objs, glow


def tire_rack():
    """Steel shelving 8 x 3 x 7 with two galvanized decks and beams along the upper deck."""
    objs = []
    for x in (-3.85, 3.85):
        for y in (-1.35, 1.35):
            objs.append(p.box((x - 0.15, x + 0.15), (y - 0.15, y + 0.15), (0.0, 7.0), "steel"))
    for z in (0.4, 3.6):
        objs.append(p.box((-3.7, 3.7), (-1.5, 1.5), (z, z + 0.2), "deck", 0, rows=1))
    for y in (-1.375, 1.375):
        objs.append(p.box((-3.7, 3.7), (y - 0.125, y + 0.125), (3.2, 3.6), "beam"))
    return objs, []


def brake_board():
    """Pegboard 8 wide, 3.5 to 9.5 up the wall, with an LED under its top: brakes hang on it."""
    return _board(8.0, 3.5, 9.5)


ASSETS = {
    "WheelRack": wheel_rack,
    "TireRack": tire_rack,
    "BrakeBoard": brake_board,
}
