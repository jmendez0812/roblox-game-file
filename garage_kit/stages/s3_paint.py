"""Stage 3 — Paint, Wraps, Lights & Window Tint wing.

  * Paint booth fit-out, sized from RES_PaintBooth (Stage 2 glass shell):
    two downdraft floor grates beside the car bay, white filter ceiling,
    angled light banks along both long walls, an extraction plenum on top of
    the shell and an exhaust duct + fan from the plenum up to the wing roof.
  * Spray-gun / hose rack inside the booth (beside the car bay).
  * Along the walls: vertical vinyl-wrap roll racks, colour-swatch walls and
    headlight / taillight display stands; a wrap plotter table in the open.
"""

from __future__ import annotations

from functools import lru_cache

from ..config import PAINT_PALETTE
from ..propkit import PB, box, front_profile, wall_board
from .s3_site import BOOTH_BAY_W, Site3

GRATE_W = 4.0            # each grate strip beside the car bay
CEIL_T = 0.4
LIGHT_DROP = 3.0         # light bank housing height under the ceiling
LIGHT_DEPTH = 2.0
PLENUM_H = 2.0
DUCT = 3.0               # square exhaust duct


def _ceiling_z(site: Site3, room: str) -> float:
    roof = [a for a in site.prev.assemblies if a.name == f"ROF_{room}"]
    return min(p.aabb()[0][2] for p in roof[0].parts) if roof else site.rooms[room].height


@lru_cache(maxsize=None)
def booth_fitout(ix: float, iy: float, h: float, post: float, duct_to: float, duct_xy: tuple[float, float]):
    """Booth interior ix x iy (inside the posts), shell height h. Local origin =
    booth centre on the floor; door on the -Y face."""
    pb = PB("PaintBoothFitout", "booth", note="fitted to RES_PaintBooth")
    G, Rl, Cl, Lh, Ll, Pl, Dc, Fn = (pb.piece("Grates", "M_Grate"), pb.piece("GrateRails", "M_Steel_Dark"),
                                     pb.piece("Ceiling", "M_Filter_White", "None"),
                                     pb.piece("LightHousing", "M_Steel_Galvanized", "None"),
                                     pb.piece("LightLens", "M_Light_Emissive", "None"),
                                     pb.piece("Plenum", "M_Steel_Galvanized"), pb.piece("Duct", "M_Steel_Galvanized"),
                                     pb.piece("Fan", "M_Steel_Dark"))
    hx, hy = ix / 2, iy / 2
    gy = hy - 1.0
    for s in (-1, 1):                                                    # grates beside the car bay
        xa = s * (BOOTH_BAY_W / 2 + 0.5)
        xb = s * (BOOTH_BAY_W / 2 + 0.5 + GRATE_W)
        lo, hi = sorted((xa, xb))
        pb.box(Rl, lo, -gy, 0.0, lo + 0.3, gy, 0.15)
        pb.box(Rl, hi - 0.3, -gy, 0.0, hi, gy, 0.15)
        y = -gy
        while y + 0.25 <= gy + 1e-9:
            pb.box(G, lo + 0.3, y, 0.0, hi - 0.3, y + 0.25, 0.12)
            y += 0.6
    zc = h - CEIL_T
    pb.box(Cl, -hx, -hy, zc, hx, hy, h)                                  # filter ceiling
    for s in (-1, 1):                                                    # angled light banks on the long walls
        X = s * hx
        A, B, Cc = (X, zc), (X, zc - LIGHT_DROP), (X - s * LIGHT_DEPTH, zc)
        pb.add(Lh, front_profile([A, B, Cc], -hy + 2.0, hy - 2.0))
        n = (-s * 3.0, -2.0)                                             # outward normal of the hypotenuse B->C
        L = (n[0] ** 2 + n[1] ** 2) ** 0.5
        t = 0.12
        nb = (B[0] + n[0] / L * t, B[1] + n[1] / L * t)
        nc = (Cc[0] + n[0] / L * t, Cc[1] + n[1] / L * t)
        pb.add(Ll, front_profile([B, Cc, nc, nb], -hy + 2.5, hy - 2.5))
    ox, oy = hx + post, hy + post                                        # plenum over the whole shell
    pb.box(Pl, -ox, -oy, h, ox, oy, h + PLENUM_H)
    dx, dy = duct_xy
    pb.box(Dc, dx - DUCT / 2, dy - DUCT / 2, h + PLENUM_H, dx + DUCT / 2, dy + DUCT / 2, duct_to)
    pb.box(Fn, -dx - 2.0, dy - 2.0, h + PLENUM_H, -dx + 2.0, dy + 2.0, h + PLENUM_H + 1.5)   # exhaust fan housing
    return pb.build()


