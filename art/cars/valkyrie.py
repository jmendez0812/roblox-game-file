"""Valkyrie GT (muscle_coupe_01): an original front-engine widebody cyber-muscle coupe.

A blunt, tall nose with a cyan brow and an exposed front-mount intercooler, a long vented hood
with pins, a set-back cabin with louvred rear quarter windows, bolted fender flares, glowing
side-exit exhausts ahead of the rear wheels, a ducktail and a GT wing. The paint is a weathered
brushed silver.
"""

import math

import bodywork as bw
import cyber
import kit
import shapes
from bodywork import curve

ID = "muscle_coupe_01"
SHORT = "valkyrie"
NAME = "ValkyrieGT"
LABEL = "Valkyrie GT"
FRONT_AXLE, REAR_AXLE = 5.3, -4.9
WHEEL_X = 3.05
WHEEL_DIAMETER = 2.5
ARCH = 1.42
PAINT = "#A9AEB3"
WHEEL_STYLE = "turbine"

STATIONS = [8.4, 8.25, 7.9, 7.3, 6.6, 5.9, 5.3, 4.6, 3.7, 2.6, 1.4, 0.2, -1.0, -2.2, -3.3,
            -4.2, -4.9, -5.6, -6.4, -7.1, -7.7, -8.15, -8.4]

W = {8.4: 2.85, 7.9: 3.2, 6.8: 3.48, 5.3: 3.62, 3.8: 3.3, 2.0: 3.16, 0.0: 3.16, -2.4: 3.34,
     -4.9: 3.66, -6.6: 3.5, -7.8: 3.3, -8.4: 3.1}


def scaled(table, factor):
    return curve({y: v * factor for y, v in table.items()})


LINES = {
    "floor": curve({8.4: 0.72, 7.8: 0.6, 6.8: 0.56, -6.4: 0.58, -7.6: 0.8, -8.4: 1.0}),
    "rocker": scaled(W, 0.88),
    "low": (scaled(W, 0.97), curve({8.4: 0.85, 7.0: 0.86, 0: 0.9, -6.0: 1.0, -8.4: 1.15})),
    "waist": (curve(W), curve({8.4: 1.35, 7.0: 1.45, 3.0: 1.5, 0: 1.5, -4: 1.65, -8.4: 1.85})),
    "shoulder": (scaled(W, 0.96), curve({8.4: 1.98, 7.6: 2.3, 6.4: 2.62, 5.3: 2.76, 4.0: 2.6,
                                         2.4: 2.52, 0: 2.52, -2.4: 2.66, -4.9: 2.88,
                                         -6.8: 2.82, -8.4: 2.78})),
    "top": (scaled(W, 0.84), curve({8.4: 2.06, 7.6: 2.4, 6.4: 2.72, 5.3: 2.86, 4.0: 2.7,
                                    2.4: 2.6, 0: 2.62, -2.4: 2.78, -4.9: 3.0, -6.8: 2.96,
                                    -8.4: 2.9})),
    "valley": (scaled(W, 0.6), curve({8.4: 2.05, 7.6: 2.3, 6.4: 2.45, 4.0: 2.52, 2.0: 2.58,
                                      0: 2.62, -3.0: 2.8, -5.4: 2.9, -7.4: 2.98,
                                      -8.4: 3.02})),
    "crest": (scaled(W, 0.28), curve({8.4: 2.07, 7.6: 2.34, 6.4: 2.5, 4.0: 2.6, 2.0: 2.64,
                                      0: 2.66, -3.0: 2.83, -5.4: 2.93, -7.4: 3.0,
                                      -8.4: 3.04})),
    "centre": curve({8.4: 2.08, 7.6: 2.35, 6.4: 2.52, 4.0: 2.62, 2.0: 2.66, 0: 2.67,
                     -3.0: 2.84, -5.4: 2.94, -7.4: 3.01, -8.4: 3.05}),
}

