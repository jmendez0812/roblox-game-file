"""Stage 3 — props shared by several areas (one mesh asset each, instanced).

Local frame (plan.PropDef): origin on the floor at the footprint centre, back
toward +Y, front toward -Y. Sizes in studs (R15 avatar ~5, car 6.5 x 5 x 16).
Every builder is cached: one PropDef object per prop name.
"""

from __future__ import annotations

from functools import lru_cache

from ..propkit import PB, box, casters, cyl, shelving

DARK, STEEL, CHROME, RED = "M_Steel_Dark", "M_Steel_Galvanized", "M_Chrome", "M_Steel_Red"


@lru_cache(maxsize=None)
def workbench(w: float = 8.0, d: float = 3.0):
    """Heavy-duty workbench: steel legs + lower shelf, butcher-block top,
    pegboard back panel with hanging tools and a bench vise."""
    pb = PB("Workbench" if (w, d) == (8.0, 3.0) else f"Workbench{int(w)}x{int(d)}", "bench")
    F, T, B, K = pb.piece("Frame", DARK), pb.piece("Top", "M_Wood_Top"), pb.piece("Board", "M_Pegboard"), \
        pb.piece("Tools", CHROME, "None")
    x, y, top = w / 2 - 0.2, d / 2 - 0.2, 2.9
    for sx in (-1, 1):
        for sy in (-1, 1):
            pb.box(F, sx * x, sy * y, 0.0, sx * (x - 0.3), sy * (y - 0.3), top)
    pb.box(F, -x + 0.3, -y, 0.8, x - 0.3, y, 1.0)                          # lower shelf between the legs
    pb.box(T, -w / 2, -d / 2, top, w / 2, d / 2, top + 0.3)
    pb.box(B, -w / 2, d / 2 - 0.2, top + 0.3, w / 2, d / 2, 7.0)
    yb = d / 2 - 0.2
    for i, (u, hgt) in enumerate(((-3.0, 1.6), (-2.4, 1.3), (-1.8, 1.8), (-1.2, 1.1), (1.2, 1.5), (1.8, 1.2))):
        if abs(u) + 0.15 < w / 2:
            pb.box(K, u - 0.1, yb - 0.1, 5.6 - hgt, u + 0.1, yb, 5.6)          # spanners / screwdrivers
    pb.box(K, w / 2 - 1.4, -d / 2 + 0.1, top + 0.3, w / 2 - 0.4, -d / 2 + 0.9, top + 0.9)   # vise
    return pb.build()


@lru_cache(maxsize=None)
def tool_chest():
    """Rolling tool chest (red), 4 wide x 2 deep x 4.6 high, drawers + handles."""
    pb = PB("ToolChest", "cabinet")
    C, D, K, T = pb.piece("Casters", DARK), pb.piece("Body", RED), pb.piece("Handles", CHROME, "None"), \
        pb.piece("Top", "M_Plastic_Dark")
    casters(pb, C, -1.9, -0.9, 1.9, 0.9)
    pb.box(D, -2.0, -0.9, 0.4, 2.0, 1.0, 4.0)
    z = 0.55
    for hgt in (1.0, 0.8, 0.6, 0.5, 0.4):                                   # drawer fronts with handles
        pb.box(D, -1.9, -1.0, z, 1.9, -0.9, z + hgt - 0.08)
        pb.box(K, -1.2, -1.12, z + hgt - 0.3, 1.2, -1.0, z + hgt - 0.2)
        z += hgt
    pb.box(T, -2.0, -0.9, 4.0, 2.0, 1.0, 4.2)
    for sy in (-0.7, 0.5):                                                  # side push handle
        pb.box(K, 2.0, sy, 3.2, 2.3, sy + 0.2, 3.4)
    pb.box(K, 2.3, -0.8, 3.0, 2.45, 0.8, 3.6)
    return pb.build()


