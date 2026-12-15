"""Stage 3 — Suspension, Engine & Interiors wing.

  * V8 display engines on wooden pallets and one on a rotisserie engine stand,
    in a row down the open floor (kept clear of the lane and door zones).
  * Coilover / suspension pegboards (springs in the paint palette), steering-
    wheel boards, a stepped racing bucket-seat display, heavy workbenches.
"""

from __future__ import annotations

from functools import lru_cache

from ..config import PAINT_PALETTE
from ..propkit import PB, plan_profile, ring, side_profile, wall_board
from . import s3_common as C
from .s3_site import Site3


def _engine(pb: PB, z: float, x0: float = 0.0) -> None:
    """V8 long block along X, oil pan bottom at z, crank pulley toward +X."""
    Al, Vc, Bk, Pu = pb.piece("Block", "M_Aluminium_Cast", "Hull"), pb.piece("ValveCovers", "M_Steel_Red", "None"), \
        pb.piece("Intake", "M_Steel_Dark", "None"), pb.piece("Pulleys", "M_Chrome", "None")
    pb.box(Al, x0 - 1.1, -0.6, z, x0 + 1.1, 0.6, z + 0.4)                              # oil pan
    zb = z + 0.4
    zt = zb + 1.35
    pb.box(Al, x0 - 1.3, -0.8, zb, x0 + 1.3, 0.8, zt)                                  # block
    for s in (-1, 1):                                                                  # cylinder banks (V)
        pb.add(Al, side_profile([(0.0, zt), (s * 0.8, zt), (s * 1.4, zt + 1.0), (s * 0.6, zt + 1.0)],
                                x0 - 1.2, x0 + 1.2))
        a, b = sorted((s * 0.6, s * 1.4))
        pb.box(Vc, x0 - 1.2, a, zt + 1.0, x0 + 1.2, b, zt + 1.3)
    pb.add(Bk, side_profile([(0.0, zt), (0.6, zt + 1.0), (0.6, zt + 1.7), (-0.6, zt + 1.7), (-0.6, zt + 1.0)],
                            x0 - 1.0, x0 + 1.0))                                       # intake in the valley
    pb.cyl(Bk, (x0 + 1.25, 0.0, zt + 1.3), 0.3, 0.5, "x", n=8)                         # throttle body
    pb.cyl(Pu, (x0 + 1.425, 0.0, zb + 0.35), 0.45, 0.25, "x")                          # crank pulley


@lru_cache(maxsize=None)
def engine_pallet():
    pb = PB("EnginePallet", "display")
    W = pb.piece("Pallet", "M_Wood_Pallet")
    for y in (-2.2, -0.2, 1.8):
        pb.box(W, -2.2, y, 0.0, 2.2, y + 0.4, 0.35)                                    # stringers
    for x in (-1.8, -0.9, 0.0, 0.9, 1.8):
        pb.box(W, x - 0.35, -2.2, 0.35, x + 0.35, 2.2, 0.55)                           # deck boards
    _engine(pb, 0.55)
    return pb.build()


@lru_cache(maxsize=None)
def engine_stand():
    pb = PB("EngineStand", "display")
    S = pb.piece("Stand", "M_Steel_Red", "Hull")
    for s in (-1, 1):
        pb.box(S, -3.0, s * 1.0, 0.0, 1.0, s * 1.3, 0.3)                               # base rails
    pb.box(S, -3.0, -1.0, 0.0, -2.6, 1.0, 0.3)                                         # cross bar
    pb.box(S, -2.6, -0.3, 0.0, -2.2, 0.3, 3.0)                                         # post
    pb.box(S, -2.2, -0.25, 2.4, -1.7, 0.25, 2.8)                                       # arm
    pb.box(S, -1.7, -0.9, 1.9, -1.5, 0.9, 3.1)                                         # head plate
    _engine(pb, 1.4, x0=-0.2)
    return pb.build()


@lru_cache(maxsize=None)
def coilover_board():
    pb = PB("CoiloverBoard", "display")
    Bd, Tr, L, Dm, Mt = (pb.piece("Board", "M_Pegboard"), pb.piece("Trim", "M_Steel_Dark"),
                         pb.piece("LED", "M_Light_Emissive", "None"), pb.piece("Dampers", "M_Chrome", "None"),
                         pb.piece("Mounts", "M_Steel_Dark", "None"))
    yf = wall_board(pb, 8.0, 3.0, 9.0, board=Bd, trim=Tr, led=L)
    springs = [PAINT_PALETTE[i] for i in (6, 0, 5, 2, 4, 1)]
    yc = yf - 0.35
    for r, z0 in enumerate((3.5, 6.2)):
        for c in range(6):
            x = -3.0 + 1.2 * c
            mat = springs[(c + r) % len(springs)]
            sp = pb.piece("Spring" + mat.split("_")[-1], mat, "None")
            pb.cyl(Dm, (x, yc, z0 + 0.4), 0.18, 0.8, "z", n=8)                       # damper body
            pb.cyl(sp, (x, yc, z0 + 1.4), 0.35, 1.2, "z", n=8)                       # spring
            pb.cyl(Mt, (x, yc, z0 + 2.2), 0.25, 0.4, "z", n=8)                       # top mount
    return pb.build()