# z, front, rear, half width, half width at the rear
CANOPY = [
    (2.5, 1.7, -5.6, 2.8, 2.25),
    (3.05, 0.85, -5.0, 2.66, 2.05),
    (3.6, -0.05, -4.15, 2.42, 1.85),
    (4.0, -0.75, -3.35, 2.1, 1.62),
    (4.22, -1.25, -2.7, 1.72, 1.38),
    (4.3, -1.55, -2.3, 1.3, 1.06),
]

PIVOTS = {"FrontBumper": (0, 7.4, 1.3), "Spoiler": (0, -7.6, 3.0)}


def rig():
    def rb(p):
        return [round(p[0], 3), round(p[2], 3), round(-p[1], 3)]

    wheels = {}
    for side, label in ((-1, "Left"), (1, "Right")):
        for y, end in ((FRONT_AXLE, "Front"), (REAR_AXLE, "Rear")):
            wheels[f"{end}{label}Wheel"] = rb((side * WHEEL_X, y, WHEEL_DIAMETER / 2))
    return {"x": [-3.4, 3.4], "y": [0.95, 4.2], "z": [-8.2, 8.2],
            "attachments": {k: rb(v) for k, v in PIVOTS.items()} | wheels}


def front_volume(g=0.0):
    return kit.prism("front", [(6.6 - g, 0), (9, 0), (9, 1.85 + g), (6.9 - g, 1.85 + g)],
                     "X", -4, 4, "Trim")


def weather_paint():
    """Brushed, weathered roughness: streaks along the car and blotches."""
    mat = kit.material("Paint")
    tree = mat.node_tree
    if tree.nodes.get("weather"):
        return
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    coords = tree.nodes.new("ShaderNodeTexCoord")
    stretch = tree.nodes.new("ShaderNodeMapping")
    stretch.inputs["Scale"].default_value = (40, 1.5, 40)
    noise = tree.nodes.new("ShaderNodeTexNoise")
    noise.name = "weather"
    noise.inputs["Scale"].default_value = 3.0
    noise.inputs["Detail"].default_value = 8.0
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.22, 0.22, 0.22, 1)
    ramp.color_ramp.elements[1].color = (0.42, 0.42, 0.42, 1)
    tree.links.new(coords.outputs["Object"], stretch.inputs["Vector"])
    tree.links.new(stretch.outputs["Vector"], noise.inputs["Vector"])
    tree.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    tree.links.new(ramp.outputs["Color"], shader.inputs["Roughness"])


