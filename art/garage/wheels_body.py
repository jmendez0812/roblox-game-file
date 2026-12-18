"""Wheels wing parts with baked textures: rack wheel sets, tires, brake sets, a tire changer, a balancer and tire
stacks. No real manufacturer's design. Colors are in the texture (the WheelsParts recipe), not the place's tint, so
one model can hold chrome, black and bronze rims or red, yellow and blue calipers.

Each asset is built around its own origin; body.build() then centers it, standing on Z 0, front toward -Y.
"""

import math

import kit
from mathutils import Matrix

kit.MATERIALS.setdefault("CaliperYellow", ("#D9A514", 0.2, 0.4, 0))
kit.MATERIALS.setdefault("CaliperBlue", ("#2350B0", 0.2, 0.4, 0))

TO_Y = Matrix.Rotation(math.radians(90), 4, "Z")  # kit.revolve spins around X; this turns its axis to Y.
TO_Z = Matrix.Rotation(math.radians(-90), 4, "Y")


def _tire(center, radius, width, inner, turn=None, sides=14):
    """A tire around X (or `turn`ed to another axis), open in the middle for a rim."""
    w = width / 2
    profile = [(-w, inner), (-w, radius - 0.12), (-w + 0.1, radius), (w - 0.1, radius), (w, radius - 0.12),
               (w, inner)]
    obj = kit.revolve("tire", profile, "Rubber", sides)
    return kit.transform(obj, Matrix.Translation(center) @ (turn or Matrix()))


def _rack_wheel(x, z, rim):
    """A wheel 2.4 across and 1 wide, facing -Y, with a five-spoke rim and a center cap."""
    objs = [_tire((x, 0, z), 1.2, 1.0, 0.84, TO_Y),
            kit.cylinder("rim", (x, -0.52, z), 0.84, 0.08, "AlloyDark" if rim == "AlloyDark" else rim, "Y", 10),
            kit.cylinder("cap", (x, -0.62, z), 0.24, 0.1, "Trim", "Y", 6)]
    for k in range(5):
        spoke = kit.box("spoke", (-0.07, 0.07), (-0.6, -0.56), (0.2, 0.8), rim)
        objs.append(kit.transform(spoke, Matrix.Translation((x, 0, z)) @ Matrix.Rotation(math.radians(72 * k), 4, "Y")))
    return objs


RACK_X = (-2.45, 0.0, 2.45)


def wheel_set():
    """Nine wheels for a wheel rack: chrome rims below, black in the middle, bronze on top."""
    return [obj for z, rim in ((1.8, "Chrome"), (4.8, "AlloyDark"), (7.8, "Bronze")) for x in RACK_X
            for obj in _rack_wheel(x, z, rim)]


def tire_set():
    """Sixteen tires for a tire rack, eight on each deck, standing side by side."""
    return [_tire((-3.24 + 0.925 * k, 0, z), 1.25, 0.88, 0.8) for z in (1.25, 4.45) for k in range(8)]


CALIPERS = ((-1.7, 5.55, "Brake"), (0.8, 5.55, "CaliperYellow"), (3.3, 5.55, "CaliperBlue"),
            (3.3, 8.25, "Brake"), (-1.7, 8.25, "CaliperYellow"), (0.8, 8.25, "CaliperBlue"))


def brake_set():
    """Six brakes for a brake board: rotors with slots, hats and colored calipers."""
    objs = []
    for z in (5.0, 7.7):
        for x in (-2.5, 0.0, 2.5):
            objs.append(kit.cylinder("rotor", (x, -0.225, z), 0.9, 0.25, "Alloy", "Y", 20))
            objs.append(kit.cylinder("hat", (x, -0.45, z), 0.45, 0.2, "AlloyDark", "Y", 12))
            for k in range(6):
                slot = kit.box("slot", (-0.03, 0.03), (-0.36, -0.34), (0.55, 0.82), "AlloyDark")
                objs.append(kit.transform(slot, Matrix.Translation((x, 0, z))
                                          @ Matrix.Rotation(math.radians(60 * k + 20), 4, "Y")))
    for x, z, mat in CALIPERS:
        objs.append(kit.box("caliper", (x - 0.3, x + 0.3), (-0.75, -0.35), (z - 0.3, z + 0.3), mat, 0.08))
    return objs


