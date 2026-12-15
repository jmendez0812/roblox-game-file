"""Prop building toolkit (Stage 3+). Pure Python, local prop frame.

A prop is authored in its LOCAL frame (see plan.PropDef): origin on the floor
at the footprint centre, back toward +Y (wall side), front toward -Y.
`PB` collects convex prisms per material piece and returns a PropDef.

Cylinders are n-gon prisms whose `a` is the APOTHEM (flat-to-centre). With
n % 4 == 0 the polygon has flat faces at +-a on both profile axes, so a
cylinder lying on a shelf, standing on a deck or hung against a board TOUCHES
it along a face instead of a knife edge — exact contact, no overlap, which is
what the validator's no-overlap rule needs.
"""

from __future__ import annotations

import math

from .geom import Prism, Vec2, Vec3
from .plan import PropDef, PropPiece

EPS_GAP = 0.0   # parts that should touch are placed exactly face to face


# --------------------------------------------------------------------------
# primitive shapes (world/local agnostic)
# --------------------------------------------------------------------------
def box(x0, y0, z0, x1, y1, z1) -> Prism:
    x0, x1 = sorted((x0, x1))
    y0, y1 = sorted((y0, y1))
    z0, z1 = sorted((z0, z1))
    return Prism.box((x0, y0, z0), (x1, y1, z1))


def boxc(cx, cy, cz, sx, sy, sz) -> Prism:
    return Prism.box((cx - sx / 2, cy - sy / 2, cz - sz / 2), (cx + sx / 2, cy + sy / 2, cz + sz / 2))


def ngon(n: int, a: float, cu: float = 0.0, cv: float = 0.0) -> list[Vec2]:
    """Regular n-gon with apothem a about (cu, cv); flat edges at +-a (n % 4 == 0)."""
    r = a / math.cos(math.pi / n)
    off = math.pi / n
    return [(cu + r * math.cos(off + 2 * math.pi * k / n), cv + r * math.sin(off + 2 * math.pi * k / n))
            for k in range(n)]


def cyl(c: Vec3, a: float, length: float, axis: str = "z", n: int = 12) -> Prism:
    """Cylinder (n-gon prism) centred at c, apothem a, along axis x|y|z."""
    cx, cy, cz = c
    h = length / 2
    if axis == "z":
        return Prism.extrude(ngon(n, a, cx, cy), "xy", cz - h, cz + h)
    if axis == "y":
        return Prism.extrude(ngon(n, a, cx, cz), "xz", cy - h, cy + h)
    if axis == "x":
        return Prism.extrude(ngon(n, a, cy, cz), "yz", cx - h, cx + h)
    raise ValueError(axis)


def ring(c: Vec3, a_in: float, a_out: float, thick: float, axis: str = "y", n: int = 8,
         arc: tuple[int, int] | None = None) -> list[Prism]:
    """Flat n-gon ring (steering wheel, fender arch) as n trapezoids sharing radial
    edges. arc=(k0, k1) keeps only segments k0..k1-1 (k counted CCW from +u)."""
    cx, cy, cz = c
    ri, ro = a_in / math.cos(math.pi / n), a_out / math.cos(math.pi / n)
    off = math.pi / n
    out = []
    ks = range(n) if arc is None else range(arc[0], arc[1])
    for k in ks:
        t0, t1 = off + 2 * math.pi * k / n, off + 2 * math.pi * (k + 1) / n
        q = [(ri * math.cos(t0), ri * math.sin(t0)), (ro * math.cos(t0), ro * math.sin(t0)),
             (ro * math.cos(t1), ro * math.sin(t1)), (ri * math.cos(t1), ri * math.sin(t1))]
        h = thick / 2
        if axis == "y":
            out.append(Prism.extrude([(cx + u, cz + v) for u, v in q], "xz", cy - h, cy + h))
        elif axis == "x":
            out.append(Prism.extrude([(cy + u, cz + v) for u, v in q], "yz", cx - h, cx + h))
        else:
            out.append(Prism.extrude([(cx + u, cy + v) for u, v in q], "xy", cz - h, cz + h))
    return out


def side_profile(pts_yz: list[Vec2], x0: float, x1: float) -> Prism:
    """Convex profile drawn in the (y, z) side view, extruded along x."""
    return Prism.extrude(pts_yz, "yz", x0, x1)


def front_profile(pts_xz: list[Vec2], y0: float, y1: float) -> Prism:
    """Convex profile drawn in the (x, z) front view, extruded along y."""
    return Prism.extrude(pts_xz, "xz", y0, y1)


def plan_profile(pts_xy: list[Vec2], z0: float, z1: float) -> Prism:
    return Prism.extrude(pts_xy, "xy", z0, z1)


# --------------------------------------------------------------------------
# prop builder
# --------------------------------------------------------------------------
class PB:
    """Collects prisms per material piece. Pieces with the same material are
    allowed (e.g. two red pieces with different collision), suffixes unique."""

    def __init__(self, name: str, kind: str, note: str = ""):
        self.name, self.kind, self.note = name, kind, note
        self._pieces: dict[str, tuple[str, str, list[Prism]]] = {}

    def piece(self, suffix: str, material: str, collision: str = "Box") -> str:
        if suffix in self._pieces:
            if self._pieces[suffix][0] != material:
                raise ValueError(f"{self.name}: piece {suffix} already uses {self._pieces[suffix][0]}")
            return suffix
        self._pieces[suffix] = (material, collision, [])
        return suffix

    def add(self, suffix: str, *prisms) -> None:
        for p in prisms:
            if isinstance(p, (list, tuple)):
                self._pieces[suffix][2].extend(p)
            else:
                self._pieces[suffix][2].append(p)

    def box(self, suffix: str, x0, y0, z0, x1, y1, z1) -> None:
        self.add(suffix, box(x0, y0, z0, x1, y1, z1))

    def cyl(self, suffix: str, c: Vec3, a: float, length: float, axis: str = "z", n: int = 12) -> None:
        self.add(suffix, cyl(c, a, length, axis, n))

    def build(self) -> PropDef:
        pieces = tuple(PropPiece(sfx, mat, tuple(ps), col) for sfx, (mat, col, ps) in self._pieces.items() if ps)
        return PropDef(self.name, self.kind, pieces, self.note)


