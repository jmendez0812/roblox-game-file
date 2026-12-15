"""Stage 3 — Aero, Bumpers, Spoilers & Body Kits wing (ref 04).

  * Deep industrial pallet shelving (10 x 4 x 12, LED under each deck) in two
    stock mixes: A = front bumper + fender flares / carbon hood stacks / GT wing,
    B = rear diffuser + side skirts / front bumper / hood stacks.
  * Widebody fender-flare wall boards.
  * Stand-alone front-bumper inspection stand (Stage 4 hangs the
    "Inspect Front Bumper" ProximityPrompt on it: instance prop `prompt`).
  * Fabrication workbench in the open floor.
"""

from __future__ import annotations

import math
from functools import lru_cache

from ..propkit import PB, ring, shelving, side_profile, wall_board
from . import s3_common as C
from .s3_site import Site3

BUMPER = [(-0.8, 0.0), (0.6, 0.0), (0.8, 0.4), (0.6, 1.4), (-0.6, 1.2)]      # side view (y, z), front at -y
WING = [(-0.9, 0.0), (0.9, 0.15), (0.8, 0.3), (-0.4, 0.45), (-0.9, 0.25)]   # GT wing airfoil (y, z)


def _bumper(pb: PB, piece: str, x0: float, x1: float, z: float, y: float = 0.0) -> None:
    pb.add(piece, side_profile([(y + v, z + w) for v, w in BUMPER], x0, x1))


def _hoods(pb: PB, piece: str, x0: float, x1: float, y0: float, y1: float, z: float, n: int = 3) -> None:
    for k in range(n):
        inset = 0.15 * k
        pb.box(piece, x0 + inset, y0 + inset, z + 0.15 * k, x1 - inset, y1 - inset, z + 0.15 * (k + 1))
    pb.box(piece, (x0 + x1) / 2 - 0.6, y0 + 0.8, z + 0.15 * n, (x0 + x1) / 2 + 0.6, y0 + 1.8, z + 0.15 * n + 0.25)


def _flare(pb: PB, piece: str, x: float, y: float, z: float, a: float = 0.9) -> None:
    """Fender flare: three-segment octagon arch (front view) whose feet rest on z."""
    pb.add(piece, ring((x, y, z - a * math.tan(math.pi / 8)), a, a + 0.35, 0.5, "y", n=8, arc=(0, 3)))


def _gt_wing(pb: PB, wing: str, plates: str, x: float, y: float, z: float, half: float = 4.0) -> None:
    lift = 1.0
    pb.add(wing, side_profile([(y + v, z + lift + w) for v, w in WING], x - half, x + half))
    for s in (-1, 1):
        a, b = sorted((x + s * half, x + s * (half + 0.1)))
        pb.box(plates, a, y - 1.1, z + lift - 0.1, b, y + 1.1, z + lift + 1.0)     # end plates
        a, b = sorted((x + s * 1.2, x + s * 1.4))
        pb.box(plates, a, y - 0.2, z, b, y + 0.2, z + lift + 0.058)                # stands


