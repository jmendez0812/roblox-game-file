"""Render a dimensioned floor plan SVG from the plan (no Blender needed).

  python tools/plan_svg.py            -> docs/plans/stage<N>_plan.svg

Viewable on GitHub (including mobile). North / track side is at the top.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from garage_kit.config import CLEARANCE, LANE_COLORS, MATERIALS  # noqa: E402
from garage_kit.geom import convex_hull  # noqa: E402
from garage_kit.plan import placed_parts  # noqa: E402
from garage_kit.stages import LATEST, build_plan  # noqa: E402

KIND_FILL = {"lobby": "#2b2e33", "wing": "#33373d", "concourse": "#3b3f45", "exterior": "#1f2023"}
OPENING_COLOR = {
    "track_exit": "#ffc400", "bay_door": "#ff8a3d", "showroom": "#56ccf2", "walk_door": "#ffffff",
    "entry": "#6fcf97", "window": "#9ad0ff", "storefront": "#9ad0ff",
}


def esc(t: str) -> str:
    return t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


# Stage 2+ layers: (assembly kinds, style). Drawn as top-view footprints.
FLOOR_KINDS = {"floor_marking"}
UPPER_LAYERS = [
    ({"deck", "stair"}, 'fill="#bb6bd9" fill-opacity="0.45" stroke="#d9a3ee" stroke-width="0.15"'),
    ({"mezz_structure"}, 'fill="#7a4d8f"'),
    ({"railing"}, 'fill="#f0d0ff"'),
    ({"glazing_frame", "booth_frame"}, 'fill="#cfd8e3"'),
    ({"glass"}, 'fill="#9ad0ff" fill-opacity="0.8"'),
    ({"door_frame"}, 'fill="#ff8a3d"'),
    ({"door_curtain"}, 'fill="#ffb27a"'),
]
CEILING_LAYERS = [
    ({"truss"}, 'fill="none" stroke="#555b66" stroke-width="0.3" stroke-dasharray="4 2"'),
    ({"light_frame"}, 'fill="#e8f4ff" fill-opacity="0.35"'),
]


def _footprints(plan, kinds):
    for a in plan.assemblies:
        if a.kind in kinds:
            for p in a.parts:
                yield a, convex_hull([(v[0], v[1]) for v in p.vertices()])


def _poly(pts, Y, style) -> str:
    d = " ".join(f"{x:.2f},{Y(y):.2f}" for x, y in pts)
    return f'<polygon points="{d}" {style}/>'


def generate(stage: int = LATEST) -> str:
    plan = build_plan(stage)
    solids = plan.solid_boxes()
    xs = [b.min[0] for b in solids] + [b.max[0] for b in solids]
    ys = [b.min[1] for b in solids] + [b.max[1] for b in solids]
    pad = 26
    x0, x1 = min(xs) - pad, max(xs) + pad
    y0, y1 = min(ys) - pad, max(ys) + pad + 10
    W, H = x1 - x0, y1 - y0
    Y = lambda y: y1 - y + y0  # noqa: E731  flip: north up (svg y grows down)
    o: list[str] = []
    a = o.append
    a(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x0:g} {y0:g} {W:g} {H:g}" '
      f'width="{W * 4:g}" height="{H * 4:g}" font-family="Helvetica,Arial,sans-serif">')
    a(f'<rect x="{x0:g}" y="{y0:g}" width="{W:g}" height="{H:g}" fill="#15161a"/>')

    # grid every 24 studs
    g = 24
    gx = int(x0 // g) * g
    while gx <= x1:
        a(f'<line x1="{gx}" y1="{y0:g}" x2="{gx}" y2="{y1:g}" stroke="#23252b" stroke-width="0.3"/>')
        gx += g
    gy = int(y0 // g) * g
    while gy <= y1:
        a(f'<line x1="{x0:g}" y1="{Y(gy):g}" x2="{x1:g}" y2="{Y(gy):g}" stroke="#23252b" stroke-width="0.3"/>')
        gy += g

    # rooms
    for r in plan.rooms:
        rx0, ry0, rx1, ry1 = r.rect
        lane = LANE_COLORS.get(r.id, "#888")
        a(f'<rect x="{rx0:g}" y="{Y(ry1):g}" width="{rx1 - rx0:g}" height="{ry1 - ry0:g}" '
          f'fill="{KIND_FILL[r.kind]}" stroke="{lane}" stroke-width="0.6" stroke-dasharray="3 2"/>')
        cx, cy = r.center
        words = r.name.replace(", ", ",|").replace(" & ", " &|").split("|")
        lines = []
        for wd in words:
            if lines and len(lines[-1]) + len(wd) < 16:
                lines[-1] += " " + wd.strip()
            else:
                lines.append(wd.strip())
        fs = 4.2
        top = Y(cy) - (len(lines) - 1) * fs * 0.6
        if any(m.kind == "anchor" and abs(m.position[0] - cx) < 1 and abs(m.position[1] - cy) < 1
               for m in plan.markers):
            top -= 12
        for i, ln in enumerate(lines):
            a(f'<text x="{cx:g}" y="{top + i * fs * 1.2:g}" font-size="{fs}" fill="{lane}" '
              f'text-anchor="middle" font-weight="bold">{esc(ln)}</text>')
        sx, sy = r.size
        hh = f", h {r.height:g}" if r.height else ""
        a(f'<text x="{cx:g}" y="{top + len(lines) * fs * 1.2 + 1:g}" font-size="3" fill="#9aa0a6" '
          f'text-anchor="middle">{sx:g} x {sy:g}{hh}</text>')

    # stage 2+: floor paint (lanes, hazards, slot lines, arrows)
    for asmb, hull in _footprints(plan, FLOOR_KINDS):
        a(_poly(hull, Y, f'fill="{MATERIALS[asmb.material]["plan"]}"'))

    # slots + reserves
    for m in plan.markers:
        if m.kind in ("slot", "reserve"):
            mx, my, _ = m.position
            sx, sy, _ = m.size
            col = "#6b7280" if m.kind == "slot" else "#bb6bd9"
            a(f'<rect x="{mx - sx / 2:g}" y="{Y(my + sy / 2):g}" width="{sx:g}" height="{sy:g}" fill="none" '
              f'stroke="{col}" stroke-width="0.4" stroke-dasharray="1.5 1.5"/>')
        if m.kind == "reserve":
            dh = dict(m.props).get("deck_height")
            deck = f" (deck +{dh})" if dh else ""
            a(f'<text x="{m.position[0]:g}" y="{Y(m.position[1]) + 1:g}" font-size="3" fill="#bb6bd9" '
              f'text-anchor="middle">{esc(m.name)}{deck}</text>')

    # stage 3+: clearance zones (dashed green) and prop footprints, low parts first
    for m in plan.markers:
        if m.kind == "clearance":
            mx, my, _ = m.position
            sx, sy, _ = m.size
            a(f'<rect x="{mx - sx / 2:g}" y="{Y(my + sy / 2):g}" width="{sx:g}" height="{sy:g}" fill="#27ae60" '
              f'fill-opacity="0.07" stroke="#3ddc84" stroke-width="0.25" stroke-dasharray="1 1"/>')
    parts = []
    for inst in plan.props:
        for pc, p in placed_parts(plan.prop_defs[inst.prop], inst):
            mn, mx = p.aabb()
            if (mx[0] - mn[0]) * (mx[1] - mn[1]) < 0.1:
                continue                                      # sub-pixel detail
            parts.append((mx[2], MATERIALS[pc.material]["plan"], p))
    for _, col, p in sorted(parts, key=lambda t: t[0]):
        hull = convex_hull([(v[0], v[1]) for v in p.vertices()])
        d = " ".join(f"{x:.1f},{Y(y):.1f}" for x, y in hull)
        a(f'<polygon points="{d}" fill="{col}"/>')

    # solids (floors excluded)
    for b in solids:
        if b.kind in ("floor", "pivot"):
            continue
        fill = MATERIALS[b.material]["plan"]
        if b.kind == "wall_piece":
            fill = "#d7d9dd"
        elif b.kind == "column":
            fill = "#000"
        elif b.kind == "truss_placeholder":
            a(f'<line x1="{b.min[0]:g}" y1="{Y(b.center[1]):g}" x2="{b.max[0]:g}" y2="{Y(b.center[1]):g}" '
              f'stroke="#555b66" stroke-width="0.4" stroke-dasharray="4 2"/>')
            continue
        a(f'<rect x="{b.min[0]:g}" y="{Y(b.max[1]):g}" width="{b.size[0]:g}" height="{b.size[1]:g}" fill="{fill}"/>')

    # openings (over walls)
    for wl in plan.walls:
        for op in wl.spec.openings:
            u0, u1 = op.at - op.width / 2, op.at + op.width / 2
            col = OPENING_COLOR.get(op.kind, "#fff")
            if wl.axis == "x":
                a(f'<rect x="{u0:g}" y="{Y(wl.c + wl.t / 2):g}" width="{op.width:g}" height="{wl.t:g}" fill="{col}"/>')
            else:
                a(f'<rect x="{wl.c - wl.t / 2:g}" y="{Y(u1):g}" width="{wl.t:g}" height="{op.width:g}" fill="{col}"/>')

    # stage 2+: ceiling (trusses, lights) faint, then mezzanine/glass/doors on top
    for kinds, style in CEILING_LAYERS + UPPER_LAYERS:
        for asmb, hull in _footprints(plan, kinds):
            a(_poly(hull, Y, style))

    # stage 4: signs (wall boards in their LED colour, hanging boards outlined) + spawn pads
    hanging = {sg.name for sg in plan.signs if sg.kind == "hanging"}
    for asmb, hull in _footprints(plan, {"sign_frame", "sign_glow", "sign_arrow"}):
        base = asmb.name.rsplit("_", 1)[0]
        if base in hanging:
            if asmb.kind == "sign_frame":
                a(_poly(hull, Y, 'fill="none" stroke="#ff4fd8" stroke-width="0.35" stroke-dasharray="1.2 0.8"'))
            continue
        col = "#2a2d33" if asmb.kind == "sign_frame" else MATERIALS[asmb.material]["plan"]
        a(_poly(hull, Y, f'fill="{col}"'))
    for sg in plan.signs:
        if sg.kind == "hanging":
            a(f'<text x="{sg.center[0]:g}" y="{Y(sg.center[1]) - 1.2:g}" font-size="2.2" fill="#ff4fd8" '
              f'text-anchor="middle">{esc(sg.text)}</text>')
    if plan.signs:
        cw, cl, _ = CLEARANCE["car"]
        for m in plan.markers:
            if not m.name.startswith("ANC_CarSpawn_"):
                continue
            mx, my, _ = m.position
            fx, fy = m.forward[0], m.forward[1]
            ex, ey = abs(fx) * cl + abs(fy) * cw, abs(fy) * cl + abs(fx) * cw
            a(f'<rect x="{mx - ex / 2:g}" y="{Y(my + ey / 2):g}" width="{ex:g}" height="{ey:g}" fill="#14d9c5" '
              f'fill-opacity="0.12" stroke="#14d9c5" stroke-width="0.4"/>')

    # anchors
    for m in plan.markers:
        if m.kind != "anchor":
            continue
        mx, my, _ = m.position
        fx, fy, _ = m.forward
        L = 10
        a(f'<line x1="{mx:g}" y1="{Y(my):g}" x2="{mx + fx * L:g}" y2="{Y(my + fy * L):g}" stroke="#00ff8c" '
          f'stroke-width="1"/>')
        a(f'<circle cx="{mx:g}" cy="{Y(my):g}" r="1.6" fill="#00ff8c"/>')
        if m.name.startswith("ANC_CarSpawn_"):
            a(f'<text x="{mx:g}" y="{Y(my) + 4.5:g}" font-size="2.6" fill="#14d9c5" text-anchor="middle">'
              f'spawn {esc(m.name.rsplit("_", 2)[-2] + m.name.rsplit("_", 1)[-1])}</text>')
            continue
        a(f'<text x="{mx + 3:g}" y="{Y(my) + 5:g}" font-size="3" fill="#00ff8c">{esc(m.name)}</text>')

    # axis ticks
    for t in range(int(x0 // 48) * 48, int(x1) + 1, 48):
        if x0 + 4 < t < x1 - 4:
            a(f'<text x="{t}" y="{y1 - 3:g}" font-size="3" fill="#6b7280" text-anchor="middle">x {t}</text>')
    for t in range(int(y0 // 48) * 48, int(y1) + 1, 48):
        if y0 + 6 < Y(t) < y1 - 6:
            a(f'<text x="{x0 + 2:g}" y="{Y(t) + 1:g}" font-size="3" fill="#6b7280">y {t}</text>')

    # title + legend
    a(f'<text x="{x0 + 4:g}" y="{y0 + 8:g}" font-size="6" fill="#e5e7eb" font-weight="bold">'
      f'Motorsport Garage — Stage {plan.stage} plan (studs, north/track ↑)</text>')
    lx, ly = x1 - 60, y0 + 5
    for i, (k, c) in enumerate(OPENING_COLOR.items()):
        a(f'<rect x="{lx:g}" y="{ly + i * 4:g}" width="5" height="2.4" fill="{c}"/>')
        a(f'<text x="{lx + 7:g}" y="{ly + i * 4 + 2.2:g}" font-size="2.8" fill="#cbd5e1">{k}</text>')
    lanes = [x for x in plan.assemblies if x.name.startswith("LNE_")]
    if lanes:
        lx, ly = x0 + 4, y0 + (26 if plan.signs else 22)
        a(f'<text x="{lx:g}" y="{ly - 2:g}" font-size="3" fill="#e5e7eb" font-weight="bold">Lanes</text>')
        for i, ln in enumerate(lanes):
            col = MATERIALS[ln.material]["plan"]
            a(f'<rect x="{lx:g}" y="{ly + i * 4:g}" width="5" height="2.4" fill="{col}"/>')
            a(f'<text x="{lx + 7:g}" y="{ly + i * 4 + 2.2:g}" font-size="2.8" fill="#cbd5e1">'
              f'{esc(dict(ln.props)["name"])}</text>')
        a(f'<text x="{x0 + 4:g}" y="{y0 + 13:g}" font-size="2.8" fill="#d9a3ee">purple = mezzanine +18 / '
          f'catwalk / stair · orange = roll-up doors · light blue = glass · faint = trusses &amp; lights '
          f'(roof not drawn)</text>')
    if plan.props:
        a(f'<text x="{x0 + 4:g}" y="{y0 + 17:g}" font-size="2.8" fill="#3ddc84">dashed green = CLR_ clearance '
          f'zones (doors, walk-throughs, drive-out paths, spawn, booth) · {len(plan.props)} props from '
          f'{len(plan.prop_defs)} shared defs, top view in material colours</text>')
    if plan.signs:
        n_hang = len(hanging)
        a(f'<text x="{x0 + 4:g}" y="{y0 + 21:g}" font-size="2.8" fill="#14d9c5">teal = ANC_CarSpawn_ player '
          f'car pads (car envelope) · {len(plan.signs) - n_hang} wall/floor signs in LED colour · '
          f'pink dashed = {n_hang} hanging arrow boards (bottom +{CLEARANCE["vehicle"]:g}) · '
          f'{len(plan.collision)} COL_ proxy defs</text>')
    a("</svg>")
    return "\n".join(o) + "\n"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--stage", type=int, default=None, help="one stage (default: every implemented stage)")
    args = ap.parse_args()
    from garage_kit.stages import STAGES
    for n in ([args.stage] if args.stage else sorted(STAGES)):
        out = ROOT / "docs" / "plans" / f"stage{n}_plan.svg"
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(generate(n), encoding="utf-8", newline="\n")
        print(f"wrote {out.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