@lru_cache(maxsize=None)
def spray_gun_rack():
    """Freestanding spray-gun rack: base, post, hook bar, three guns, hose reel."""
    pb = PB("SprayGunRack", "rack")
    F, G, H = pb.piece("Frame", "M_Steel_Dark"), pb.piece("Guns", "M_Chrome", "None"), \
        pb.piece("HoseReel", "M_Steel_Red", "None")
    pb.box(F, -1.0, -0.6, 0.0, 1.0, 0.6, 0.2)
    pb.box(F, -0.15, -0.15, 0.2, 0.15, 0.15, 6.0)
    pb.box(F, -1.2, -0.15, 5.6, -0.15, 0.15, 5.8)
    pb.box(F, 0.15, -0.15, 5.6, 1.2, 0.15, 5.8)
    for x in (-0.9, -0.45, 0.6):                                         # guns hang from the bar
        pb.box(G, x - 0.1, -0.12, 4.9, x + 0.1, 0.12, 5.6)
        pb.box(G, x - 0.1, -0.5, 5.25, x + 0.1, -0.12, 5.45)
    pb.cyl(H, (0.0, -0.45, 2.6), 0.7, 0.6, "y", n=12)                    # hose reel on the post front
    return pb.build()


@lru_cache(maxsize=None)
def wrap_roll_rack(variant: int = 0):
    """Vertical vinyl-wrap roll rack: 7 rolls standing in a frame (8 x 2.5 x 8)."""
    pb = PB(f"WrapRollRack{'AB'[variant]}", "rack")
    F, Bs = pb.piece("Frame", "M_Steel_Dark"), pb.piece("Base", "M_Steel_Galvanized")
    pb.box(Bs, -4.0, -1.25, 0.2, 4.0, 1.25, 0.6)
    for x in (-4.0, 3.7):
        for y in (-1.25, 0.95):
            pb.box(F, x, y, 0.0, x + 0.3, y + 0.3, 0.2)                  # feet
            pb.box(F, x, y, 0.6, x + 0.3, y + 0.3, 8.0)                  # uprights
    pb.box(F, -3.7, -0.15, 7.0, 3.7, 0.15, 7.3)                          # holder bar over the rolls
    pb.box(F, -3.7, -1.25, 7.7, 3.7, 1.25, 8.0)                          # top
    colours = PAINT_PALETTE[variant * 3:] + PAINT_PALETTE[:variant * 3]
    for k in range(7):
        mat = colours[k % len(colours)]
        sfx = "Roll" + mat.split("_")[-1]
        pb.piece(sfx, mat, "None")
        pb.cyl(sfx, (-3.15 + 1.05 * k, 0.0, 0.6 + 2.7), 0.45, 5.4, "z")
    return pb.build()


@lru_cache(maxsize=None)
def swatch_wall():
    """Colour-swatch sample wall: dark board, 6 x 5 colour chips, LED header."""
    pb = PB("SwatchWall", "display")
    Bd, T, L = pb.piece("Board", "M_Plastic_Dark"), pb.piece("Trim", "M_Steel_Dark"), \
        pb.piece("LED", "M_Light_Emissive", "None")
    yf = wall_board(pb, 8.0, 3.0, 10.0, board=Bd, trim=T, led=L)
    for r in range(5):
        for c in range(6):
            mat = PAINT_PALETTE[(r * 6 + c * 7) % len(PAINT_PALETTE)]
            sfx = "Chip" + mat.split("_")[-1]
            pb.piece(sfx, mat, "None")
            x, z = -3.0 + 1.2 * c, 3.8 + 1.2 * r
            pb.box(sfx, x - 0.45, yf - 0.1, z, x + 0.45, yf, z + 0.9)
    return pb.build()


