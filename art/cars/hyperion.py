"""Hyperion Zero (hypercar_01): an original mid-engine cyber hypercar.

A low wedge: the nose sits just above the splitter, the hood falls between two fender blades,
a teardrop canopy runs into a louvred engine cover and big rear haunches. Cyan LED fangs and
bumper bars, amber A-pillar and skirt accents, a roof scoop, a hood sensor pod and braided lines
over the fenders.
"""

import math

from mathutils import Matrix

import bodywork as bw
import cyber
import kit
import shapes
from bodywork import curve

ID = "hypercar_01"
SHORT = "hyperion"
NAME = "HyperionZero"
FRONT_AXLE, REAR_AXLE = 5.0, -4.9
WHEEL_X = 2.95
WHEEL_DIAMETER = 2.5
ARCH = 1.4
PAINT = "#B9BEC4"

STATIONS = [8.2, 8.0, 7.6, 7.0, 6.3, 5.6, 5.0, 4.3, 3.4, 2.4, 1.2, 0.0, -1.2, -2.4, -3.4,
            -4.2, -4.9, -5.6, -6.4, -7.1, -7.7, -8.1, -8.3]

W = {8.2: 2.3, 7.6: 3.0, 6.6: 3.38, 5.0: 3.52, 3.6: 3.3, 1.5: 3.02, 0.0: 3.06, -2.0: 3.36,
     -4.9: 3.66, -6.6: 3.52, -7.7: 3.22, -8.3: 2.85}


def scaled(table, factor, add=0.0):
    return curve({y: v * factor + add for y, v in table.items()})


LINES = {
    "floor": curve({8.2: 0.78, 7.6: 0.6, 6.6: 0.55, -6.0: 0.56, -7.4: 0.82, -8.3: 1.05}),
    "rocker": scaled(W, 0.86),
    "low": (scaled(W, 0.97), curve({8.2: 0.9, 7.0: 0.85, 0: 0.86, -6.0: 1.0, -8.3: 1.25})),
    "waist": (curve(W), curve({8.2: 1.15, 7.0: 1.2, 3.0: 1.3, 0: 1.25, -4: 1.55, -8.3: 1.75})),
    "shoulder": (scaled(W, 0.97), curve({8.2: 1.34, 7.4: 1.75, 6.0: 2.5, 5.0: 2.72,
                                         3.6: 2.45, 2.2: 2.08, 1.0: 1.95, -1.5: 2.18,
                                         -3.6: 2.75, -4.9: 2.92, -6.8: 2.72, -8.3: 2.48})),
    "top": (scaled(W, 0.8), curve({8.2: 1.42, 7.4: 1.86, 6.0: 2.62, 5.0: 2.84,
                                    3.6: 2.58, 2.2: 2.2, 1.0: 2.1, -1.5: 2.36, -3.6: 2.9,
                                    -4.9: 3.04, -6.8: 2.86, -8.3: 2.64})),
    "valley": (scaled(W, 0.55), curve({8.2: 1.36, 7.4: 1.58, 6.0: 1.86, 4.0: 2.0, 2.4: 2.12,
                                       0: 2.3, -2.4: 2.55, -4.2: 2.68, -6.4: 2.72,
                                       -8.3: 2.56})),
    "crest": (scaled(W, 0.3), curve({8.2: 1.38, 7.4: 1.62, 6.0: 1.92, 4.0: 2.06, 2.4: 2.16,
                                     0: 2.34, -2.4: 2.6, -4.2: 2.73, -6.4: 2.76, -8.3: 2.6})),
    "centre": curve({8.2: 1.39, 7.4: 1.63, 6.0: 1.93, 4.0: 2.07, 2.4: 2.17, 0: 2.35,
                     -2.4: 2.61, -4.2: 2.74, -6.4: 2.77, -8.3: 2.61}),
}

