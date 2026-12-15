"""Stage 3 — Exhaust, Induction & Dyno / Performance wing.

  * Chassis dynamometer bay in line with the wing's exterior bay door: a
    diamond-plate platform (1 stud high) with a drive-up ramp toward the door,
    a recessed roller well with twin chrome rollers + bearing blocks, yellow
    edge strips and wheel guides. A car drives straight in through the door.
  * Dyno control console beside the platform, a cooling fan in front of the
    car's nose and a ceiling exhaust-extraction reel beside the tailpipe.
  * Wall pegboards: headers / exhaust pipes / mufflers, turbo + intake kits.
  * Rolling tool chests and a workbench.
"""

from __future__ import annotations

from functools import lru_cache

from ..propkit import PB, casters, side_profile, wall_board
from . import s3_common as C
from .s3_paint import _ceiling_z
from .s3_site import Site3

DYNO_W = 10.0             # platform width (x); car track 6.5 fits with margin
DYNO_DECK = (-8.0, 10.0)  # platform y range (local); door end at -y
DYNO_RAMP = 5.0           # ramp run in front of the platform
DYNO_H = 1.0
WELL = (-4.5, -4.5, 4.5, -1.5)   # roller well x0, y0, x1, y1 (rear wheels of a car heading +y)
ROLL_A = 0.4              # roller apothem


@lru_cache(maxsize=None)
def dyno_bay():
    pb = PB("DynoBay", "dyno", note="chassis dyno, car drives on from the -Y (door) end")
    Dk, Rp, Wl, Ro, Bb, Ys = (pb.piece("Deck", "M_Grate"), pb.piece("Ramp", "M_Grate", "Hull"),
                              pb.piece("Well", "M_Steel_Dark"), pb.piece("Rollers", "M_Chrome", "Hull"),
                              pb.piece("Bearings", "M_Steel_Blue"), pb.piece("Strips", "M_Paint_Yellow", "None"))
    hw = DYNO_W / 2
    ya, yb = DYNO_DECK
    wx0, wy0, wx1, wy1 = WELL
    # deck around the well (rect minus rect)
    pb.box(Dk, -hw, ya, 0.0, hw, wy0, DYNO_H)
    pb.box(Dk, -hw, wy1, 0.0, hw, yb, DYNO_H)
    pb.box(Dk, -hw, wy0, 0.0, wx0, wy1, DYNO_H)
    pb.box(Dk, wx1, wy0, 0.0, hw, wy1, DYNO_H)
    pb.add(Rp, side_profile([(ya - DYNO_RAMP, 0.0), (ya, 0.0), (ya, DYNO_H)], -hw, hw))
    # well floor + twin rollers on bearing blocks
    pb.box(Wl, wx0, wy0, 0.0, wx1, wy1, 0.2)
    cy = (wy0 + wy1) / 2
    for dy in (-0.55, 0.55):
        pb.cyl(Ro, (0.0, cy + dy, 0.2 + ROLL_A + 0.1), ROLL_A, (wx1 - wx0) - 0.6, "x")
        for sx in (-1, 1):
            a, b = sorted((sx * ((wx1 - wx0) / 2 - 0.3), sx * (wx1 - wx0) / 2))
            pb.box(Bb, a, cy + dy - 0.3, 0.2, b, cy + dy + 0.3, 1.0)
    # yellow edge strips on the deck + wheel guides along the track
    for sx in (-1, 1):
        a, b = sorted((sx * hw, sx * (hw - 0.4)))
        pb.box(Ys, a, ya, DYNO_H, b, wy0, DYNO_H + 0.02)
        pb.box(Ys, a, wy1, DYNO_H, b, yb, DYNO_H + 0.02)
    pb.box(Ys, -hw + 0.4, yb - 0.4, DYNO_H, hw - 0.4, yb, DYNO_H + 0.02)
    return pb.build()