# --------------------------------------------------------------------------
# reusable sub-assemblies (all in the local prop frame, back at +y)
# --------------------------------------------------------------------------
def shelving(pb: PB, w: float, d: float, h: float, deck_z: list[float], *, upright: str, deck: str,
             beam: str | None = None, led: str | None = None, post: float = 0.3, deck_t: float = 0.2,
             beam_h: float = 0.4) -> tuple[float, float, float, float]:
    """Boltless rack: 4 uprights, decks at deck_z (deck BOTTOM heights), a back
    beam under each raised deck and an LED strip (or a front beam) under its
    front edge. Returns the clear deck area (x0, y0, x1, y1); deck tops are
    z + deck_t."""
    x0, x1, y0, y1 = -w / 2, w / 2, -d / 2, d / 2
    for xa, xb in ((x0, x0 + post), (x1 - post, x1)):
        for ya, yb in ((y0, y0 + post), (y1 - post, y1)):
            pb.box(upright, xa, ya, 0.0, xb, yb, h)
    ix0, ix1 = x0 + post, x1 - post
    for z in deck_z:
        pb.box(deck, ix0, y0, z, ix1, y1, z + deck_t)
        if z - beam_h > 1e-6:
            pb.box(beam or upright, ix0, y1 - 0.25, z - beam_h, ix1, y1, z)
            if led:
                pb.box(led, ix0 + 0.1, y0, z - 0.15, ix1 - 0.1, y0 + 0.15, z)
            elif beam:
                pb.box(beam, ix0, y0, z - beam_h, ix1, y0 + 0.25, z)
    return (ix0, y0, ix1, y1)


def wall_board(pb: PB, w: float, z0: float, z1: float, *, board: str, trim: str, led: str | None = None,
               t: float = 0.2) -> float:
    """Wall-mounted board, back face on local y = +t/2 (put the instance so it
    touches the wall), dark trim around the front, optional LED strip under the
    top trim. Returns the y of the board's FRONT face (items hang in front of it)."""
    y0, y1 = -t / 2, t / 2
    pb.box(board, -w / 2, y0, z0, w / 2, y1, z1)
    tf = y0 - 0.15
    tr = 0.3
    pb.box(trim, -w / 2, tf, z1 - tr, w / 2, y0, z1)                    # top
    pb.box(trim, -w / 2, tf, z0, w / 2, y0, z0 + tr)                    # bottom
    pb.box(trim, -w / 2, tf, z0 + tr, -w / 2 + tr, y0, z1 - tr)         # sides
    pb.box(trim, w / 2 - tr, tf, z0 + tr, w / 2, y0, z1 - tr)
    if led:
        pb.box(led, -w / 2 + tr + 0.1, y0 - 0.1, z1 - tr - 0.15, w / 2 - tr - 0.1, y0, z1 - tr)
    return y0


def casters(pb: PB, piece: str, x0: float, y0: float, x1: float, y1: float, h: float = 0.4, s: float = 0.35) -> None:
    """Four caster blocks under a rolling cabinet footprint."""
    for xa in (x0, x1 - s):
        for ya in (y0, y1 - s):
            pb.box(piece, xa, ya, 0.0, xa + s, ya + s, h)


def wheel(pb: PB, c: Vec3, a: float, width: float, *, tire: str, rim: str, cap: str | None = None,
          axis: str = "y", rim_ratio: float = 0.7) -> None:
    """Tyre + rim face (+ centre cap) on the FRONT (-axis) side of the tyre."""
    cx, cy, cz = c
    pb.cyl(tire, c, a, width, axis)
    if axis == "y":
        f = cy - width / 2
        pb.cyl(rim, (cx, f - 0.05, cz), a * rim_ratio, 0.1, "y")
        if cap:
            pb.cyl(cap, (cx, f - 0.15, cz), a * 0.22, 0.1, "y", n=8)
    elif axis == "x":
        f = cx - width / 2
        pb.cyl(rim, (f - 0.05, cy, cz), a * rim_ratio, 0.1, "x")
        if cap:
            pb.cyl(cap, (f - 0.15, cy, cz), a * 0.22, 0.1, "x", n=8)
    else:
        f = cz + width / 2
        pb.cyl(rim, (cx, cy, f + 0.05), a * rim_ratio, 0.1, "z")
        if cap:
            pb.cyl(cap, (cx, cy, f + 0.15), a * 0.22, 0.1, "z", n=8)


def yaw_for_back(nx: float, ny: float) -> float:
    """Yaw (deg) that turns local +Y (the back) toward world direction (nx, ny)."""
    return (math.degrees(math.atan2(ny, nx)) - 90.0) % 360.0


def yaw_for_front(fx: float, fy: float) -> float:
    """Yaw (deg) that turns local -Y (the front) toward world direction (fx, fy)."""
    return (math.degrees(math.atan2(fy, fx)) + 90.0) % 360.0