# z, front, rear, half width, half width at the rear
CANOPY = [
    (2.05, 3.1, -4.6, 2.45, 1.7),
    (2.55, 2.2, -4.1, 2.38, 1.6),
    (3.05, 1.25, -3.3, 2.18, 1.45),
    (3.45, 0.5, -2.4, 1.9, 1.3),
    (3.72, -0.05, -1.6, 1.55, 1.12),
    (3.82, -0.35, -1.1, 1.15, 0.9),
]

# Mounting points (Blender axes) of the customizable parts.
PIVOTS = {"FrontBumper": (0, 7.2, 1.2), "Spoiler": (0, -7.4, 2.75)}


def rig():
    """Root box and attachments in Roblox axes, for scripts/models/VehicleRigs.luau."""
    def rb(p):
        return [round(p[0], 3), round(p[2], 3), round(-p[1], 3)]

    wheels = {}
    for side, label in ((-1, "Left"), (1, "Right")):
        for y, end in ((FRONT_AXLE, "Front"), (REAR_AXLE, "Rear")):
            wheels[f"{end}{label}Wheel"] = rb((side * WHEEL_X, y, WHEEL_DIAMETER / 2))
    return {"x": [-3.3, 3.3], "y": [0.9, 3.7], "z": [-8.0, 8.0],
            "attachments": {k: rb(v) for k, v in PIVOTS.items()} | wheels}


def front_volume(g=0.0):
    return kit.prism("front", [(6.0 - g, 0), (9, 0), (9, 1.7 + g), (6.4 - g, 1.7 + g)],
                     "X", -4, 4, "Trim")