@lru_cache(maxsize=None)
def seat_display():
    """Stepped platform with three racing bucket seats."""
    pb = PB("SeatDisplay", "display")
    P, L, Sh, Bo, Rl = (pb.piece("Platform", "M_Plastic_Dark"), pb.piece("LED", "M_Light_Emissive", "None"),
                        pb.piece("Shells", "M_Fabric_Seat", "Hull"), pb.piece("Bolsters", "M_Paint_Red", "None"),
                        pb.piece("Rails", "M_Steel_Dark", "None"))
    pb.box(P, -4.5, -1.75, 0.0, 4.5, 1.75, 0.8)
    pb.box(L, -4.3, -1.85, 0.5, 4.3, -1.75, 0.65)
    for x in (-3.0, 0.0, 3.0):
        z = 0.8
        pb.box(Rl, x - 0.7, -0.9, z, x + 0.7, 0.5, z + 0.3)                             # seat rails
        pb.box(Sh, x - 0.9, -1.1, z + 0.3, x + 0.9, 0.5, z + 0.8)                       # cushion
        pb.add(Sh, side_profile([(0.5, z + 0.3), (1.0, z + 0.3), (1.3, z + 3.4), (0.8, z + 3.4)], x - 0.9, x + 0.9))
        for s in (-1, 1):
            a, b = sorted((x + s * 0.9, x + s * 1.15))
            pb.box(Bo, a, -1.1, z + 0.3, b, 0.5, z + 1.2)                               # cushion bolsters
            pb.add(Bo, side_profile([(0.5, z + 0.3), (1.0, z + 0.3), (1.2, z + 2.6), (0.7, z + 2.6)], a, b))
    return pb.build()


@lru_cache(maxsize=None)
def steering_board():
    pb = PB("SteeringBoard", "display")
    Bd, Tr, L, Rm, Hb = (pb.piece("Board", "M_Pegboard"), pb.piece("Trim", "M_Steel_Dark"),
                         pb.piece("LED", "M_Light_Emissive", "None"), pb.piece("Rims", "M_Fabric_Seat", "None"),
                         pb.piece("Hubs", "M_Steel_Dark", "None"))
    yf = wall_board(pb, 6.0, 4.0, 9.0, board=Bd, trim=Tr, led=L)
    y0, y1 = yf - 0.3, yf - 0.15
    yc, t = (y0 + y1) / 2, y1 - y0
    for z in (5.3, 7.5):
        for x in (-1.8, 0.0, 1.8):
            pb.add(Rm, ring((x, yc, z), 0.6, 0.75, t, "y", n=8))
            pb.cyl(Hb, (x, yc, z), 0.2, t, "y", n=8)
            pb.box(Hb, x - 0.6, y0, z - 0.06, x - 0.2, y1, z + 0.06)                    # spokes
            pb.box(Hb, x + 0.2, y0, z - 0.06, x + 0.6, y1, z + 0.06)
            pb.box(Hb, x - 0.06, y0, z - 0.6, x + 0.06, y1, z - 0.2)
            pb.box(Hb, x - 0.08, y1, z - 0.08, x + 0.08, yf, z + 0.08)                  # peg to the board
    return pb.build()


def build(site: Site3) -> None:
    room = "Engine"
    site.fill_wall(room, "N", [coilover_board(), C.workbench(), coilover_board()], gap=1.0)
    site.fill_wall(room, "E", [steering_board(), seat_display(), steering_board()], gap=1.5)
    site.fill_wall(room, "S", [C.workbench(), C.tool_chest()], gap=1.0)
    site.fill_wall(room, "W", [seat_display()], gap=1.5, limit=1)
    x0, y0, x1, y1 = site.inner[room]
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    for i, dx in enumerate((-12.0, -4.0, 4.0, 12.0)):
        site.place_near(engine_pallet(), room, (cx + dx + 4.0, cy - 4.0), (0.0, 90.0), radius=14.0, pad=1.5)
    site.place_near(engine_stand(), room, (cx + 6.0, cy + 10.0), (0.0, 90.0), radius=14.0, pad=1.5)


__all__ = ["engine_pallet", "engine_stand", "coilover_board", "seat_display", "steering_board", "plan_profile"]
