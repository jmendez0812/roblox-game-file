"""More road wheels, and the off-road wheels of the Boulderjack.

Road wheels are 2.2 studs high like those in wheels.py and off-road wheels are 3.1 studs high.
The outer face points toward +X. They are in their own file because the approved Hoshi RS is
fingerprinted with wheels.py.
"""

import math

import bodywork as bw
import kit
from mathutils import Matrix
from models.wheels import (RIM_RADIUS, _brake, _dish, _even_spokes, _hub, _polar, _rim, _spin,
                           _spoked_face, _tire)

TRUCK_RADIUS = 1.55
TRUCK_RIM = 1.13  # The off-road rim is the road rim, this much larger.


# --- Road wheels -----------------------------------------------------------------------------


def halo_ten():
    """Five pairs of slim spokes that spread toward the rim: the factory wheel of the Solvane."""
    name = "halo"
    spokes = []
    for i in range(5):
        centre = 2 * math.pi * (i + 0.5) / 5
        spokes.append((centre - 0.2, 0.036, 0.03, (0.36, 0.745, 0.06, 0.05, 1)))
        spokes.append((centre + 0.2, 0.036, 0.03, (0.28, 0.745, 0.06, 0.07, 2)))
    return [
        _tire(name, 38), *_rim(name, 38, "AlloyDark", "Rubber", 0.23), *_brake(name, "Alloy"),
        _spoked_face(name, "AlloyDark", spokes, _dish(0.1, 0.23, 1.4), 0.09, 0, 0.014, (0.5,)),
        *_hub(name, 0.1, 5, "Alloy"),
    ]


def mesh_fourteen():
    """Many thin spokes with a bright lip."""
    name = "mesh"
    spokes = _even_spokes(14, 0.022, 0.02, (0.33, 0.745, 0.035, 0.05, 0))
    return [
        _tire(name, 36), *_rim(name, 36, "Chrome", "Rubber", 0.2), *_brake(name, "AlloyDark"),
        _spoked_face(name, "Alloy", spokes, _dish(0.08, 0.2, 1.3), 0.07, 0, 0.01, (0.5,)),
        *_hub(name, 0.08, 5, "Chrome"),
    ]


def deep_dish():
    """A small star far inside a wide polished lip."""
    name = "dish"
    spokes = _even_spokes(6, 0.07, 0.085, (0.3, 0.72, 0.07, 0.08, 2))
    lip = [(0.08, 0.755), (0.2, 0.772), (0.318, 0.782), (0.348, 0.8), (0.342, 0.834), (0.08, 0.81)]
    return [
        _tire(name, 40), _spin(f"{name}_lip", lip, "Chrome", 40, 40),
        _spin(f"{name}_barrel", [(0.09, 0.766), (-0.13, 0.735), (-0.13, 0), (-0.31, 0),
                                 (-0.33, 0.81)], "Rubber", 40, 40),
        *_brake(name, "Alloy"),
        _spoked_face(name, "AlloyDark", spokes, _dish(0.075, 0.1, 1.2), 0.05, 0.012, 0.014),
        *_hub(name, 0.075, 5, "Chrome"),
    ]


def monoblock():
    """A smooth disc with ten deep slots near the rim."""
    name = "mono"

    def surface(radius):
        return 0.27 - 0.06 * (radius / RIM_RADIUS) ** 2

    spokes = _even_spokes(10, 0.07, 0.1, (0.5, 0.72, 0.05, 0.05, 1))
    return [
        _tire(name, 40), *_rim(name, 40, "Alloy", "Rubber", 0.21), *_brake(name, "AlloyDark"),
        _spoked_face(name, "Alloy", spokes, surface, 0.12, 0, 0.018),
        _spin(f"{name}_ring", [(0.2, 0), (0.2, 0.2), (0.285, 0.18), (0.285, 0)], "AlloyDark", 24,
              35),
        *_hub(name, 0.285, 5, "Alloy"),
    ]


def split_seven():
    """Seven broad spokes in bronze, each with a narrow slot."""
    name = "split"
    spokes = []
    for i in range(7):
        centre = 2 * math.pi * (i + 0.5) / 7
        spokes.append((centre - 0.1, 0.03, 0.03, (0.42, 0.72, 0.02, 0.025, 0)))
        spokes.append((centre + 0.1, 0.03, 0.03, (0.29, 0.745, 0.06, 0.07, 1)))
    return [
        _tire(name, 35), *_rim(name, 35, "Bronze", "Rubber", 0.22), *_brake(name, "Alloy"),
        _spoked_face(name, "Bronze", spokes, _dish(0.06, 0.22, 1.5), 0.08, 0, 0.012, (0.5,)),
        *_hub(name, 0.06, 5, "AlloyDark"),
    ]


# --- Off-road wheels --------------------------------------------------------------------------


def _mud_tire(name):
    """A tall tire with rows of staggered blocks."""
    profile = [(0.34, 0.9), (0.42, 0.98), (0.475, 1.14), (0.48, 1.3), (0.44, 1.42), (0.36, 1.485),
               (-0.36, 1.485), (-0.44, 1.42), (-0.48, 1.2), (-0.36, 0.9)]
    objs = [_spin(f"{name}_tire", profile, "Rubber", 36, 40)]

    def block(angle, half_angle, outline):
        """A solid between two angles. `outline` is (x, radius) points in order."""
        return kit.loft("block", [[_polar(x, r, angle + side * half_angle) for x, r in outline]
                                  for side in (-1, 1)], "Rubber")

    count = 18
    for index in range(count):
        angle = 2 * math.pi * index / count
        half = math.pi / count
        top = TRUCK_RADIUS
        shoulder = [(0.2, 1.47), (0.2, top), (0.4, top - 0.02), (0.5, 1.43), (0.505, 1.3),
                    (0.46, 1.3), (0.42, 1.43)]
        mirrored = [(-x, r) for x, r in shoulder[:4]] + [(-0.46, 1.42)]
        middle = [(-0.13, 1.47), (-0.13, top), (0.13, top), (0.13, 1.47)]
        objs += [kit.shade(block(angle, half * 0.62, shoulder), 30),
                 kit.shade(block(angle + half, half * 0.62, mirrored), 30),
                 kit.shade(block(angle + half * 0.5, half * 0.72, middle), 30)]
    return objs


