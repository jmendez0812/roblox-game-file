"""Stage 3 — Wheels, Tires & Brakes wing.

  * Multi-tier rim racks (3 decks x 3 wheels; chrome / black / bronze rims,
    LED strip under each deck) and standing-tyre racks (2 decks x 8 tyres)
    along the walls; free-standing tyre stacks beside them.
  * Brake boards: rotors + hats + calipers on lit pegboard (wall-mounted).
  * Tyre-changer + wheel-balancer station near the lobby showroom door.
  * Four-post alignment rack in line with the exterior bay door (the car drives
    straight in from the bay door onto the ramp).
"""

from __future__ import annotations

from functools import lru_cache

from ..propkit import PB, cyl, shelving, side_profile, wall_board, wheel
from .s3_site import Site3

TIRE = "M_Rubber_Tire"


@lru_cache(maxsize=None)
def wheel_rack():
    pb = PB("WheelRack", "rack")
    U, Dk, L, T = pb.piece("Frame", "M_Steel_Dark"), pb.piece("Decks", "M_Steel_Galvanized"), \
        pb.piece("LED", "M_Light_Emissive", "None"), pb.piece("Tires", TIRE, "None")
    decks = [0.4, 3.4, 6.4]
    x0, y0, x1, y1 = shelving(pb, 8.0, 2.0, 9.6, decks, upright=U, deck=Dk, led=L)
    rims = ["M_Chrome", "M_Paint_Black", "M_Metal_Bronze"]
    for z, rim in zip(decks, rims):
        rs = pb.piece("Rims" + rim.split("_")[-1], rim, "None")
        cap = pb.piece("Caps", "M_Steel_Dark", "None")
        for x in (-2.45, 0.0, 2.45):
            wheel(pb, (x, 0.0, z + 0.2 + 1.2), 1.2, 1.0, tire=T, rim=rs, cap=cap, axis="y")
    return pb.build()


@lru_cache(maxsize=None)
def tire_rack():
    pb = PB("TireRack", "rack")
    U, Dk, T = pb.piece("Frame", "M_Steel_Dark"), pb.piece("Decks", "M_Steel_Galvanized"), pb.piece("Tires", TIRE, "None")
    Bm = pb.piece("Beams", "M_Paint_Orange")
    decks = [0.4, 3.6]
    x0, y0, x1, y1 = shelving(pb, 8.0, 3.0, 7.0, decks, upright=U, deck=Dk, beam=Bm)
    for z in decks:
        for k in range(8):
            pb.cyl(T, (x0 + 0.46 + 0.92 * k, 0.0, z + 0.2 + 1.25), 1.25, 0.9, "x")
    return pb.build()


@lru_cache(maxsize=None)
def tire_stack():
    pb = PB("TireStack", "stack")
    T, R = pb.piece("Tires", TIRE, "Hull"), pb.piece("Rim", "M_Chrome", "None")
    for k in range(4):
        pb.cyl(T, (0.0, 0.0, 0.45 + 0.9 * k), 1.25, 0.9, "z")
    pb.cyl(R, (0.0, 0.0, 3.65), 0.85, 0.1, "z")
    return pb.build()


@lru_cache(maxsize=None)
def brake_board():
    pb = PB("BrakeBoard", "display")
    Bd, Tr, L, Ro, Ht = (pb.piece("Board", "M_Pegboard"), pb.piece("Trim", "M_Steel_Dark"),
                         pb.piece("LED", "M_Light_Emissive", "None"), pb.piece("Rotors", "M_Chrome", "None"),
                         pb.piece("Hats", "M_Steel_Dark", "None"))
    yf = wall_board(pb, 8.0, 3.5, 9.5, board=Bd, trim=Tr, led=L)
    cal = ["M_Steel_Red", "M_Paint_Yellow", "M_Steel_Blue"]
    for r, z in enumerate((5.0, 7.7)):
        for c, x in enumerate((-2.5, 0.0, 2.5)):
            pb.cyl(Ro, (x, yf - 0.125, z), 0.9, 0.25, "y")
            pb.cyl(Ht, (x, yf - 0.35, z), 0.45, 0.2, "y", n=8)
            mat = cal[(r + c) % 3]
            sfx = pb.piece("Caliper" + mat.split("_")[-1], mat, "None")
            pb.box(sfx, x + 0.5, yf - 0.65, z + 0.25, x + 1.1, yf - 0.25, z + 0.85)
    return pb.build()


@lru_cache(maxsize=None)
def tire_changer():
    pb = PB("TireChanger", "machine")
    B, Tt, A, P = pb.piece("Body", "M_Steel_Red"), pb.piece("Turntable", "M_Chrome"), \
        pb.piece("Arm", "M_Steel_Dark", "Hull"), pb.piece("Pedals", "M_Plastic_Dark", "None")
    pb.box(B, -1.5, -1.75, 0.0, 1.5, 1.75, 3.0)
    pb.cyl(Tt, (0.0, -0.3, 3.15), 1.3, 0.3, "z")
    pb.box(A, -0.3, 1.0, 3.0, 0.3, 1.7, 7.5)                                # post
    pb.box(A, -0.3, -0.5, 7.5, 0.3, 1.7, 8.0)                               # swing arm
    pb.box(A, -0.15, -0.4, 5.0, 0.15, -0.1, 7.5)                            # mount shaft
    pb.box(A, -0.3, -0.6, 4.6, 0.3, 0.1, 5.0)                               # mount head
    for x in (-0.8, 0.0, 0.8):
        pb.box(P, x - 0.25, -2.2, 0.0, x + 0.25, -1.75, 0.3)
    return pb.build()