@lru_cache(maxsize=None)
def dyno_console():
    """Operator desk: pedestal cabinet, angled desk, two monitors + a tower light."""
    pb = PB("DynoConsole", "console")
    B, D, S, L = pb.piece("Body", "M_Plastic_Dark"), pb.piece("Desk", "M_Steel_Dark"), \
        pb.piece("Screens", "M_Screen_Emissive", "None"), pb.piece("Beacon", "M_Light_Red", "None")
    pb.box(B, -2.0, -0.6, 0.0, 2.0, 1.0, 2.6)
    pb.add(D, side_profile([(-1.2, 2.6), (1.0, 2.6), (1.0, 3.2), (-1.2, 2.8)], -2.2, 2.2))
    for sx in (-1, 1):
        a, b = sorted((sx * 0.1, sx * 1.9))
        pb.box(B, sx * 1.0 - 0.15, 0.5, 3.2, sx * 1.0 + 0.15, 0.8, 3.8)            # monitor stems
        pb.box(B, a, 0.3, 3.8, b, 0.6, 5.0)                                         # monitors
        pb.box(S, a + 0.1, 0.2, 3.9, b - 0.1, 0.3, 4.9)
    pb.box(B, 1.7, 0.6, 3.2, 1.9, 0.8, 5.6)                                         # beacon pole
    pb.cyl(L, (1.8, 0.7, 5.85), 0.25, 0.5, "z", n=8)
    return pb.build()


@lru_cache(maxsize=None)
def dyno_fan():
    """Cooling fan on a rolling stand; front (-Y) blows at the car."""
    pb = PB("DynoFan", "fan")
    Cs, F, H, G = pb.piece("Casters", "M_Steel_Dark"), pb.piece("Frame", "M_Steel_Dark"), \
        pb.piece("Housing", "M_Steel_Galvanized"), pb.piece("Grille", "M_Plastic_Dark", "None")
    casters(pb, Cs, -2.0, -1.0, 2.0, 1.0)
    pb.box(F, -2.0, -1.0, 0.4, 2.0, 1.0, 0.7)
    for sx in (-1, 1):
        a, b = sorted((sx * 2.0, sx * 2.3))
        pb.box(F, a, -0.2, 0.4, b, 0.2, 4.0)
    pb.box(H, -2.0, -0.6, 0.7, 2.0, 0.6, 4.7)
    pb.cyl(G, (0.0, -0.7, 2.7), 1.7, 0.2, "y", n=12)
    pb.box(G, -0.4, -0.85, 2.3, 0.4, -0.8, 3.1)
    return pb.build()


@lru_cache(maxsize=None)
def extraction_drop(ceiling: float):
    """Exhaust extraction reel hung from the ceiling: duct, reel, hose and nozzle."""
    pb = PB(f"ExtractionDrop{int(round(ceiling))}", "duct", note="ceiling-hung, hose ends at z 3")
    D, R, Hs, N = pb.piece("Duct", "M_Steel_Galvanized"), pb.piece("Reel", "M_Steel_Red", "None"), \
        pb.piece("Hose", "M_Plastic_Dark", "None"), pb.piece("Nozzle", "M_Steel_Dark", "None")
    pb.box(D, -0.6, -0.6, 10.0, 0.6, 0.6, ceiling)
    pb.cyl(R, (0.0, 0.0, 9.0), 1.0, 1.6, "x")
    pb.box(Hs, -0.3, -0.3, 3.6, 0.3, 0.3, 8.0)
    pb.box(N, -0.5, -0.5, 3.0, 0.5, 0.5, 3.6)
    return pb.build()