def build(levels=2):
    g = {k: [] for k in ("Body", "FrontBumper", "CarbonAero", "Spoiler", "EmissiveLights",
                         "Glass", "Interior", "Mechanical")}
    master = shapes.shell(STATIONS, LINES, levels)
    surface = bw.Surface(master)

    body = kit.copy(master, "body")
    cutters = shapes.arch_cutters((FRONT_AXLE, REAR_AXLE), WHEEL_X, ARCH, WHEEL_DIAMETER / 2)
    # The grille opening and the lower intake in the nose.
    cutters.append(kit.box("grille", (-2.0, 2.0), (7.75, 9), (0.95, 1.72), "Trim"))
    bw.cut(body, *cutters)
    bumper = kit.copy(body, "bumper")
    bw.cut(body, front_volume(0.02))
    bw.keep(bumper, front_volume())
    door = [(2.4, 0.95), (2.6, 2.55), (1.4, 2.62), (-2.3, 2.7), (-2.6, 1.0)]
    bw.cut(body, *bw.line(door, 0.03, "X", -4, 4, closed=True))
    hood = [(-1.7, 6.7), (1.7, 6.7), (1.85, 1.9), (-1.85, 1.9)]
    bw.cut(body, *bw.line(hood, 0.03, "Z", 2.0, 3.2, closed=True))
    trunk = [(-1.9, -5.7), (1.9, -5.7), (1.8, -8.0), (-1.8, -8.0)]
    bw.cut(body, *bw.line(trunk, 0.03, "Z", 2.4, 3.5, closed=True))
    kit.shade(body, 32, master)
    kit.shade(bumper, 32, master)
    g["Body"].append(body)
    g["FrontBumper"].append(bumper)

    # Exposed front-mount intercooler with blue silicone couplers.
    g["FrontBumper"].append(kit.box("grille_back", (-2.0, 2.0), (7.55, 7.65), (0.95, 1.72),
                                    "Trim"))
    g["FrontBumper"].append(kit.box("intercooler", (-1.85, 1.85), (7.66, 7.82), (1.0, 1.66),
                                    "Alloy"))
    for k in range(12):
        z = 1.04 + 0.05 * k
        g["FrontBumper"].append(kit.box("fin", (-1.83, 1.83), (7.82, 7.85),
                                        (z, z + 0.018), "AlloyDark"))
    for side in (-1, 1):
        g["Mechanical"].append(kit.shade(bw.tube("coupler", bw.bend(
            [(side * 1.95, 7.7, 1.33), (side * 2.25, 7.4, 1.33), (side * 2.3, 6.9, 1.5)],
            0.2, 4), 0.13, "Hose", 12), 50))
        g["FrontBumper"] += cyber.tow_hook(side * 0.9, surface.front(side * 0.9, 0.82), 0.82)

    # Cyan brow headlights with projector lenses, and lower DRL bars.
    for side in (-1, 1):
        brow = []
        for t in range(6):
            x = side * (1.35 + 1.45 * t / 5)
            z = 2.0 - 0.05 * t
            brow.append((x, surface.front(x, z) + 0.01, z))
        g["EmissiveLights"].append(cyber.strip("brow", brow, 0.07, 0.03, "Cyan"))
        housing = [(x, surface.front(x, 1.85), 1.85) for x in (side * 1.4, side * 2.7)]
        y0 = min(p[1] for p in housing)
        g["Mechanical"].append(kit.box("lamp_housing", sorted((side * 1.4, side * 2.7)),
                                       (y0 - 0.2, y0 + 0.02), (1.76, 1.93), "Trim"))
        for x in (1.75, 2.3):
            g["EmissiveLights"].append(kit.cylinder("projector", (side * x, y0 + 0.03, 1.845),
                                                    0.07, 0.04, "Headlight", "Y", 16))
        drl = [(side * x, surface.front(side * x, 0.82) + 0.02, 0.82) for x in (1.7, 2.2, 2.65)]
        g["EmissiveLights"].append(cyber.strip("drl", drl, 0.06, 0.03, "Cyan"))
        # Side-exit exhaust: an orange glowing slot in a dark surround ahead of the rear wheel.
        sx = surface.side(-3.2, 0.85)
        g["Mechanical"].append(kit.box("exhaust_surround", sorted((side * (sx - 0.1),
                                                                  side * (sx + 0.06))),
                                       (-3.55, -2.75), (0.66, 1.02), "AlloyDark", 0.03, 1))
        g["EmissiveLights"].append(kit.box("exhaust_glow", sorted((side * (sx + 0.06),
                                                                  side * (sx + 0.08))),
                                           (-3.45, -2.85), (0.74, 0.94), "ExhaustGlow"))
    tail = [(x, surface.rear(x, 2.55) - 0.02, 2.55) for x in
            [-2.9 + 5.8 * k / 12 for k in range(13)]]
    g["EmissiveLights"].append(cyber.strip("tail", tail, 0.12, 0.03, "Taillight"))

    # Bolted flares around every arch.
    for side in (-1, 1):
        for axle in (FRONT_AXLE, REAR_AXLE):
            # A smooth lip at one width: the widest point of the body round the arch, so the
            # flare stands proud everywhere and its buried inner edge meets the panel.
            angles = [math.radians(-8 + 196 * k / 24) for k in range(25)]
            r0 = ARCH + 0.02
            hub = WHEEL_DIAMETER / 2
            x0 = max(surface.side(axle + math.cos(a) * r0, max(hub + math.sin(a) * r0, 0.75))
                     for a in angles) + 0.02
            rings, bolts = [], []
            for a in angles:
                c, s_ = math.cos(a), math.sin(a)
                section = [(-0.3, r0), (0.12, r0), (0.06, r0 + 0.34), (-0.3, r0 + 0.34)]
                rings.append([(side * (x0 + dx), axle + c * r, hub + s_ * r) for dx, r in section])
            for k in range(1, 24, 3):
                a = angles[k]
                r = r0 + 0.2
                bolts.append(((side * (x0 + 0.1), axle + math.cos(a) * r,
                               hub + math.sin(a) * r), (side, 0, 0)))
            flare = kit.loft("flare", rings, "Paint")
            g["Body"].append(kit.shade(flare, 40))
            g["Mechanical"] += cyber.bolt_ring("bolt", bolts, 0.045)

    # Glass, painted roof, pillars and louvred rear quarters.
    cabin = shapes.canopy(CANOPY, levels)
    g["Glass"].append(cabin)
    glass = bw.Surface(cabin)
    roof = bw.inset(cabin, -0.025, "Paint")
    bw.keep(roof, kit.box("roof", (-2.2, 2.2), (-3.7, -0.35), (3.78, 5), "Trim"))
    g["Body"].append(kit.shade(roof, 40))
    for side in (-1, 1):
        a_pillar = [(side * wd * 0.9, f - 0.38, z + 0.01) for z, f, _, wd, _ in CANOPY[:5]]
        g["Body"].append(kit.shade(cyber.strip("apillar", a_pillar, 0.12, 0.04, "Paint"), 40))
        c_pillar = [(side * (t * 0.93), r + 0.35, z + 0.01)
                    for z, _, r, _, t in CANOPY[:5]]
        g["Body"].append(kit.shade(cyber.strip("cpillar", c_pillar, 0.3, 0.04, "Paint"), 40))
        for k in range(5):
            y = -3.0 - 0.3 * k
            slat = [(side * (glass.side(y, z) + 0.03), y, z) for z in (2.7, 3.0, 3.3 - 0.06 * k)]
            g["Mechanical"].append(cyber.strip("quarter_louvre", slat, 0.1, 0.05, "Trim"))

    # Hood: power-bulge vent with louvres, side vents, pins, braided lines into the fenders.
    hz = surface.top(0, 4.2)
    g["CarbonAero"].append(kit.round_edges(kit.box("bulge", (-0.9, 0.9), (2.6, 5.6),
                                                   (hz - 0.1, hz + 0.16), "Carbon"), 0.06, 1))
    g["Mechanical"] += cyber.louvres(-0.75, 0.75, 3.6, 5.4, lambda x, y: hz + 0.17, 8)
    for side in (-1, 1):
        x0, x1 = sorted((side * 1.15, side * 1.75))
        g["Mechanical"] += cyber.louvres(x0, x1, 4.4, 5.9, lambda x, y: surface.top(x, y), 6)
        for y in (6.4, 2.2):
            z = surface.top(side * 1.55, y)
            g["Mechanical"].append(kit.cylinder("hood_pin", (side * 1.55, y, z + 0.02), 0.07,
                                                0.06, "Chrome", "Z", 12))
        line = [(side * 1.45, 4.8, surface.top(side * 1.45, 4.8) + 0.05),
                (side * 2.0, 4.2, surface.top(side * 2.0, 4.2) + 0.08),
                (side * 2.6, 3.5, surface.top(side * 2.6, 3.5) + 0.06),
                (side * (surface.side(3.0, 2.2) + 0.05), 3.0, 2.2)]
        g["Mechanical"] += cyber.braided_line("line", line)
        line2 = [(side * 1.3, 5.2, surface.top(side * 1.3, 5.2) + 0.05),
                 (side * 1.95, 5.5, surface.top(side * 1.95, 5.5) + 0.09),
                 (side * 2.75, 4.6, surface.top(side * 2.75, 4.6) + 0.04)]
        g["Mechanical"] += cyber.braided_line("line2", line2, 0.035)

    # Carbon: splitter on support rods, side skirts, diffuser, ducktail lip.
    g["FrontBumper"].append(kit.round_edges(kit.prism(
        "splitter", [(-3.1, 7.3), (3.1, 7.3), (3.0, 8.55), (2.4, 8.75), (-2.4, 8.75),
                     (-3.0, 8.55)], "Z", 0.45, 0.55, "Carbon"), 0.03, 1))
    cx = surface.side(7.6, 1.1)
    for side in (-1, 1):
        for x in (0.9, 2.2):
            g["FrontBumper"].append(kit.shade(bw.tube("rod", [
                (side * x, 8.5, 0.55), (side * x, surface.front(side * x, 1.95) - 0.1, 1.95)],
                0.025, "AlloyDark", 6), 60))
        g["CarbonAero"].append(kit.round_edges(kit.prism(
            "skirt", [(3.4, 0.45), (-3.4, 0.45), (-3.4, 0.64), (3.4, 0.68)], "X",
            *sorted((side * 2.85, side * 3.3)), "Carbon"), 0.03, 1))
        g["FrontBumper"].append(kit.round_edges(kit.prism(
            "canard", [(7.15, 1.02), (8.0, 1.16), (8.0, 1.21), (7.15, 1.08)], "X",
            *sorted((side * (cx - 0.1), side * (cx + 0.22))), "Carbon"), 0.015, 1))
    g["CarbonAero"].append(kit.prism("diffuser", [(-6.3, 0.62), (-8.6, 0.95), (-8.6, 1.12),
                                                  (-6.3, 0.74)], "X", -2.9, 2.9, "Carbon"))
    for x in (-1.8, -0.6, 0.6, 1.8):
        g["CarbonAero"].append(kit.prism("fin", [(-6.6, 0.68), (-8.6, 1.0), (-8.6, 0.64),
                                                 (-6.6, 0.62)], "X", x - 0.03, x + 0.03,
                                         "Carbon"))
    tz = surface.top(0, -8.1)
    g["CarbonAero"].append(kit.prism("ducktail", [(-7.6, tz - 0.05), (-8.45, tz + 0.02),
                                                  (-8.45, tz + 0.2), (-7.9, tz + 0.05)],
                                     "X", -2.6, 2.6, "Carbon"))

    # GT wing on two uprights from the trunk.
    px, py, pz = PIVOTS["Spoiler"]
    foil = [(-7.1, 4.05), (-8.3, 4.12), (-8.3, 4.2), (-7.2, 4.18)]
    g["Spoiler"].append(kit.round_edges(kit.prism("wing", foil, "X", -3.0, 3.0, "Carbon"),
                                        0.02, 1))
    g["Spoiler"].append(kit.prism("gurney", [(-8.3, 4.2), (-8.34, 4.2), (-8.34, 4.32),
                                             (-8.3, 4.32)], "X", -3.0, 3.0, "Carbon"))
    for side in (-1, 1):
        g["Spoiler"].append(kit.prism("endplate", [(-6.9, 3.85), (-8.45, 3.8), (-8.45, 4.5),
                                                   (-7.1, 4.4)], "X",
                                      *sorted((side * 3.0, side * 3.06)), "Carbon"))
        g["Spoiler"].append(kit.prism("upright", [(-7.4, pz - 0.1), (-7.9, pz - 0.1),
                                                  (-7.85, 4.08), (-7.5, 4.08)], "X",
                                      *sorted((side * 1.25, side * 1.35)), "AlloyDark"))

    g["Interior"] += cyber.interior(-1.75, 0.95, 0.9, 2.15, 0.2, 0.75)
    return g, master


def stock_matrices():
    return [cyber.wheel_matrix(side, y, WHEEL_X, WHEEL_DIAMETER)
            for side in (-1, 1) for y in (FRONT_AXLE, REAR_AXLE)]
