"""Plan validation. Pure Python. Run: python tools/validate.py

Errors = must fix before building. Warnings = review.
"""

from __future__ import annotations

from itertools import combinations

from .config import (CLEARANCE, FINE_GRID, GRID, MATERIALS, ROBLOX_MAX_PART_SIZE, ROBLOX_MAX_TRIS_PER_MESH,
                     STAGE_TRI_BUDGET)
from .geom import OVERLAP_TOL, aabb_overlap, penetration
from .plan import Box, Plan, placed_aabb, placed_parts
from .walls import EPS

# Allowed to sit inside other solids. (Floor paint / marker strips ARE checked:
# two coplanar strips overlapping each other is exactly what z-fights.)
NON_SOLID_KINDS = {"pivot"}
COLLISIONS = {"Box", "Hull", "Precise", "None"}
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
    for a in plan.assemblies:
        tris[a.name] = a.tri_count()
    for inst in plan.props:                    # rendered tris: every instance counts
        d = plan.prop_defs[inst.prop]
        for pc in d.pieces:
            tris[f"{inst.name}_{pc.suffix}"] = pc.tri_count()
    return tris


def prop_mesh_tris(plan: Plan) -> dict[str, int]:
    """Unique (shared) prop meshes: PM_<Def>_<Piece> -> tris. Instances reuse these."""
    return {f"PM_{d.name}_{pc.suffix}": pc.tri_count() for d in plan.prop_defs.values() for pc in d.pieces}


def _rect_gap(a, b) -> float:
    """Signed 2D gap between two (x0, y0, x1, y1) rects (< 0: they overlap)."""
    return max(a[0] - b[2], b[0] - a[2], a[1] - b[3], b[1] - a[3])


def find_clearance_violations(plan: Plan) -> list[str]:
    """Prop parts below head height that stand in a CLR_* zone or within
    CLEARANCE['lane'] of an LNE_* floor lane (2D; floor paint is never blocked)."""
    head = CLEARANCE["head"]
    zones = []
    for m in plan.markers:
        if m.kind == "clearance":
            x, y, _ = m.position
            zones.append((m.name, (x - m.size[0] / 2, y - m.size[1] / 2, x + m.size[0] / 2, y + m.size[1] / 2),
                          m.size[2]))
    lanes = []
    for a in plan.assemblies:
        if a.name.startswith("LNE_"):
            for p in a.parts:
                mn, mx = p.aabb()
                lanes.append((a.name, (mn[0], mn[1], mx[0], mx[1])))
    out = []
    for inst in plan.props:
        d = plan.prop_defs[inst.prop]
        (bx0, by0, bz0), (bx1, by1, _) = placed_aabb(d, inst)
        if bz0 >= head:
            continue
        box2 = (bx0, by0, bx1, by1)
        near_z = [z for z in zones if _rect_gap(box2, z[1]) < -OVERLAP_TOL]
        near_l = [ln for ln in lanes if _rect_gap(box2, ln[1]) < CLEARANCE["lane"] - OVERLAP_TOL]
        if not near_z and not near_l:
            continue
        hit_z, hit_l = set(), set()
        for _, p in placed_parts(d, inst):
            (x0, y0, z0), (x1, y1, _) = p.aabb()
            r = (x0, y0, x1, y1)
            for name, zr, zh in near_z:
                if z0 < zh and _rect_gap(r, zr) < -OVERLAP_TOL:
                    hit_z.add(name)
            if z0 < head:
                for name, lr in near_l:
                    if _rect_gap(r, lr) < CLEARANCE["lane"] - OVERLAP_TOL:
                        hit_l.add(name)
        out += [f"{inst.name} stands in clearance zone {z}" for z in sorted(hit_z)]
        out += [f"{inst.name} is within {CLEARANCE['lane']:g} studs of floor lane {ln}" for ln in sorted(hit_l)]
    return out