@lru_cache(maxsize=None)
def air_cart():
    """Portable air compressor cart: horizontal red tank, pump block, handle."""
    pb = PB("AirCart", "cart")
    C, F, T, P, K = pb.piece("Casters", DARK), pb.piece("Frame", DARK), pb.piece("Tank", RED), \
        pb.piece("Pump", "M_Plastic_Dark"), pb.piece("Handle", CHROME, "None")
    casters(pb, C, -2.0, -1.2, 2.0, 1.8)
    pb.box(F, -2.0, -1.2, 0.4, 2.0, 1.8, 0.6)
    pb.cyl(T, (0.0, 0.0, 1.5), 0.9, 3.4, "x")
    pb.box(P, -1.0, 0.9, 0.6, 1.0, 1.8, 2.0)
    pb.box(P, -0.4, 1.1, 2.0, 0.4, 1.6, 2.4)                                # gauge block
    for sy in (-1.0, 1.6):
        pb.box(K, -2.2, sy, 0.4, -2.0, sy + 0.2, 3.0)
    pb.box(K, -2.2, -1.0, 3.0, -2.0, 1.8, 3.2)
    return pb.build()


@lru_cache(maxsize=None)
def diag_cart():
    """Diagnostic cart: cabinet, keyboard ledge, monitor with a glowing screen."""
    pb = PB("DiagCart", "cart")
    C, B, F, S = pb.piece("Casters", DARK), pb.piece("Body", "M_Plastic_Dark"), pb.piece("Ledge", DARK), \
        pb.piece("Screen", "M_Screen_Emissive", "None")
    casters(pb, C, -1.2, -1.0, 1.2, 1.0)
    pb.box(B, -1.2, -1.0, 0.4, 1.2, 1.0, 2.8)
    pb.box(F, -1.2, -1.4, 2.8, 1.2, 1.0, 3.0)
    pb.box(B, -0.15, 0.5, 3.0, 0.15, 0.8, 4.0)
    pb.box(B, -1.1, 0.4, 4.0, 1.1, 0.8, 5.6)
    pb.box(S, -0.95, 0.3, 4.15, 0.95, 0.4, 5.45)
    pb.box(B, -0.8, -1.3, 3.0, 0.8, -0.6, 3.1)                              # keyboard
    return pb.build()


@lru_cache(maxsize=None)
def parts_shelf():
    """Parts-shop shelving (8 x 2.5 x 10, 4 levels) stocked with boxed parts and oil bottles."""
    pb = PB("PartsShelf", "rack")
    U, Dk, Bx, Y, Rd, Bl = pb.piece("Frame", DARK), pb.piece("Decks", STEEL), pb.piece("Boxes", "M_Cardboard", "None"), \
        pb.piece("BottlesYellow", "M_Paint_Yellow", "None"), pb.piece("BottlesRed", "M_Paint_Red", "None"), \
        pb.piece("BottlesBlue", "M_Paint_Blue", "None")
    decks = [0.3, 2.8, 5.3, 7.8]
    x0, y0, x1, y1 = shelving(pb, 8.0, 2.5, 10.0, decks, upright=U, deck=Dk)
    sizes = [((1.8, 1.4), (2.2, 1.8), (1.6, 1.2)), ((2.4, 1.6), (1.4, 1.0), (2.0, 2.0)),
             None, ((1.6, 1.8), (2.0, 1.2), (2.2, 1.6))]
    for z, row in zip(decks, sizes):
        top = z + 0.2
        if row is None:                                                    # bottle level
            u = x0 + 0.2
            k = 0
            while u + 0.6 <= x1 - 0.2 + 1e-9:
                pb.cyl((Y, Rd, Bl)[k % 3], (u + 0.3, 0.0, top + 0.5), 0.3, 1.0, "z", n=8)
                u += 0.75
                k += 1
            continue
        gap = (x1 - x0 - sum(w for w, _ in row)) / (len(row) + 1)
        u = x0 + gap
        for w, h in row:
            pb.box(Bx, u, y0 + 0.3, top, u + w, y1 - 0.3, top + h)
            u += w + gap
    return pb.build()


__all__ = ["workbench", "tool_chest", "air_cart", "diag_cart", "parts_shelf", "box", "cyl"]