def _truck(name, rim_parts):
    for part in rim_parts:
        part.data.transform(Matrix.Scale(TRUCK_RIM, 4))
    return _mud_tire(name) + rim_parts


def _bead_ring(name, mat, bolt_mat, bolts=12):
    """A bolted ring that clamps the tire."""
    ring = _spin(f"{name}_bead", [(0.26, 0.72), (0.37, 0.735), (0.385, 0.76), (0.385, 0.83),
                                  (0.36, 0.855), (0.26, 0.855)], mat, 36, 35)
    objs = [ring]
    for index in range(bolts):
        y_z = _polar(0.392, 0.796, 2 * math.pi * index / bolts)
        objs.append(kit.shade(kit.cylinder("bead_bolt", y_z, 0.026, 0.03, bolt_mat, "X", 6)))
    return objs


def trail_six():
    """The Boulderjack's factory wheel."""
    name = "trail"
    spokes = []
    for i in range(6):
        centre = 2 * math.pi * (i + 0.5) / 6
        spokes.append((centre - 0.14, 0.04, 0.04, (0.45, 0.72, 0.03, 0.03, 0)))
        spokes.append((centre + 0.14, 0.04, 0.04, (0.3, 0.735, 0.06, 0.07, 1)))
    return _truck(name, [
        *_rim(name, 34, "AlloyDark", "Rubber", 0.22), *_brake(name, "Alloy"),
        _spoked_face(name, "AlloyDark", spokes, _dish(0.14, 0.22, 1.3), 0.12, 0, 0.016, (0.5,)),
        *_hub(name, 0.14, 6, "Alloy"),
    ])


def beadlock_eight():
    name = "beadlock"
    spokes = _even_spokes(8, 0.06, 0.05, (0.31, 0.7, 0.06, 0.06, 1))
    return _truck(name, [
        *_rim(name, 34, "AlloyDark", "Rubber", 0.2), *_brake(name, "Alloy"),
        _spoked_face(name, "AlloyDark", spokes, _dish(0.12, 0.2, 1.2), 0.12, 0, 0.016, (0.5,)),
        *_bead_ring(name, "Brake", "Chrome"), *_hub(name, 0.12, 6, "Chrome"),
    ])


def rally_steel():
    """A pressed steel wheel with round holes, in the style of old expedition cars."""
    name = "steel"

    def surface(radius):
        t = (radius - 0.235) / (RIM_RADIUS - 0.235)
        return 0.12 + 0.05 * math.sin(max(0, min(1, t)) * math.pi) ** 2

    spokes = _even_spokes(10, 0.085, 0.13, (0.5, 0.67, 0.08, 0.08, 0))
    return _truck(name, [
        *_rim(name, 34, "Alloy", "Rubber", 0.16), *_brake(name, "AlloyDark"),
        _spoked_face(name, "Alloy", spokes, surface, 0.07, 0, 0.014),
        *_hub(name, 0.12, 6, "Chrome"),
    ])


def canyon_five():
    name = "canyon"
    spokes = _even_spokes(5, 0.12, 0.15, (0.33, 0.74, 0.08, 0.09, 2))
    return _truck(name, [
        *_rim(name, 34, "Bronze", "Rubber", 0.2), *_brake(name, "Alloy"),
        _spoked_face(name, "Bronze", spokes, _dish(0.06, 0.2, 1.4), 0.12, 0.02, 0.02),
        *_bead_ring(name, "AlloyDark", "Alloy"), *_hub(name, 0.06, 6, "AlloyDark"),
    ])


ROAD = {
    "wheels_solvane_stock": halo_ten,
    "wheels_mesh_fourteen": mesh_fourteen,
    "wheels_deep_dish": deep_dish,
    "wheels_monoblock": monoblock,
    "wheels_split_seven": split_seven,
}
OFFROAD = {
    "wheels_boulder_stock": trail_six,
    "wheels_beadlock_eight": beadlock_eight,
    "wheels_rally_steel": rally_steel,
    "wheels_canyon_five": canyon_five,
}


def build():
    return {asset_id: {"pivot": (0, 0, 0), "objects": make()}
            for asset_id, make in (ROAD | OFFROAD).items()}


def preview(folder):
    """Every wheel in two rows."""
    assets = build()
    for index, (asset_id, asset) in enumerate(assets.items()):
        objects = kit.finish_asset(asset_id, asset["objects"]).values()
        print(f"SIZE {asset_id}: {len(objects)} meshes, {sum(map(kit.triangles, objects))} triangles")
        road = index < len(ROAD)
        column = index if road else index - len(ROAD)
        place = (0, (2 - column) * 2.7 if road else (1.5 - column) * 3.5, 4.5 if road else 1.55)
        for obj in objects:
            obj.data.transform(Matrix.Translation(place))
    bw.studio()
    bw.shot(folder / "more_wheels.png", angle=74, height=0.8, distance=26, target=(0, 0, 2.8),
            lens=62)