@lru_cache(maxsize=None)
def light_display():
    """Stepped headlight / taillight display stand with a lit back panel."""
    pb = PB("LightDisplay", "display")
    B, H, W, R, Bk, L = (pb.piece("Steps", "M_Plastic_Dark"), pb.piece("Housings", "M_Steel_Dark", "None"),
                         pb.piece("HeadLens", "M_Light_Emissive", "None"), pb.piece("TailLens", "M_Light_Red", "None"),
                         pb.piece("BackPanel", "M_Steel_Dark"), pb.piece("PanelLED", "M_Screen_Emissive", "None"))
    for k in range(3):
        y0, y1, top = -1.5 + k, -0.5 + k, 2.0 + k
        pb.box(B, -3.0, y0, 0.0, 3.0, y1, top)
        lens = W if k % 2 == 0 else R
        for x in (-2.0, 0.0, 2.0):
            pb.box(H, x - 0.75, y0 + 0.25, top, x + 0.75, y0 + 0.95, top + 0.6)
            pb.box(lens, x - 0.65, y0 + 0.15, top + 0.08, x + 0.65, y0 + 0.25, top + 0.52)
    pb.box(Bk, -3.0, 1.5, 0.0, 3.0, 1.7, 7.0)
    pb.box(L, -2.6, 1.4, 5.6, 2.6, 1.5, 6.6)
    return pb.build()


@lru_cache(maxsize=None)
def wrap_table():
    """Wrap plotter / cutting table with a vinyl roll on brackets."""
    pb = PB("WrapTable", "bench")
    F, T, R = pb.piece("Frame", "M_Steel_Dark"), pb.piece("Top", "M_Plastic_White"), \
        pb.piece("Roll", "M_Paint_Teal", "None")
    for sx in (-1, 1):
        for sy in (-1, 1):
            pb.box(F, sx * 4.6, sy * 1.6, 0.0, sx * 4.9, sy * 1.9, 2.9)
    pb.box(T, -5.0, -2.0, 2.9, 5.0, 2.0, 3.2)
    for sx in (-1, 1):                                                   # roll brackets at the back
        pb.box(F, sx * 4.3, 1.4, 3.2, sx * 4.5, 1.8, 4.2)
    pb.cyl(R, (0.0, 1.6, 4.4), 0.3, 8.6, "x")
    return pb.build()


def build(site: Site3) -> None:
    room = "Paint"
    res = site.marker("RES_PaintBooth")
    bx, by, _ = res.position
    ix, iy, h = res.size
    from .s2_glazing import BOOTH_POST
    top = _ceiling_z(site, room)
    # duct + fan over the plenum: first spot (x offset, y offset) whose column is free up to the roof
    duct = None
    for dxy in ((ix / 4, iy / 4), (-ix / 4, iy / 4), (ix / 4, -iy / 4), (-ix / 4, -iy / 4), (0.0, 0.0)):
        cx, cy = bx + dxy[0], by + dxy[1]
        z0 = h + PLENUM_H
        if not site.index.hits((cx - DUCT / 2 - 0.5, cy - DUCT / 2 - 0.5, z0), (cx + DUCT / 2 + 0.5, cy + DUCT / 2 + 0.5, top)) \
                and not site.index.hits((bx - dxy[0] - 2.5, cy - 2.5, z0), (bx - dxy[0] + 2.5, cy + 2.5, z0 + 1.5)):
            duct = dxy
            break
    if duct is None:
        raise ValueError("no clear column for the paint booth exhaust duct")
    fit = booth_fitout(ix, iy, h, BOOTH_POST, top - 0.0, duct)
    site.place(fit, room, (bx, by, 0.0), 0.0, check=False, fine=True, props=(("reserve", res.name),))

    # gun rack inside the booth, beside the car bay, toward the back corner
    site.place_near(spray_gun_rack(), room, (bx + ix / 2 - 2.0, by + iy / 2 - 2.0), (0.0, 90.0), radius=8.0, pad=0.5)

    # walls: wrap racks, swatch walls, light displays (not in the slot behind the booth)
    sx1 = bx + ix / 2 + BOOTH_POST
    sy0 = by - iy / 2 - BOOTH_POST
    site.fill_wall(room, "W", [wrap_roll_rack(0), wrap_roll_rack(1)], gap=0.5, span=(-1e9, sy0 - 0.5))
    site.fill_wall(room, "N", [swatch_wall()], gap=1.0, span=(sx1 + 0.5, 1e9))
    site.fill_wall(room, "S", [wrap_roll_rack(1), light_display(), swatch_wall()], gap=1.0)
    site.fill_wall(room, "E", [light_display()], gap=1.0)
    x0, y0, x1, y1 = site.inner[room]
    site.place_near(wrap_table(), room, ((x0 + x1) / 2 - 6.0, (y0 + y1) / 2 - 10.0), (0.0, 90.0), radius=30.0, pad=1.5)
