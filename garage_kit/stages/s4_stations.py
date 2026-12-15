"""Stage 4 — the props deferred from Stage 3.

  * Paint wing: WINDOW-TINT STATION — film cutting table with a three-roll film
    dispenser, a freestanding test-pane rack (VLT 50 / 35 / 20 / 5 % glass in a
    steel frame with an LED header) and a heat-gun / squeegee tool cart.
  * Engine wing: ROLL-CAGE DISPLAY (full 6-point cage on a lit plinth) and a
    ROLL-CAGE JIG (fixture table with a main hoop clamped in jig blocks and
    loose tubes). Tubes are square-section prisms; hoops are mitred polylines
    and every brace is clipped to the faces it meets, so members only touch.
  * Exhaust wing: DYNO SAFETY FENCE — U-shaped yellow railing with see-through
    mesh infill around the dyno bay, sized from the placed DynoBay / fan /
    console: open at the drive-in (door) end so cars still drive straight onto
    the rollers, with an operator gate beside the console.

Placement: Site4 (all Stage 3 clearance zones, lanes and props respected);
nothing types a world coordinate.
"""

from __future__ import annotations

import math
from functools import lru_cache

from ..geom import Prism, clip_halfplane, clean_polygon
from ..kit import railing
from ..plan import PropInstance, placed_aabb
from ..propkit import PB, casters, front_profile, side_profile
from .s3_exhaust import DYNO_DECK, DYNO_W, dyno_bay
from .s4_site import Site4

TUBE = 0.3                 # roll-cage tube (square section)