def find_overlaps(plan: Plan) -> list[tuple[str, str, float]]:
    """All pairs of solids that share positive volume: [(name_a, name_b, depth)].
    Broad phase: sweep-and-prune on X over AABBs. Narrow phase: exact AABB test
    for two axis-aligned boxes, separating-axis test for anything else."""
    items = []
    for name, kind, prism in plan.solids():
        if kind in NON_SOLID_KINDS:
            continue
        items.append((prism.aabb(), name, prism, prism.is_axis_box()))
    items.sort(key=lambda t: t[0][0][0])
    out = []
    active: list = []
    for it in items:
        bb = it[0]
        active = [a for a in active if a[0][1][0] > bb[0][0] + OVERLAP_TOL]
        for a in active:
            if not aabb_overlap(a[0], bb):
                continue
            if a[3] and it[3]:
                depth = min(min(a[0][1][i], bb[1][i]) - max(a[0][0][i], bb[0][i]) for i in range(3))
            else:
                depth = penetration(a[2], it[2])
            if depth > OVERLAP_TOL:
                out.append((a[1], it[1], depth))
        active.append(it)
    return out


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
    for a, b, depth in find_overlaps(plan):
        errors.append(f"Overlap {depth:.3g} st deep: {a} x {b}")

    # ---- props keep doors, walkways, drive paths, spawn and lanes clear ------
    errors += find_clearance_violations(plan)

    # ---- props: definitions, metadata, placement ----------------------------
    rooms = {r.id: r for r in plan.rooms}
    for d in plan.prop_defs.values():
        if not d.pieces:
            errors.append(f"Prop {d.name}: no pieces")
        sfx = [pc.suffix for pc in d.pieces]
        if len(set(sfx)) != len(sfx):
            errors.append(f"Prop {d.name}: duplicate piece suffixes {sfx}")
        for pc in d.pieces:
            if pc.material not in MATERIALS:
                errors.append(f"Prop {d.name}/{pc.suffix}: unknown material {pc.material}")
            if pc.collision not in COLLISIONS:
                errors.append(f"Prop {d.name}/{pc.suffix}: collision {pc.collision!r} not in {sorted(COLLISIONS)}")
            if not pc.parts:
                errors.append(f"Prop {d.name}/{pc.suffix}: piece has no parts")
        mn, mx = d.aabb()
        if mn[2] < -OVERLAP_TOL:
            errors.append(f"Prop {d.name}: reaches below its floor origin (z {mn[2]:g})")
        if not any(pc.collide for pc in d.pieces):
            warns.append(f"Prop {d.name}: no colliding piece (players walk through it)")
    used = {i.prop for i in plan.props}
    for name in sorted(set(plan.prop_defs) - used):
        warns.append(f"Prop {name}: defined but never placed")
    for inst in plan.props:
        if inst.prop not in plan.prop_defs:
            errors.append(f"{inst.name}: unknown prop {inst.prop}")
            continue
        if not inst.name.startswith("PRP_"):
            errors.append(f"{inst.name}: prop instance names must start with PRP_")
        if abs(inst.yaw / 90.0 - round(inst.yaw / 90.0)) > 1e-9:
            warns.append(f"{inst.name}: yaw {inst.yaw:g} is not a multiple of 90 (Roblox proxy box is approximate)")
        r = rooms.get(inst.room)
        if r is None:
            errors.append(f"{inst.name}: unknown room {inst.room}")
            continue
        (x0, y0, _), (x1, y1, _) = placed_aabb(plan.prop_defs[inst.prop], inst)
        rx0, ry0, rx1, ry1 = r.rect
        if x0 < rx0 - EPS or y0 < ry0 - EPS or x1 > rx1 + EPS or y1 > ry1 + EPS:
            errors.append(f"{inst.name}: footprint leaves room {inst.room}")

    # ---- names, materials, sizes --------------------------------------------
    names = [b.name for b in plan.boxes] + [w.name for w in plan.walls] + [m.name for m in plan.markers] \
        + [a.name for a in plan.assemblies] + [i.name for i in plan.props]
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
    for a in plan.assemblies:
        if a.material not in MATERIALS:
            errors.append(f"{a.name}: unknown material {a.material}")
        if not a.parts:
            errors.append(f"{a.name}: assembly has no parts")
            continue
        mn, mx = a.aabb()
        if max(q - p for p, q in zip(mn, mx)) > ROBLOX_MAX_PART_SIZE:
            errors.append(f"{a.name}: extent exceeds Roblox max part size {ROBLOX_MAX_PART_SIZE:g}")
        if not a.name[:4].rstrip("_").isupper() or "_" not in a.name:
            errors.append(f"{a.name}: name must follow PREFIX_Area_Detail")

    # ---- triangle budgets ------------------------------------------------------
    tris = estimate_tris(plan)
    for name, t in prop_mesh_tris(plan).items():
        if t > ROBLOX_MAX_TRIS_PER_MESH:
            errors.append(f"{name}: ~{t} tris exceeds Roblox per-mesh cap {ROBLOX_MAX_TRIS_PER_MESH}")
    for name, t in tris.items():
        if t > ROBLOX_MAX_TRIS_PER_MESH:
            errors.append(f"{name}: ~{t} tris exceeds Roblox per-mesh cap {ROBLOX_MAX_TRIS_PER_MESH}")
    total = sum(tris.values())
    budget = STAGE_TRI_BUDGET.get(plan.stage)
    if budget and total > budget:
        warns.append(f"Stage {plan.stage} total ~{total} tris exceeds soft budget {budget}")

    return errors, warns