@lru_cache(maxsize=None)
def aero_shelf(mix: str = "A"):
    pb = PB(f"AeroShelf{mix}", "rack")
    U, Dk, Bm, L = pb.piece("Frame", "M_Steel_Dark"), pb.piece("Decks", "M_Steel_Galvanized"), \
        pb.piece("Beams", "M_Paint_Orange"), pb.piece("LED", "M_Light_Emissive", "None")
    Cb = pb.piece("Carbon", "M_Carbon", "None")
    decks = [0.3, 4.2, 8.1]
    x0, y0, x1, y1 = shelving(pb, 10.0, 4.0, 12.0, decks, upright=U, deck=Dk, beam=Bm, led=L, post=0.35)
    t = [z + 0.2 for z in decks]
    if mix == "A":
        wht = pb.piece("BumperWhite", "M_Paint_White", "None")
        _bumper(pb, wht, x0 + 0.25, x0 + 6.25, t[0])
        for k, x in enumerate((x0 + 7.55, x0 + 8.05)):
            _flare(pb, Cb, x, -0.5 + 1.0 * k, t[0])
        _hoods(pb, Cb, x0 + 0.2, (x0 + x1) / 2 - 0.2, y0 + 0.2, y1 - 0.2, t[1])
        _hoods(pb, Cb, (x0 + x1) / 2 + 0.2, x1 - 0.2, y0 + 0.2, y1 - 0.2, t[1])
        red = pb.piece("WingRed", "M_Steel_Red", "None")
        _gt_wing(pb, Cb, red, 0.0, 0.0, t[2])
    else:
        blk = pb.piece("Diffuser", "M_Plastic_Dark", "None")
        pb.box(blk, x0 + 0.3, -1.2, t[0], x0 + 6.3, 1.2, t[0] + 0.25)                       # diffuser floor
        for k in range(6):
            xf = x0 + 0.8 + 1.0 * k
            pb.add(blk, side_profile([(-1.2, t[0] + 0.25), (1.2, t[0] + 0.25), (1.2, t[0] + 1.0)], xf, xf + 0.12))
        for k in range(3):                                                                 # side skirts
            pb.box(Cb, x0 + 6.8, -1.6 + 0.3 * k, t[0], x1 - 0.2, -1.6 + 0.3 * k + 0.25, t[0] + 1.6)
        red = pb.piece("BumperRed", "M_Paint_Red", "None")
        _bumper(pb, red, x0 + 0.3, x0 + 6.3, t[1])
        _bumper(pb, Cb, x0 + 6.6, x1 - 0.2, t[1], y=0.4)
        _hoods(pb, Cb, x0 + 0.2, (x0 + x1) / 2 - 0.2, y0 + 0.2, y1 - 0.2, t[2], n=4)
        _hoods(pb, Cb, (x0 + x1) / 2 + 0.2, x1 - 0.2, y0 + 0.2, y1 - 0.2, t[2], n=2)
    return pb.build()


@lru_cache(maxsize=None)
def fender_wall():
    pb = PB("FenderWall", "display")
    Bd, Tr, L, F = pb.piece("Board", "M_Pegboard"), pb.piece("Trim", "M_Steel_Dark"), \
        pb.piece("LED", "M_Light_Emissive", "None"), pb.piece("Flares", "M_Carbon", "None")
    Fb = pb.piece("FlaresBlack", "M_Plastic_Dark", "None")
    yf = wall_board(pb, 8.0, 3.0, 9.0, board=Bd, trim=Tr, led=L)
    for r, z in enumerate((3.8, 6.3)):
        for c, x in enumerate((-2.0, 2.0)):
            _flare(pb, F if (r + c) % 2 == 0 else Fb, x, yf - 0.25, z, a=1.2)
    return pb.build()


@lru_cache(maxsize=None)
def bumper_stand():
    """Inspection stand: two posts on feet, padded bar, a front bumper on top."""
    pb = PB("BumperStand", "display")
    S, Pd, Bp = pb.piece("Stand", "M_Steel_Dark", "Hull"), pb.piece("Pad", "M_Rubber_Tire", "None"), \
        pb.piece("Bumper", "M_Paint_Black", "Hull")
    for s in (-1, 1):
        a, b = sorted((s * 2.0, s * 2.7))
        pb.box(S, a, -1.0, 0.0, b, 1.0, 0.3)
        a, b = sorted((s * 2.2, s * 2.5))
        pb.box(S, a, -0.3, 0.3, b, 0.3, 2.4)
    pb.box(Pd, -2.5, -0.3, 2.4, 2.5, 0.3, 2.7)
    _bumper(pb, Bp, -3.0, 3.0, 2.7, y=-0.1)
    return pb.build()


def build(site: Site3) -> None:
    room = "Aero"
    site.fill_wall(room, "E", [aero_shelf("A"), aero_shelf("B"), fender_wall()], gap=0.5)
    site.fill_wall(room, "N", [aero_shelf("B"), aero_shelf("A")], gap=0.5)
    site.fill_wall(room, "S", [aero_shelf("A"), aero_shelf("B")], gap=0.5)
    site.fill_wall(room, "W", [fender_wall()], gap=1.0)
    x0, y0, x1, y1 = site.inner[room]
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    site.place_near(bumper_stand(), room, (cx - 10.0, cy + 6.0), (0.0, 90.0), radius=16.0, pad=1.5,
                    props=(("prompt", "Inspect Front Bumper"),))
    site.place_near(C.workbench(10.0, 4.0), room, (cx + 14.0, cy - 6.0), (90.0, 0.0), radius=16.0, pad=1.5)