# --------------------------------------------------------------------------
# 2D bar helpers (members in an axis plane, clipped to the faces they meet)
# --------------------------------------------------------------------------
def _unit2(a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    return (dx / n, dy / n)


def bar2d(p0, p1, t: float, clips=()) -> list[tuple[float, float]]:
    """Quad of width t around segment p0-p1 (extended by t at both ends), then
    clipped by half-planes [(point, normal)] keeping (p - point).normal <= 0."""
    d = _unit2(p0, p1)
    n = (-d[1], d[0])
    a = (p0[0] - d[0] * t, p0[1] - d[1] * t)
    b = (p1[0] + d[0] * t, p1[1] + d[1] * t)
    h = t / 2
    poly = [(a[0] + n[0] * h, a[1] + n[1] * h), (a[0] - n[0] * h, a[1] - n[1] * h),
            (b[0] - n[0] * h, b[1] - n[1] * h), (b[0] + n[0] * h, b[1] + n[1] * h)]
    for q, m in clips:
        poly = clip_halfplane(poly, q, m)
    return clean_polygon(poly)


def mitre_polyline(pts, t: float, clips=()) -> list[list[tuple[float, float]]]:
    """Bands of width t along an open polyline, mitred at interior vertices
    (neighbours share the bisector face) and cut square at both ends."""
    out = []
    last = len(pts) - 2
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        d = _unit2(a, b)
        cl = list(clips)
        if i == 0:
            cl.append((a, (-d[0], -d[1])))
        if i == last:
            cl.append((b, d))
        poly = bar2d(a, b, t, cl)
        for v, own_far, nb in ((a, b, pts[i - 1] if i > 0 else None), (b, a, pts[i + 2] if i < last else None)):
            if nb is None:
                continue
            u = _unit2(v, own_far)
            w = _unit2(v, nb)
            bis = (u[0] + w[0], u[1] + w[1])
            bl = math.hypot(*bis)
            if bl < 1e-9:
                continue
            bis = (bis[0] / bl, bis[1] / bl)
            k = w[0] * bis[0] + w[1] * bis[1]
            m = (w[0] - k * bis[0], w[1] - k * bis[1])
            poly = clip_halfplane(poly, v, m)
        out.append(clean_polygon(poly))
    return out


def _hoop(W: float, z0: float, h: float, c: float):
    """Hoop centreline in the (x, z) plane: legs at +-W from z0, chamfered top at z0 + h."""
    return [(-W, z0), (-W, z0 + h - c), (-W + c, z0 + h), (W - c, z0 + h), (W, z0 + h - c), (W, z0)]


# --------------------------------------------------------------------------
# Window-tint station (Paint wing)
# --------------------------------------------------------------------------
@lru_cache(maxsize=None)
def tint_cut_table():
    """Film cutting table: 8 x 3.5 top at 3.4, lower shelf, three film rolls on
    a dispenser frame behind the top, a pulled film sheet + cutting mat on top."""
    pb = PB("TintCutTable", "bench")
    F, T, R, Fm, Mt, K = (pb.piece("Frame", "M_Steel_Dark"), pb.piece("Top", "M_Plastic_White"),
                          pb.piece("Rolls", "M_Film_Roll", "None"), pb.piece("Film", "M_Tint_20", "None"),
                          pb.piece("Mat", "M_Paint_Green", "None"), pb.piece("Knife", "M_Chrome", "None"))
    hw, hd = 4.0, 1.75
    for sx in (-1, 1):
        for sy in (-1, 1):
            xa, xb = sorted((sx * hw, sx * (hw - 0.3)))
            ya, yb = sorted((sy * hd, sy * (hd - 0.3)))
            pb.box(F, xa, ya, 0.0, xb, yb, 3.2)                              # legs
    pb.box(F, -hw + 0.3, -hd + 0.3, 0.8, hw - 0.3, hd - 0.3, 0.95)          # shelf
    pb.box(T, -hw, -hd, 3.2, hw, hd, 3.4)                                    # top
    # dispenser frame behind the top: uprights + crossbar, rolls between the uprights
    yb0, yb1 = hd, hd + 0.3
    for sx in (-1, 1):
        xa, xb = sorted((sx * (hw - 0.3), sx * hw))
        pb.box(F, xa, yb0, 0.0, xb, yb1, 6.0)
    pb.box(F, -hw + 0.3, yb0, 5.8, hw - 0.3, yb1, 6.0)
    for z in (4.0, 4.7, 5.4):
        pb.cyl(R, (0.0, (yb0 + yb1) / 2, z), 0.3, 2 * (hw - 0.3), "x", n=8)
    pb.box(Fm, -3.4, -1.3, 3.4, 1.8, hd, 3.42)                              # sheet pulled from a roll
    pb.box(Mt, 2.1, -1.5, 3.4, 3.8, 1.5, 3.42)                              # cutting mat
    pb.box(K, 2.6, -0.4, 3.42, 3.4, -0.25, 3.5)                              # knife
    return pb.build()


@lru_cache(maxsize=None)
def tint_test_rack():
    """Freestanding tint comparison rack: 4 test panes (VLT 50/35/20/5) between
    steel rails, LED header, weighted base. Readable from both sides."""
    pb = PB("TintTestRack", "display")
    Fr, L = pb.piece("Frame", "M_Steel_Dark"), pb.piece("LED", "M_Light_Emissive", "None")
    panes = [pb.piece(f"Pane{v}", f"M_Tint_{v}", "Box") for v in (50, 35, 20, 5)]
    pb.box(Fr, -3.2, -1.0, 0.0, 3.2, 1.0, 0.3)                               # base
    for sx in (-1, 1):
        xa, xb = sorted((sx * 2.8, sx * 3.1))
        pb.box(Fr, xa, -0.15, 0.3, xb, 0.15, 5.3)                            # posts
    pb.box(Fr, -2.8, -0.15, 1.5, 2.8, 0.15, 1.7)                             # bottom rail
    pb.box(Fr, -2.8, -0.15, 4.9, 2.8, 0.15, 5.3)                             # top rail (header)
    w = (5.6 - 3 * 0.2) / 4
    x = -2.8
    for k, pc in enumerate(panes):
        pb.box(pc, x, -0.05, 1.7, x + w, 0.05, 4.9)
        x += w
        if k < 3:
            pb.box(Fr, x, -0.1, 1.7, x + 0.2, 0.1, 4.9)                     # mullions
            x += 0.2
    for sy in (-1, 1):                                                       # LED strips on both header faces
        ya, yb = sorted((sy * 0.15, sy * 0.25))
        pb.box(L, -2.6, ya, 5.0, 2.6, yb, 5.2)
    return pb.build()


@lru_cache(maxsize=None)
def tint_tool_cart():
    """Heat-gun / squeegee station: rolling cabinet with a pegboard riser,
    two heat guns, three squeegees, a spray bottle and a knife."""
    pb = PB("TintToolCart", "cart")
    Cs, B, Tp, Pg, Hg, Sq, Bt, K = (pb.piece("Casters", "M_Steel_Dark"), pb.piece("Body", "M_Steel_Red"),
                                    pb.piece("Top", "M_Steel_Plate"), pb.piece("Board", "M_Pegboard"),
                                    pb.piece("HeatGuns", "M_Paint_Orange", "None"),
                                    pb.piece("Squeegees", "M_Paint_Blue", "None"),
                                    pb.piece("Bottle", "M_Plastic_White", "None"),
                                    pb.piece("Tools", "M_Plastic_Dark", "None"))
    casters(pb, Cs, -1.6, -1.0, 1.6, 1.0)
    pb.box(B, -1.6, -1.0, 0.4, 1.6, 1.0, 2.8)
    pb.box(Tp, -1.7, -1.1, 2.8, 1.7, 1.1, 3.0)
    pb.box(Pg, -1.6, 0.8, 3.0, 1.6, 1.0, 5.4)                                # riser board at the back
    yf = 0.8
    for x in (-1.1, -0.1):                                                   # heat guns hung on the board
        pb.box(Hg, x - 0.2, yf - 0.5, 4.3, x + 0.2, yf, 5.0)                 # body
        pb.box(Hg, x - 0.15, yf - 0.4, 3.7, x + 0.15, yf - 0.1, 4.3)         # grip
        pb.cyl(K, (x, yf - 0.25, 5.2), 0.12, 0.4, "z", n=8)                  # nozzle
    for k, x in enumerate((0.6, 1.0, 1.4)):                                  # squeegees (blade up)
        pb.add(Sq, front_profile([(x - 0.15, 3.6), (x + 0.15, 3.6), (x + 0.18, 4.3 + 0.1 * k), (x - 0.18, 4.3 + 0.1 * k)],
                                 yf - 0.06, yf))
    pb.cyl(Bt, (1.1, -0.4, 3.45), 0.22, 0.9, "z", n=8)                       # spray bottle
    pb.box(K, 1.0, -0.5, 3.9, 1.2, -0.3, 4.2)                                # trigger head
    pb.box(K, -1.2, -0.7, 3.0, -0.2, -0.5, 3.08)                             # knife on the top
    return pb.build()


# --------------------------------------------------------------------------
# Roll cages (Engine wing)
# --------------------------------------------------------------------------
def _cage(pb: PB, tube: str, *, W: float, z0: float, h: float, yF: float, yM: float, stay: float) -> None:
    """6-point cage on a base at z0: front + main hoop (x-z plane), roof rails,
    door bars + diagonals (y-z plane), main-hoop diagonal, dash bar, rear stays."""
    t = TUBE
    c = 0.9
    for y in (yF, yM):                                                       # hoops
        for poly in mitre_polyline(_hoop(W, z0, h, c), t):
            pb.add(tube, front_profile(poly, y - t / 2, y + t / 2))
    xr = W - c - 0.5                                                         # roof rails (on the flat hoop tops)
    for sx in (-1, 1):
        xa, xb = sorted((sx * (xr - t / 2), sx * (xr + t / 2)))
        pb.box(tube, xa, yF + t / 2, z0 + h - t / 2, xb, yM - t / 2, z0 + h + t / 2)
    zb = z0 + 1.2                                                            # door bars + diagonal above them
    for sx in (-1, 1):
        xa, xb = sorted((sx * (W - t / 2), sx * (W + t / 2)))
        pb.box(tube, xa, yF + t / 2, zb - t / 2, xb, yM - t / 2, zb + t / 2)
        d = bar2d((yF, zb), (yM, z0 + h - c - 0.3), t,
                  [((yF + t / 2, 0.0), (-1.0, 0.0)), ((yM - t / 2, 0.0), (1.0, 0.0)), ((0.0, zb + t / 2), (0.0, -1.0))])
        pb.add(tube, side_profile(d, xa, xb))
        s = bar2d((yM, z0 + h - c - 0.3), (yM + stay, z0), t,                # rear stays down to the base
                  [((yM + t / 2, 0.0), (-1.0, 0.0)), ((0.0, z0), (0.0, -1.0))])
        pb.add(tube, side_profile(s, xa, xb))
    md = bar2d((-W, z0 + 0.3), (W, z0 + h - c - 0.6), t,                     # main hoop diagonal
               [((-W + t / 2, 0.0), (-1.0, 0.0)), ((W - t / 2, 0.0), (1.0, 0.0)), ((0.0, z0), (0.0, -1.0))])
    pb.add(tube, front_profile(md, yM - t / 2, yM + t / 2))
    pb.box(tube, -W + t / 2, yF - t / 2, z0 + 2.6 - t / 2, W - t / 2, yF + t / 2, z0 + 2.6 + t / 2)   # dash bar


@lru_cache(maxsize=None)
def roll_cage_display():
    """Full 6-point roll cage on a lit plinth (car interior footprint)."""
    pb = PB("RollCageDisplay", "cage")
    P, Tb, L = pb.piece("Plinth", "M_Plastic_Dark"), pb.piece("Tubes", "M_Steel_Tube", "Precise"), \
        pb.piece("LED", "M_Neon_Purple", "None")
    z0 = 0.5
    yF, yM, stay = -4.5, 1.5, 4.5
    pb.box(P, -4.5, -6.5, 0.0, 4.5, 7.0, z0)
    pb.box(L, -4.3, -6.6, 0.15, 4.3, -6.5, 0.35)                             # front kick LED
    _cage(pb, Tb, W=2.8, z0=z0, h=4.0, yF=yF, yM=yM, stay=stay)
    return pb.build()


@lru_cache(maxsize=None)
def roll_cage_jig():
    """Fabrication jig: fixture table, a main hoop in red jig blocks, loose tubes."""
    pb = PB("RollCageJig", "cage")
    F, Tp, Tb, J = (pb.piece("Frame", "M_Steel_Dark"), pb.piece("Top", "M_Steel_Plate"),
                    pb.piece("Tubes", "M_Steel_Tube", "Precise"), pb.piece("JigBlocks", "M_Steel_Red"))
    hw, hd, top = 5.0, 2.5, 3.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            xa, xb = sorted((sx * hw, sx * (hw - 0.4)))
            ya, yb = sorted((sy * hd, sy * (hd - 0.4)))
            pb.box(F, xa, ya, 0.0, xb, yb, top - 0.2)
    pb.box(F, -hw + 0.4, -hd + 0.4, 0.6, hw - 0.4, hd - 0.4, 0.8)
    pb.box(Tp, -hw, -hd, top - 0.2, hw, hd, top)
    W, t = 2.6, TUBE
    for poly in mitre_polyline(_hoop(W, top, 3.6, 0.9), t):
        pb.add(Tb, front_profile(poly, 0.5 - t / 2, 0.5 + t / 2))
    for sx in (-1, 1):
        xa, xb = sorted((sx * (W + t / 2), sx * (W + t / 2 + 0.5)))
        pb.box(J, xa, 0.1, top, xb, 0.9, top + 0.7)                          # jig blocks beside the legs
    for k in range(3):                                                       # loose tubes
        y = -2.1 + 0.5 * k
        pb.box(Tb, -4.2, y, top, 2.0, y + t, top + t)
    return pb.build()


# --------------------------------------------------------------------------
# Dyno safety fence (Exhaust wing)
# --------------------------------------------------------------------------
FENCE_H = 4.0
FENCE_SIDE = DYNO_W / 2 + 1.0          # |local x| of the fence line (1 stud beside the platform)
GATE_W = 3.0


@lru_cache(maxsize=None)
def dyno_fence(y0: float, y1: float, gate_y: float):
    """U-shaped safety railing in the DYNO's local frame (car runs along +Y):
    sides at x = +-FENCE_SIDE from y0 (platform start) to y1, end rail at y1,
    open at y0 (drive-in end); operator gate on the +X side centred at gate_y."""
    pb = PB(f"DynoFence{int(round(y1 - y0))}", "fence", note="open at the drive-in end; gate on the console side")
    St, M = pb.piece("Railing", "M_Paint_Yellow", "Precise"), pb.piece("Mesh", "M_Fence_Mesh", "Box")
    x = FENCE_SIDE
    g0, g1 = gate_y - GATE_W / 2, gate_y + GATE_W / 2
    runs = [[(x, y0), (x, g0)], [(x, g1), (x, y1), (-x, y1), (-x, y0)]]
    for pts in runs:
        steel, mesh = railing(pts, 0.0, height=FENCE_H, spacing=4.0, post=0.3, rail_h=0.25, mid_z=2.0, toe_h=0.4,
                              glass_spans=[(-1e9, 1e9)])
        pb.add(St, steel)
        pb.add(M, mesh)
    return pb.build()


def _to_local(inst: PropInstance, x: float, y: float):
    a = math.radians(inst.yaw)
    dx, dy = x - inst.position[0], y - inst.position[1]
    return (dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a))