def _pegboard(name: str, items: str):
    pb = PB(name, "display")
    Bd, Tr, L = pb.piece("Board", "M_Pegboard"), pb.piece("Trim", "M_Steel_Dark"), \
        pb.piece("LED", "M_Light_Emissive", "None")
    yf = wall_board(pb, 10.0, 2.5, 10.5, board=Bd, trim=Tr, led=L)
    if items == "exhaust":
        Ti, Ch, Bk = pb.piece("Titanium", "M_Metal_Titanium", "None"), pb.piece("Chrome", "M_Chrome", "None"), \
            pb.piece("Black", "M_Paint_Black", "None")
        for k in range(4):                                   # header manifolds: 4 runners into a collector
            x = -4.0 + 0.45 * k
            pb.box(Ti, x, yf - 0.4, 6.4, x + 0.3, yf, 9.6)
        pb.box(Ti, -4.1, yf - 0.5, 5.4, -2.3, yf, 6.4)
        pb.cyl(Ti, (-3.2, yf - 0.4, 4.4), 0.4, 2.0, "z", n=8)
        for k, z in enumerate((4.0, 6.0, 8.0)):              # straight pipes
            pb.cyl(Ch, (0.4, yf - 0.35, z + 0.6), 0.35, 3.6, "x", n=8)
        pb.box(Bk, 2.8, yf - 0.9, 7.0, 4.3, yf, 9.8)         # mufflers
        pb.box(Ch, 2.8, yf - 0.9, 3.4, 4.3, yf, 6.4)
        pb.cyl(Bk, (3.55, yf - 0.45, 3.0), 0.3, 0.8, "z", n=8)
    else:
        Al, Rd, Bl, Ch = pb.piece("Alloy", "M_Aluminium_Cast", "None"), pb.piece("Red", "M_Steel_Red", "None"), \
            pb.piece("Blue", "M_Steel_Blue", "None"), pb.piece("Chrome", "M_Chrome", "None")
        for k, x in enumerate((-3.5, -0.5, 2.5)):            # turbochargers: snail housing + compressor
            pb.cyl(Al, (x, yf - 0.6, 8.0), 0.9, 1.2, "y", n=12)
            pb.cyl((Rd, Bl, Rd)[k], (x + 1.4, yf - 0.6, 8.3), 0.5, 1.0, "x", n=8)
        for k, x in enumerate((-3.5, -0.5)):                 # intake pipes + cone filters
            pb.box(Ch, x, yf - 0.6, 4.0, x + 2.0, yf, 4.6)
            pb.cyl((Rd, Bl)[k], (x + 2.5, yf - 0.4, 4.3), 0.4, 1.0, "x", n=8)
        pb.box(Al, 2.7, yf - 0.8, 3.4, 4.5, yf, 5.6)          # intercooler core
        pb.box(Ch, 3.0, yf - 0.4, 5.6, 3.4, yf, 6.2)
    return pb.build()


@lru_cache(maxsize=None)
def exhaust_board():
    return _pegboard("ExhaustBoard", "exhaust")


@lru_cache(maxsize=None)
def turbo_board():
    return _pegboard("TurboBoard", "turbo")


def build(site: Site3) -> None:
    room = "Exhaust"
    dynos = site.place_in_line(dyno_bay(), room, "bay_door", pad=1.5)
    for dy in dynos:
        # car nose points to local +Y; fan in front of it, console beside the driver's door
        from ..plan import placed_aabb
        (x0, y0, _), (x1, y1, _) = placed_aabb(dyno_bay(), dy)
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        import math
        a = math.radians(dy.yaw)
        fwd = (-math.sin(a), math.cos(a))                     # local +Y in world
        side = (math.cos(a), math.sin(a))                     # local +X in world
        half_len = abs(fwd[0]) * (x1 - x0) / 2 + abs(fwd[1]) * (y1 - y0) / 2
        from ..propkit import yaw_for_front
        site.place_near(dyno_fan(), room, (cx + fwd[0] * (half_len + 2.5), cy + fwd[1] * (half_len + 2.5)),
                        (yaw_for_front(-fwd[0], -fwd[1]),), radius=6.0, pad=0.5)
        dpx, dpy = dy.position[0], dy.position[1]
        con_t = (dpx + side[0] * (DYNO_W / 2 + 4.0) + fwd[0] * 2.0, dpy + side[1] * (DYNO_W / 2 + 4.0) + fwd[1] * 2.0)
        site.place_near(dyno_console(), room, con_t, (yaw_for_front(-side[0], -side[1]),), radius=8.0, pad=1.0,
                        props=(("prompt", "Run Dyno Pull"),))
        top = _ceiling_z(site, room)
        tail = WELL[1] - 3.0                                   # just behind the rear bumper of a car on the rollers
        ex_t = (dpx - side[0] * (DYNO_W / 2 + 2.0) + fwd[0] * tail, dpy - side[1] * (DYNO_W / 2 + 2.0) + fwd[1] * tail)
        site.place_near(extraction_drop(top), room, ex_t, (0.0,), radius=4.0, pad=0.5)
    site.fill_wall(room, "W", [exhaust_board(), turbo_board()], gap=1.0)
    site.fill_wall(room, "S", [turbo_board(), C.tool_chest(), exhaust_board()], gap=1.0)
    site.fill_wall(room, "N", [exhaust_board(), C.workbench(), C.tool_chest()], gap=1.0)
    x0, y0, x1, y1 = site.inner[room]
    site.place_near(C.tool_chest(), room, ((x0 + x1) / 2 - 8.0, (y0 + y1) / 2), (90.0, 270.0), radius=14.0, pad=1.5)


__all__ = ["dyno_bay", "dyno_console", "dyno_fan", "extraction_drop", "exhaust_board", "turbo_board"]