@lru_cache(maxsize=None)
def wheel_balancer():
    pb = PB("WheelBalancer", "machine")
    B, S, Sc, T, Hd = (pb.piece("Body", "M_Steel_Red"), pb.piece("Shaft", "M_Chrome", "None"),
                       pb.piece("Screen", "M_Screen_Emissive", "None"), pb.piece("Tire", TIRE, "None"),
                       pb.piece("Hood", "M_Steel_Dark", "Hull"))
    pb.box(B, -1.2, -1.2, 0.0, 1.2, 1.2, 3.0)
    pb.cyl(S, (1.7, 0.0, 2.4), 0.15, 1.0, "x", n=8)
    pb.cyl(T, (2.65, 0.0, 2.4), 1.2, 0.9, "x")                               # wheel on the shaft, rim outward
    pb.cyl(pb.piece("Rim", "M_Chrome", "None"), (3.15, 0.0, 2.4), 0.84, 0.1, "x")
    pb.box(Hd, 0.9, 1.0, 3.0, 1.5, 1.3, 3.7)                                # hood hinge bracket
    pb.box(Hd, 1.5, -1.3, 3.7, 3.4, 1.3, 3.9)                               # hood
    pb.box(Hd, -0.9, 0.8, 3.0, 0.9, 1.0, 4.6)                               # screen housing
    pb.box(Sc, -0.75, 0.7, 3.2, 0.75, 0.8, 4.4)
    return pb.build()


@lru_cache(maxsize=None)
def alignment_rack():
    """Four-post alignment / service lift, runways at +2.5, drive-on ramp at -Y."""
    pb = PB("AlignmentRack", "lift")
    P, Bm, R, Rp, Tp = (pb.piece("Posts", "M_Steel_Blue", "Precise"), pb.piece("Beams", "M_Steel_Dark"),
                        pb.piece("Runways", "M_Steel_Plate"), pb.piece("Ramps", "M_Steel_Plate"),
                        pb.piece("TurnPlates", "M_Chrome", "None"))
    for sy in (-1, 1):
        for sx in (-1, 1):
            pb.box(P, sx * 4.4, sy * 7.2, 0.0, sx * 5.2, sy * 8.0, 8.0)
        pb.box(Bm, -4.4, sy * 7.2, 1.4, 4.4, sy * 8.0, 2.0)
    for sx in (-1, 1):
        xa, xb = sorted((sx * 1.5, sx * 4.0))
        pb.box(R, xa, -8.0, 2.0, xb, 8.0, 2.5)
        pb.add(Rp, side_profile([(-13.0, 0.0), (-8.0, 0.0), (-8.0, 2.5)], xa, xb))
        pb.cyl(Tp, (sx * 2.75, -5.0, 2.55), 1.0, 0.1, "z")
    return pb.build()


def build(site: Site3) -> None:
    room = "Wheels"
    # alignment rack in line with each exterior bay door into this wing
    site.place_in_line(alignment_rack(), room, "bay_door")

    site.fill_wall(room, "W", [wheel_rack()], gap=0.0)
    site.fill_wall(room, "S", [wheel_rack(), wheel_rack(), tire_rack()], gap=0.0)
    site.fill_wall(room, "N", [tire_rack(), brake_board()], gap=1.0)
    site.fill_wall(room, "E", [brake_board()], gap=1.0)
    # service station: tyre changer + balancer beside the showroom door, stacks in the open
    show = next((o for o in site.openings("showroom") if any(r.id == room for r, _, _ in site._door_sides(o))), None)
    x0, y0, x1, y1 = site.inner[room]
    ty = show.at if show else (y0 + y1) / 2
    tc = site.place_near(tire_changer(), room, (x1 - 16.0, ty - 14.0), (90.0, 0.0), radius=20.0, pad=1.5)
    if tc:
        site.place_near(wheel_balancer(), room, (tc.position[0] - 6.0, tc.position[1]), (90.0, 0.0), radius=12.0,
                        pad=1.5)
    for target in ((x0 + 6.0, y1 - 18.0), (x0 + 6.0, y1 - 24.0), ((x0 + x1) / 2, y0 + 6.0),
                   ((x0 + x1) / 2 + 3.0, y0 + 6.0)):
        site.place_near(tire_stack(), room, target, (0.0,), radius=10.0, pad=0.5)


__all__ = ["wheel_rack", "tire_rack", "tire_stack", "brake_board", "tire_changer", "wheel_balancer",
           "alignment_rack", "cyl"]
