"""Stage 2 — lobby roof, steel trusses + purlins, wing flat roofs.

Lobby roof: shallow pitch, ridge along Y. The roof UNDERSIDE is the line
through the eaves (outer wall face, H_LOBBY) and the ridge (RIDGE_Z):
    zs(x) = H + k * (x_out - |x|),   k = (RIDGE_Z - H) / x_out
Purlins hang below it (top flush with zs), truss top chords below the
purlins, so every member touches its neighbour without overlapping.
"""

from __future__ import annotations

from ..config import GROUPS_S2
from ..geom import Prism
from ..kit import merge_cells, rect_box
from .s2_site import Site, asm

G = GROUPS_S2

RIDGE_Z = 54.0          # roof underside at the ridge (eaves are at the lobby wall top, 44)
ROOF_T = 1.0            # roof deck thickness (vertical)
EAVE_OVERHANG = 2.0     # beyond the lobby side walls' outer faces (x)
GABLE_OVERHANG = 2.0    # beyond the lobby end walls' outer faces (y)
SKYLIGHT = (8.0, 20.0)  # |x| band of glass skylight on each roof slope (daylight strip, ref 01/03)

PURLIN_H, PURLIN_W, PURLIN_STEP = 1.0, 0.6, 8.0
CHORD_H, CHORD_T = 1.0, 1.0      # chord depth (z) and thickness (y)
WEB_W, WEB_T = 0.6, 0.6          # web member width (x) and thickness (y)
PANEL = 8.0                      # truss panel length
MIN_WEB = 2.0                    # skip verticals shorter than this near the heels


class LobbyRoof:
    def __init__(self, site: Site):
        self.s = site
        self.H = site.H
        self.x_out = site.x_out
        self.k = (RIDGE_Z - self.H) / self.x_out

    def zs(self, x: float) -> float:
        """Roof underside height at x."""
        return self.H + self.k * (self.x_out - abs(x))


def _lobby_roof(site: Site, R: LobbyRoof):
    deck, glass = [], []
    ylo, yhi = -(site.y_out + GABLE_OVERHANG), site.y_out + GABLE_OVERHANG
    edge = site.x_out + EAVE_OVERHANG
    bands = [(0.0, SKYLIGHT[0], deck), (SKYLIGHT[0], SKYLIGHT[1], glass), (SKYLIGHT[1], edge, deck)]
    for s in (-1, 1):
        for a, b, out in bands:
            pts = [(s * a, R.zs(a)), (s * b, R.zs(b)), (s * b, R.zs(b) + ROOF_T), (s * a, R.zs(a) + ROOF_T)]
            out.append(Prism.extrude(pts, "xz", ylo, yhi))
    # gable infill on the end walls + eave slivers on the side walls (close the
    # gap between the flat wall tops and the sloped roof underside)
    infill = []
    for wid in ("Lobby_N", "Lobby_S"):
        w = site.walls[wid]
        infill.append(Prism.extrude([(-site.x_out, R.H), (site.x_out, R.H), (0.0, RIDGE_Z)], "xz",
                                    w.c - w.t / 2, w.c + w.t / 2))
    for wid, s in (("Lobby_W", -1), ("Lobby_E", 1)):
        w = site.walls[wid]
        infill.append(Prism.extrude([(s * site.x_in, R.H), (s * site.x_out, R.H), (s * site.x_in, R.zs(site.x_in))],
                                    "xz", w.lo, w.hi))
    return [
        asm("ROF_Lobby_Deck", G["roof"], "M_Roof_Metal", deck, kind="roof"),
        asm("ROF_Lobby_Skylights", G["roof"], "M_Glass", glass, kind="roof_glass"),
        asm("ROF_Lobby_GableInfill", G["roof"], "M_Wall_Panel", infill, kind="roof_infill"),
    ]


