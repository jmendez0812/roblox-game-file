"""Stage 4 — simplified collision proxies (COL_<Room>_<Def>_NN in Blender / Roblox).

For every prop definition with enough colliding parts (lifts, shelving, racks,
the dyno, hero cars, cages, the fence ...) build a handful of boxes (+ the
wedge-shaped ramps, kept exact so cars can still drive up them) in the prop's
LOCAL frame:

  1. every colliding part -> its AABB (axis boxes stay exact; n-gon cylinders,
     sloped members etc. become their box); triangular side profiles (ramps)
     are kept as wedges; dressing pieces (collision "None") are ignored;
  2. tiny parts (< 0.35 studs in every direction) are dropped;
  3. boxes are merged greedily while the merged box stays >= 90 % solid, so
     real gaps (a lift's drive-through between its posts, a dyno roller well,
     a shelf's open bays) survive;
  4. boxes inside another box are dropped.

Proxies are not solids (they overlap their visuals on purpose): the validator
only checks they stay inside the prop's bounds and are low-poly. In Roblox the
proxy collides and the visual MeshParts get CanCollide = false (GarageSetup).
"""

from __future__ import annotations

from ..geom import Prism
from ..plan import PropDef

MIN_PARTS = 6          # props with fewer colliding parts keep their per-piece collision
FILL = 0.90            # merged box must be at least this solid
TINY = 0.35
MAX_BOXES = 40


def _vol(b) -> float:
    return max(0.0, b[1][0] - b[0][0]) * max(0.0, b[1][1] - b[0][1]) * max(0.0, b[1][2] - b[0][2])


def _union(a, b):
    return (tuple(min(a[0][i], b[0][i]) for i in range(3)), tuple(max(a[1][i], b[1][i]) for i in range(3)))


def _inter(a, b) -> float:
    d = [min(a[1][i], b[1][i]) - max(a[0][i], b[0][i]) for i in range(3)]
    return d[0] * d[1] * d[2] if all(x > 0 for x in d) else 0.0


def _contains(a, b, tol=1e-6) -> bool:
    return all(a[0][i] <= b[0][i] + tol and a[1][i] >= b[1][i] - tol for i in range(3))


def proxy_for(d: PropDef) -> tuple[Prism, ...]:
    """Collision proxy prisms (local frame) for a prop def, or () if it doesn't need one."""
    parts = [p for pc in d.pieces if pc.collide for p in pc.parts]
    if len(parts) < MIN_PARTS:
        return ()
    boxes: list[tuple[tuple, tuple, float]] = []          # (min, max, solid volume)
    wedges: list[Prism] = []
    for p in parts:
        mn, mx = p.aabb()
        if max(mx[i] - mn[i] for i in range(3)) < TINY:
            continue
        if len(p.profile) == 3 and abs(p.axis[2]) < 1e-9:    # side-profile triangle = ramp / slope
            wedges.append(p)
            continue
        boxes.append((mn, mx, p.volume() if p.is_axis_box() else _vol((mn, mx))))
    # greedy merge, best (most solid) pair first
    changed = True
    while changed and len(boxes) > 1:
        changed = False
        best = None
        for i in range(len(boxes)):
            for j in range(i + 1, len(boxes)):
                a, b = boxes[i], boxes[j]
                u = _union((a[0], a[1]), (b[0], b[1]))
                solid = a[2] + b[2] - _inter((a[0], a[1]), (b[0], b[1]))
                vu = _vol(u)
                fill = solid / vu if vu > 0 else 1.0
                if fill >= FILL and (best is None or fill > best[0]):
                    best = (fill, i, j, u, solid)
        if best:
            _, i, j, u, solid = best
            boxes = [b for k, b in enumerate(boxes) if k not in (i, j)] + [(u[0], u[1], solid)]
            changed = True
    boxes.sort(key=lambda b: -_vol((b[0], b[1])))
    kept: list = []
    for b in boxes:
        if not any(_contains((k[0], k[1]), (b[0], b[1])) for k in kept):
            kept.append(b)
    kept = kept[:MAX_BOXES]
    return tuple(Prism.box(b[0], b[1]) for b in kept) + tuple(wedges)


def build(defs: dict[str, PropDef]) -> dict[str, tuple[Prism, ...]]:
    out = {}
    for name, d in sorted(defs.items()):
        px = proxy_for(d)
        if px:
            out[name] = px
    return out


def proxy_hint(prisms: tuple[Prism, ...]) -> str:
    """Roblox CollisionFidelity for the COL_ mesh: Box for one box, Hull for one
    convex prism, PreciseConvexDecomposition otherwise."""
    if len(prisms) == 1:
        return "Box" if prisms[0].is_axis_box() else "Hull"
    return "Precise"