def tire_changer():
    """A tire changer 3 x 3.95 x 8: body, turntable with a tire on it, column, arm, head and pedals."""
    objs = [kit.box("body", (-1.5, 1.5), (-1.75, 1.75), (0.0, 3.0), "Paint", 0.08),
            kit.cylinder("turntable", (0, -0.3, 3.1), 1.25, 0.2, "Chrome", "Z", 20),
            _tire((0, -0.3, 3.65), 1.1, 0.7, 0.7, TO_Z),
            kit.box("column", (-0.3, 0.3), (1.0, 1.7), (3.0, 7.5), "Paint", 0.05),
            kit.box("arm", (-0.3, 0.3), (-0.5, 1.7), (7.5, 8.0), "AlloyDark", 0.05),
            kit.cylinder("shaft", (0, -0.25, 6.25), 0.12, 2.5, "Chrome", "Z", 8),
            kit.box("head", (-0.3, 0.3), (-0.6, 0.1), (4.6, 5.0), "AlloyDark", 0.04)]
    for a in range(4):
        jaw = kit.box("jaw", (-0.08, 0.08), (0.85, 1.1), (3.2, 3.35), "AlloyDark")
        objs.append(kit.transform(jaw, Matrix.Translation((0, -0.3, 0)) @ Matrix.Rotation(math.radians(90 * a), 4, "Z")))
    for x in (-0.8, 0.0, 0.8):
        objs.append(kit.box("pedal", (x - 0.25, x + 0.25), (-2.2, -1.75), (0.0, 0.3), "Rubber", 0.04))
    return objs


def wheel_balancer():
    """A wheel balancer 4.6 x 2.6 x 4.6: body, shaft with a wheel on it, hood and screen."""
    return [kit.box("body", (-1.2, 1.2), (-1.2, 1.2), (0.0, 3.0), "Paint", 0.08),
            kit.cylinder("shaft", (1.7, 0, 2.4), 0.15, 1.0, "Chrome", "X", 8),
            _tire((2.65, 0, 2.4), 1.2, 0.9, 0.84),
            kit.cylinder("rim", (3.15, 0, 2.4), 0.84, 0.1, "Chrome", "X", 12),
            kit.box("hood_post", (0.9, 1.5), (1.0, 1.3), (3.0, 3.7), "AlloyDark"),
            kit.box("hood", (1.5, 3.4), (-1.3, 1.3), (3.7, 3.9), "AlloyDark", 0.04),
            kit.box("screen_post", (-0.9, 0.9), (0.8, 1.0), (3.0, 4.6), "AlloyDark"),
            kit.box("screen", (-0.75, 0.75), (0.72, 0.8), (3.2, 4.4), "Glass")]


def tire_stack():
    """Four tires lying in a stack, a chrome rim on top."""
    objs = [_tire((0, 0, 0.45 + 0.9 * k), 1.25, 0.9, 0.8, TO_Z) for k in range(4)]
    objs.append(kit.cylinder("rim", (0, 0, 3.65), 0.85, 0.1, "Chrome", "Z", 12))
    return objs


NEW = {
    "WheelSet": ("WheelsParts", wheel_set),
    "TireSet": ("WheelsParts", tire_set),
    "BrakeSet": ("WheelsParts", brake_set),
    "TireChanger": ("WheelsParts", tire_changer),
    "WheelBalancer": ("WheelsParts", wheel_balancer),
    "TireStack": ("WheelsParts", tire_stack),
}