def _truss(name: str, y: float, x0: float, x1: float, z_seat: float, R: LobbyRoof):
    zb = z_seat + CHORD_H                                     # top of bottom chord
    tt = lambda x: R.zs(x) - PURLIN_H                         # noqa: E731  top-chord top
    tb = lambda x: R.zs(x) - PURLIN_H - CHORD_H               # noqa: E731  top-chord bottom
    xa = R.x_out - (zb + PURLIN_H + CHORD_H - R.H) / R.k      # heel: top chord lands on bottom chord
    c0, c1 = y - CHORD_T / 2, y + CHORD_T / 2
    w0, w1 = y - WEB_T / 2, y + WEB_T / 2
    h = WEB_W / 2
    parts = [Prism.box((x0, c0, z_seat), (x1, c1, zb))]
    for s in (-1, 1):
        parts.append(Prism.extrude([(0.0, tb(0)), (s * xa, zb), (s * xa, tt(xa)), (0.0, tt(0))], "xz", c0, c1))
    # king post (peaked top under the ridge)
    parts.append(Prism.extrude([(-h, zb), (h, zb), (h, tb(h)), (0.0, tb(0)), (-h, tb(-h))], "xz", w0, w1))
    verts = [0.0]
    x = PANEL
    while tb(x + h) - zb >= MIN_WEB and x + h < xa:
        verts.append(x)
        x += PANEL
    for s in (-1, 1):
        for vx in verts[1:]:
            a, b = s * (vx - h), s * (vx + h)
            parts.append(Prism.extrude([(a, zb), (b, zb), (b, tb(b)), (a, tb(a))], "xz", w0, w1))
        # Pratt diagonals: low on the inner post, high on the outer post
        for a, b in zip(verts, verts[1:]):
            xb0, xt1 = a + h, b - h
            run = xt1 - xb0
            rise = (tb(b) + tb(a)) / 2 - zb
            dw = min(WEB_W * (run ** 2 + rise ** 2) ** 0.5 / rise, run / 2.5)
            xb1, xt0 = xb0 + dw, xt1 - dw
            pts = [(s * xb0, zb), (s * xb1, zb), (s * xt1, tb(xt1)), (s * xt0, tb(xt0))]
            parts.append(Prism.extrude(pts, "xz", w0, w1))
    return asm(name, G["structure"], "M_Steel_Dark", parts, kind="truss"), xa


def _purlins(site: Site, R: LobbyRoof, xa: float):
    parts = []
    h = PURLIN_W / 2
    x = PURLIN_STEP / 4
    while x + h <= xa - 0.5:
        for s in (-1, 1):
            a, b = s * (x - h), s * (x + h)
            pts = [(a, R.zs(a) - PURLIN_H), (b, R.zs(b) - PURLIN_H), (b, R.zs(b)), (a, R.zs(a))]
            parts.append(Prism.extrude(pts, "xz", -site.y_in, site.y_in))
        x += PURLIN_STEP
    return asm("TRS_Lobby_Purlins", G["structure"], "M_Steel_Dark", parts, kind="purlin")


def _flat_roofs(site: Site):
    """Flat roof slab per wing / concourse room at its height. Coordinate-
    compressed grid over room edges + wall faces; each cell belongs to the
    room whose roof covers it (wall tops of equal height included), cells
    under taller walls are left for those walls."""
    rooms = [r for r in site.rooms.values() if r.kind in ("wing", "concourse")]
    walls = list(site.walls.values())
    xs, ys = set(), set()
    for r in site.rooms.values():
        xs |= {r.rect[0], r.rect[2]}
        ys |= {r.rect[1], r.rect[3]}
    for w in walls:
        (mn, mx) = w.aabb()
        xs |= {mn[0], mx[0]}
        ys |= {mn[1], mx[1]}
    xs, ys = sorted(xs), sorted(ys)
    owner = [[None] * (len(ys) - 1) for _ in range(len(xs) - 1)]
    for i in range(len(xs) - 1):
        cx = (xs[i] + xs[i + 1]) / 2
        for j in range(len(ys) - 1):
            cy = (ys[j] + ys[j + 1]) / 2
            inside = [w for w in walls if w.aabb()[0][0] < cx < w.aabb()[1][0] and w.aabb()[0][1] < cy < w.aabb()[1][1]]
            if inside:
                w = max(inside, key=lambda q: q.h)
                cands = [r for r in rooms if abs(r.height - w.h) < 1e-6 and
                         r.rect[0] - w.t / 2 < cx < r.rect[2] + w.t / 2 and r.rect[1] - w.t / 2 < cy < r.rect[3] + w.t / 2]
                cands.sort(key=lambda r: not (r.rect[0] < cx < r.rect[2] and r.rect[1] < cy < r.rect[3]))
                owner[i][j] = cands[0].id if cands else None
            else:
                r = site.room_at(cx, cy)
                owner[i][j] = r.id if r is not None and r in rooms else None
    out = []
    for r in rooms:
        solid = [[owner[i][j] == r.id for j in range(len(ys) - 1)] for i in range(len(xs) - 1)]
        rects = merge_cells(xs, ys, solid)
        out.append(asm(f"ROF_{r.id}", G["roof"], "M_Roof_Metal",
                       [rect_box(q, r.height, r.height + ROOF_T) for q in rects], kind="roof"))
    return out


def build(site: Site):
    R = LobbyRoof(site)
    assemblies = _lobby_roof(site, R)
    replaces = []
    xa = None
    for n, b in enumerate(site.truss_lines, start=1):
        t, xa = _truss(f"TRS_Lobby_{n:02d}", b.center[1], b.min[0], b.max[0], b.min[2], R)
        assemblies.append(t)
        replaces.append(b.name)
    assemblies.append(_purlins(site, R, xa))
    assemblies += _flat_roofs(site)
    return assemblies, replaces, R