def build(levels=2):
    """{group: [objects]} in the names of the export, plus the master surface for baking."""
    g = {k: [] for k in ("Body", "FrontBumper", "CarbonAero", "Spoiler", "EmissiveLights",
                         "Glass", "Interior", "Mechanical")}
    master = shapes.shell(STATIONS, LINES, levels)
    surface = bw.Surface(master)

    # Side intakes: a deep scoop in front of each rear wheel.
    body = kit.copy(master, "body")
    cutters = shapes.arch_cutters((FRONT_AXLE, REAR_AXLE), WHEEL_X, ARCH, WHEEL_DIAMETER / 2)
    intake = [(-1.0, 0.95), (-3.2, 1.0), (-3.3, 2.15), (-2.6, 2.2), (-0.6, 1.5)]
    for side in (-1, 1):
        cutters.append(kit.prism("intake", intake, "X", *sorted((side * 2.75, side * 4)),
                                 "Trim"))
    bw.cut(body, *cutters)
    bumper = kit.copy(body, "bumper")
    bw.cut(body, front_volume(0.02))
    bw.keep(bumper, front_volume())
    # Panel gaps: doors, the front hood and the engine cover.
    door = [(2.6, 0.95), (2.75, 1.95), (1.4, 2.05), (-1.6, 2.15), (-1.9, 1.0)]
    bw.cut(body, *bw.line(door, 0.03, "X", -4, 4, closed=True))
    hood = [(-1.25, 6.0), (1.25, 6.0), (1.6, 3.4), (-1.6, 3.4)]
    bw.cut(body, *bw.line(hood, 0.03, "Z", 1.5, 3, closed=True))
    deck = [(-1.3, -4.6), (1.3, -4.6), (1.2, -7.4), (-1.2, -7.4)]
    bw.cut(body, *bw.line(deck, 0.03, "Z", 2.2, 3.4, closed=True))
    kit.shade(body, 32, master)
    kit.shade(bumper, 32, master)
    g["Body"].append(body)
    g["FrontBumper"].append(bumper)

    # Intake floors and back walls, dark, so the scoops read as deep.
    for side in (-1, 1):
        g["Mechanical"].append(kit.prism("intake_back", intake, "X",
                                         *sorted((side * 2.6, side * 2.75)), "Trim"))

    # Canopy, painted roof and amber A-pillars.
    cabin = shapes.canopy(CANOPY, levels)
    g["Glass"].append(cabin)
    roof = bw.inset(cabin, -0.025, "Paint")
    bw.keep(roof, kit.box("roof", (-1.2, 1.2), (-2.6, 0.15), (3.55, 5), "Trim"))
    kit.shade(roof, 40)
    g["Body"].append(roof)
    for side in (-1, 1):
        pillar = [(side * wd * 0.91, f - 0.4, z + 0.01) for z, f, _, wd, _ in CANOPY[:5]]
        g["EmissiveLights"].append(cyber.strip("apillar", pillar, 0.05, 0.03, "Amber"))
    # Roof scoop and hood sensor pod.
    scoop = [(-0.35, 0), (0.35, 0), (0.28, 0.32), (-0.28, 0.32)]
    g["CarbonAero"].append(kit.round_edges(kit.prism(
        "scoop", [(x, z + 3.78) for x, z in scoop], "Y", -1.6, -0.2, "Carbon"), 0.04, 1))
    g["Mechanical"].append(kit.box("scoop_mouth", (-0.27, 0.27), (-0.23, -0.18), (3.82, 4.06),
                                   "Trim"))
    hood_z = surface.top(0, 4.4)
    g["Mechanical"].append(kit.box("sensor_pod", (-0.32, 0.32), (4.0, 4.8),
                                   (hood_z - 0.05, hood_z + 0.24), "Trim", 0.05, 1))
    g["EmissiveLights"].append(kit.cylinder("sensor_lens", (0, 4.82, hood_z + 0.1), 0.09,
                                            0.06, "Cyan", "Y", 16))
    # Hood vents behind the front wheels.
    for side in (-1, 1):
        x0, x1 = sorted((side * 1.7, side * 2.5))
        g["Mechanical"] += cyber.louvres(x0, x1, 3.6, 4.6, lambda x, y: surface.top(x, y), 5)

    # Cyan LED fangs: a strip up each headlamp, and bars low in the bumper.
    for side in (-1, 1):
        fang = []
        for t in range(7):
            y = 7.05 + 0.85 * t / 6
            x = side * (2.75 - 1.3 * t / 6)
            fang.append((x, y, surface.top(x, y) + 0.005))
        g["EmissiveLights"].append(cyber.strip("fang", fang, 0.07, 0.03, "Cyan"))
        lamp = kit.box("lamp", sorted((side * 1.7, side * 2.55)), (7.0, 7.55), (1.35, 1.6),
                       "Headlight", 0.04, 1)
        g["EmissiveLights"].append(lamp)
        bar = [(side * x, surface.front(side * x, 1.05) + 0.02, 1.05)
               for x in (0.8, 1.4, 2.0, 2.4)]
        g["EmissiveLights"].append(cyber.strip("bar", bar, 0.06, 0.03, "Cyan"))
        g["FrontBumper"] += cyber.tow_hook(side * 0.55, surface.front(side * 0.55, 0.85),
                                           0.85)
        # Amber side marker on the skirt.
        g["EmissiveLights"].append(kit.box("marker", sorted((side * 3.15, side * 3.22)),
                                           (1.6, 2.1), (0.72, 0.8), "Amber"))
        # Tail light blade across the back.
    tail = [(x, surface.rear(x, 2.35) - 0.02, 2.35) for x in
            [-2.8 + 5.6 * k / 10 for k in range(11)]]
    g["EmissiveLights"].append(cyber.strip("tail", tail, 0.08, 0.03, "Taillight"))

    cx = surface.side(7.4, 1.05)
    # Carbon aero: splitter, skirts, diffuser, canards.
    g["FrontBumper"].append(kit.round_edges(kit.prism(
        "splitter", [(-3.0, 7.0), (3.0, 7.0), (2.9, 8.3), (2.2, 8.45), (-2.2, 8.45),
                     (-2.9, 8.3)], "Z", 0.42, 0.52, "Carbon"), 0.03, 1))
    for side in (-1, 1):
        g["CarbonAero"].append(kit.round_edges(kit.prism(
            "skirt", [(3.3, 0.42), (-3.4, 0.42), (-3.4, 0.6), (3.3, 0.66)], "X",
            *sorted((side * 2.75, side * 3.2)), "Carbon"), 0.03, 1))
        g["FrontBumper"].append(kit.round_edges(kit.prism(
            "canard", [(7.0, 0.98), (7.85, 1.1), (7.85, 1.15), (7.0, 1.04)], "X",
            *sorted((side * (cx - 0.1), side * (cx + 0.22))), "Carbon"), 0.015, 1))
    diffuser = kit.prism("diffuser", [(-6.0, 0.6), (-8.5, 0.95), (-8.5, 1.15), (-6.0, 0.72)],
                         "X", -2.9, 2.9, "Carbon")
    g["CarbonAero"].append(diffuser)
    for x in (-2.0, -1.0, 0.0, 1.0, 2.0):
        g["CarbonAero"].append(kit.prism("fin", [(-6.4, 0.66), (-8.5, 0.98), (-8.5, 0.62),
                                                 (-6.4, 0.6)], "X", x - 0.03, x + 0.03,
                                         "Carbon"))

    # Twin-element GT wing on swan-neck uprights.
    px, py, pz = PIVOTS["Spoiler"]
    for chord_y, z, chord in ((-7.35, 3.55, 1.1), (-6.8, 3.86, 0.6)):
        foil = [(chord_y + chord / 2, z), (chord_y - chord / 2, z + 0.06),
                (chord_y - chord / 2, z + 0.13), (chord_y + chord / 2 - 0.1, z + 0.12)]
        g["Spoiler"].append(kit.round_edges(kit.prism("wing", foil, "X", -2.95, 2.95, "Carbon"),
                                            0.02, 1))
    for side in (-1, 1):
        g["Spoiler"].append(kit.prism("endplate", [(-6.3, 3.35), (-8.05, 3.3), (-8.05, 4.15),
                                                   (-6.6, 4.1)], "X",
                                      *sorted((side * 2.95, side * 3.01)), "Carbon"))
        g["Spoiler"].append(kit.prism("upright", [(-7.0, pz), (-7.45, pz), (-7.4, 3.6),
                                                  (-7.1, 3.6)], "X",
                                      *sorted((side * 1.1, side * 1.2)), "AlloyDark"))

    # Engine cover louvres and exposed braided lines over fenders and into the rear intakes.
    g["Mechanical"] += cyber.louvres(-1.0, 1.0, -7.1, -4.9, lambda x, y: surface.top(x, y), 9)
    for side in (-1, 1):
        a = [(side * 1.9, 4.3, surface.top(side * 1.9, 4.3) + 0.05),
             (side * 2.45, 3.6, surface.top(side * 2.45, 3.6) + 0.06),
             (side * 2.85, 3.0, surface.top(side * 2.85, 3.0) + 0.05),
             (side * (surface.side(2.6, 1.9) + 0.06), 2.6, 1.9)]
        g["Mechanical"] += cyber.braided_line("line_front", a)
        b = [(side * 2.95, -1.2, 2.0), (side * 3.0, -2.4, 2.25),
             (side * 2.6, -3.3, surface.top(side * 2.6, -3.3) + 0.06),
             (side * 1.9, -4.0, surface.top(side * 1.9, -4.0) + 0.06)]
        g["Mechanical"] += cyber.braided_line("line_rear", b, 0.04)

    g["Interior"] += cyber.interior(-1.15, 0.85, 1.6, 2.0, 0.9, 0.7)
    return g, master


def stock_matrices():
    return [cyber.wheel_matrix(side, y, WHEEL_X, WHEEL_DIAMETER)
            for side in (-1, 1) for y in (FRONT_AXLE, REAR_AXLE)]


WHEEL_STYLE = "aero"
LABEL = "Hyperion Zero"