def _fence(site: Site4) -> None:
    room = "Exhaust"
    for dyno in [i for i in site.prev.props if i.prop == "DynoBay"]:
        near = [i for i in site.prev.props if i.room == room and i.prop in ("DynoFan", "DynoConsole")]
        end = DYNO_DECK[1]
        gate = 0.0
        for i in near:
            (x0, y0, _), (x1, y1, _) = placed_aabb(site.prev.prop_defs[i.prop], i)
            ys = [_to_local(dyno, x, y)[1] for x in (x0, x1) for y in (y0, y1)]
            xs = [_to_local(dyno, x, y)[0] for x in (x0, x1) for y in (y0, y1)]
            if i.prop == "DynoFan":
                end = max(end, max(ys))
            elif min(xs) > 0:
                gate = (min(ys) + max(ys)) / 2                                # console beside the +X side
        d = dyno_fence(DYNO_DECK[0], round(end + 1.0, 2), round(gate, 2))
        site.place_fine(d, room, dyno.position, dyno.yaw, exact=True,
                        props=(("host", dyno.name), ("note", "open toward the bay door")))


def build(site: Site4) -> None:
    # ---- Paint: window-tint station (table, then rack + cart beside it) --------
    room = "Paint"
    x0, y0, x1, y1 = site.inner[room]
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    table = site.place_near_fine(tint_cut_table(), room, (cx + 6.0, cy - 24.0), (0.0, 90.0, 180.0, 270.0),
                                 radius=30.0, props=(("prompt", "Choose Window Tint"),))
    if table:
        tx, ty = table.position[:2]
        site.place_near_fine(tint_test_rack(), room, (tx + 9.0, ty), (90.0, 0.0), radius=12.0,
                             props=(("prompt", "Compare Tint Shades"),))
        site.place_near_fine(tint_tool_cart(), room, (tx - 7.0, ty), (0.0, 90.0, 180.0, 270.0), radius=12.0)
    # ---- Engine: roll-cage display + jig ------------------------------------------
    room = "Engine"
    x0, y0, x1, y1 = site.inner[room]
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    site.place_near_fine(roll_cage_display(), room, (cx - 12.0, cy + 6.0), (0.0, 90.0, 270.0), radius=26.0,
                         props=(("prompt", "Inspect Roll Cage"),))
    site.place_near_fine(roll_cage_jig(), room, (cx + 10.0, cy - 12.0), (0.0, 90.0, 180.0), radius=26.0,
                         props=(("prompt", "Order Custom Cage"),))
    # ---- Exhaust: dyno safety fence ----------------------------------------------------
    _fence(site)


__all__ = ["tint_cut_table", "tint_test_rack", "tint_tool_cart", "roll_cage_display", "roll_cage_jig",
           "dyno_fence", "bar2d", "mitre_polyline", "Prism"]
