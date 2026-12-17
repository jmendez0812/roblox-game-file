"""Body building shared by the cyber cars: a smooth shell from cross sections, a canopy from
rings, and cutting helpers. Each car module supplies its own numbers."""

import bodywork as bw
import kit

# Index of each point in a half cross section, from the bottom centre to the top centre.
FLOOR, SILL, ROCKER, LOW, WAIST, SHOULDER, TOP, VALLEY, CREST, CENTRE = range(10)


def half_section(y, lines):
    """`lines` maps a name to (half width curve, height curve)."""
    def get(name):
        width, height = lines[name]
        return width(y), height(y)

    floor = lines["floor"](y)
    rocker_w = lines["rocker"](y)
    points = [(0, floor), (rocker_w * 0.6, floor), (rocker_w, floor + 0.1)]
    for name in ("low", "waist", "shoulder", "top", "valley", "crest"):
        points.append(get(name))
    points.append((0, lines["centre"](y)))
    return [(round(x, 3), y, round(z, 3)) for x, z in points]


def shell(stations, lines, levels=2, creases=None):
    halves = [half_section(y, lines) for y in stations]
    return bw.shell("master", halves, creases or {SHOULDER: 0.55, LOW: 0.3, TOP: 0.2},
                    bulge=0.05, levels=levels)


def canopy(rings, levels=2, mat="Window"):
    """A cabin from horizontal rings: (z, front y, rear y, half width, half width at the rear,
    centre x offset of nothing). Closed at the top with a smaller ring."""
    loops = []
    for z, front, rear, width, tail in rings:
        long = front - rear
        half = [(0, front), (width * 0.55, front - 0.08), (width * 0.9, front - 0.42),
                (width, front - long * 0.24), (width * 0.99, front - long * 0.48),
                (width + (tail - width) * 0.45, front - long * 0.7),
                (width + (tail - width) * 0.9, front - long * 0.9), (tail * 0.62, rear + 0.08),
                (0, rear)]
        loops.append([(x, y, z) for x, y in half + [(-x, y) for x, y in half[-2:0:-1]]])
    top_z = rings[-1][0] + 0.04
    mid = (rings[-1][1] + rings[-1][2]) / 2
    loops.append([(x * 0.5, mid + (y - mid) * 0.5, top_z) for x, y, _ in loops[-1]])
    return kit.subdivide(kit.loft("cabin", loops, mat), levels)


def arch_cutters(axles, x, radius, height):
    # Only the outer part of the body is cut, so the hood between the fenders stays whole.
    return [kit.cylinder("arch", (side * (x + 0.5), y, height), radius, 2.0, "Trim", sides=64)
            for side in (-1, 1) for y in axles]
