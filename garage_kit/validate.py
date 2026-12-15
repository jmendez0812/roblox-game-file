"""Plan validation. Pure Python. Run: python tools/validate.py

Errors = must fix before building. Warnings = review.
"""

from __future__ import annotations

from itertools import combinations

from .config import FINE_GRID, GRID, MATERIALS, ROBLOX_MAX_PART_SIZE, ROBLOX_MAX_TRIS_PER_MESH, STAGE_TRI_BUDGET
from .plan import Box, Plan
from .walls import EPS

NON_SOLID_KINDS = {"pivot", "marker_strip"}   # allowed to sit inside/on other solids
SKIP_BOTTOM_KINDS = {"floor", "column", "gate_post", "marker_strip"}  # bottom face never visible -> not built


def _snapped(v: float, step: float) -> bool:
    return abs(v / step - round(v / step)) < 1e-6


def _overlap_volume(a: Box, b: Box) -> float:
    vol = 1.0
    for i in range(3):
        d = min(a.max[i], b.max[i]) - max(a.min[i], b.min[i])
        if d <= EPS:
            return 0.0
        vol *= d
    return vol


def estimate_tris(plan: Plan) -> dict[str, int]:
    tris: dict[str, int] = {}
    for b in plan.boxes:
        tris[b.name] = 10 if b.kind in SKIP_BOTTOM_KINDS else 12
    for w in plan.walls:
        tris[w.name] = 2 * len(w.quads())
    return tris


def validate(plan: Plan) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warns: list[str] = []

    # ---- rooms ------------------------------------------------------------
    for r in plan.rooms:
        if not all(_snapped(v, GRID) for v in r.rect):
            errors.append(f"Room {r.id}: rect {r.rect} is not on the {GRID:g}-stud grid")
        if r.floor_material not in MATERIALS:
            errors.append(f"Room {r.id}: unknown material {r.floor_material}")
    for a, b in combinations(plan.rooms, 2):
        ax0, ay0, ax1, ay1 = a.rect
        bx0, by0, bx1, by1 = b.rect
        if min(ax1, bx1) - max(ax0, bx0) > EPS and min(ay1, by1) - max(ay0, by0) > EPS:
            errors.append(f"Rooms {a.id} and {b.id} overlap")

    # ---- walls & openings ---------------------------------------------------
    for w in plan.walls:
        s = w.spec
        if not all(_snapped(v, GRID) for v in (*s.a, *s.b)):
            errors.append(f"Wall {w.id}: end points {s.a} -> {s.b} not on the {GRID:g}-stud grid")
        if s.material not in MATERIALS:
            errors.append(f"Wall {w.id}: unknown material {s.material}")
        ops = list(s.openings)
        for o in ops:
            u0, u1 = w.opening_u(o)
            tag = f"Wall {w.id} {o.kind}@{o.at:g}"
            if not (_snapped(o.at, FINE_GRID) and _snapped(o.width, FINE_GRID) and _snapped(o.height, FINE_GRID)):
                warns.append(f"{tag}: position/size not on the {FINE_GRID:g}-stud fine grid")
            if u0 < 1.0 - EPS or u1 > w.length - 1.0 + EPS:
                errors.append(f"{tag}: must leave >= 1 stud of wall at each end (span {u0:g}..{u1:g} of {w.length:g})")
            if o.top > s.height - 1.0 + EPS:
                errors.append(f"{tag}: top {o.top:g} leaves < 1 stud lintel under wall height {s.height:g}")
            if o.sill < 0:
                errors.append(f"{tag}: negative sill")
        for a, b in combinations(ops, 2):
            au, bu = w.opening_u(a), w.opening_u(b)
            if min(au[1], bu[1]) - max(au[0], bu[0]) > -1.0 + EPS and min(a.top, b.top) - max(a.sill, b.sill) > EPS:
                errors.append(f"Wall {w.id}: openings at {a.at:g} and {b.at:g} overlap or leave < 1 stud pier")

    # ---- columns must not block openings -------------------------------------
    cols = [b for b in plan.boxes if b.kind == "column"]
    for w in plan.walls:
        (mn, mx) = w.aabb()
        i = 0 if w.axis == "x" else 1          # along-wall axis index
        j = 1 - i                              # across-wall axis index
        for c in cols:
            # column touching or inside the wall slab (within 0.6 studs of a face)
            if c.max[j] < mn[j] - 0.6 or c.min[j] > mx[j] + 0.6:
                continue
            for o in w.spec.openings:
                lo, hi = o.at - o.width / 2, o.at + o.width / 2
                if min(hi, c.max[i]) - max(lo, c.min[i]) > EPS and c.min[2] < o.top:
                    errors.append(f"Column {c.name} blocks {w.id} {o.kind}@{o.at:g}")

    # ---- solids must not overlap (z-fighting / buried faces) -----------------
    solids = [b for b in plan.solid_boxes() if b.kind not in NON_SOLID_KINDS]
    for a, b in combinations(solids, 2):
        v = _overlap_volume(a, b)
        if v > 1e-4:
            errors.append(f"Overlap {v:.3g} st^3: {a.name} x {b.name}")

    # ---- names, materials, sizes --------------------------------------------
    names = [b.name for b in plan.boxes] + [w.name for w in plan.walls] + [m.name for m in plan.markers]
    dup = sorted({n for n in names if names.count(n) > 1})
    if dup:
        errors.append(f"Duplicate object names: {dup}")
    for b in plan.solid_boxes():
        if b.material not in MATERIALS:
            errors.append(f"{b.name}: unknown material {b.material}")
        if max(b.size) > ROBLOX_MAX_PART_SIZE:
            errors.append(f"{b.name}: size {b.size} exceeds Roblox max part size {ROBLOX_MAX_PART_SIZE:g}")
        if min(b.size) <= 0:
            errors.append(f"{b.name}: non-positive size {b.size}")

    # ---- triangle budgets ------------------------------------------------------
    tris = estimate_tris(plan)
    for name, t in tris.items():
        if t > ROBLOX_MAX_TRIS_PER_MESH:
            errors.append(f"{name}: ~{t} tris exceeds Roblox per-mesh cap {ROBLOX_MAX_TRIS_PER_MESH}")
    total = sum(tris.values())
    budget = STAGE_TRI_BUDGET.get(plan.stage)
    if budget and total > budget:
        warns.append(f"Stage {plan.stage} total ~{total} tris exceeds soft budget {budget}")

    return errors, warns
