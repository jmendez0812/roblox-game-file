"""Reusable, backend-neutral building blocks for Stage 2+ (pure Python).

Everything returns lists of geom.Prism; the stage modules group them into
plan.Assembly objects (one material each). No coordinates are hard-coded
here — callers pass positions derived from the layout / earlier markers.
"""

from __future__ import annotations

import math

from .geom import Prism, Vec2, clean_polygon, clip_halfplane, clip_rect

# --------------------------------------------------------------------------
# rectangles
# --------------------------------------------------------------------------
Rect = tuple[float, float, float, float]   # x0, y0, x1, y1


def rect_minus(rect: Rect, holes: list[Rect]) -> list[Rect]:
    """Rectangle minus rectangular holes, as a few non-overlapping rectangles
    (coordinate-compressed grid + greedy merge, like the wall piece split)."""
    x0, y0, x1, y1 = rect
    hs = [(max(a, x0), max(b, y0), min(c, x1), min(d, y1)) for a, b, c, d in holes]
    hs = [h for h in hs if h[2] - h[0] > 1e-9 and h[3] - h[1] > 1e-9]
    xs = sorted({x0, x1, *[h[0] for h in hs], *[h[2] for h in hs]})
    ys = sorted({y0, y1, *[h[1] for h in hs], *[h[3] for h in hs]})
    solid = [[not any(h[0] < (xs[i] + xs[i + 1]) / 2 < h[2] and h[1] < (ys[j] + ys[j + 1]) / 2 < h[3] for h in hs)
              for j in range(len(ys) - 1)] for i in range(len(xs) - 1)]
    return merge_cells(xs, ys, solid)


def merge_cells(xs: list[float], ys: list[float], solid: list[list[bool]]) -> list[Rect]:
    """Greedy merge of solid grid cells (solid[i][j], x-interval i, y-interval j) into rectangles."""
    used = [[False] * (len(ys) - 1) for _ in range(len(xs) - 1)]
    out: list[Rect] = []
    for i in range(len(xs) - 1):
        for j in range(len(ys) - 1):
            if not solid[i][j] or used[i][j]:
                continue
            j1 = j
            while j1 + 1 < len(ys) - 1 and solid[i][j1 + 1] and not used[i][j1 + 1]:
                j1 += 1
            i1 = i
            while i1 + 1 < len(xs) - 1 and all(solid[i1 + 1][k] and not used[i1 + 1][k] for k in range(j, j1 + 1)):
                i1 += 1
            for a in range(i, i1 + 1):
                for b in range(j, j1 + 1):
                    used[a][b] = True
            out.append((xs[i], ys[j], xs[i1 + 1], ys[j1 + 1]))
    return out


def rect_box(r: Rect, z0: float, z1: float) -> Prism:
    return Prism.box((r[0], r[1], z0), (r[2], r[3], z1))


# --------------------------------------------------------------------------
# walls' local frame helper (u along the wall, v up, w across)
# --------------------------------------------------------------------------
class WallFrame:
    """Axis-aligned local frame on a wall line: u = along-wall world coordinate
    (x for an east-west wall, y for a north-south wall), v = height above
    base_z, w = signed offset from the wall centreline (world +y or +x)."""

    def __init__(self, axis: str, c: float, base_z: float = 0.0):
        self.axis, self.c, self.base_z = axis, c, base_z

    def box(self, u0, u1, v0, v1, w0, w1) -> Prism:
        u0, u1 = sorted((u0, u1))
        w0, w1 = sorted((w0, w1))
        z0, z1 = self.base_z + v0, self.base_z + v1
        if self.axis == "x":
            return Prism.box((u0, self.c + w0, z0), (u1, self.c + w1, z1))
        return Prism.box((self.c + w0, u0, z0), (self.c + w1, u1, z1))

    def profile_vw(self, pts_wv: list[Vec2], u0: float, u1: float) -> Prism:
        """Profile drawn in the (w, v) plane, extruded along the wall from u0 to u1."""
        if self.axis == "x":   # w -> y, extrude along x: plane yz
            return Prism.extrude([(self.c + w, self.base_z + v) for w, v in pts_wv], "yz", u0, u1)
        return Prism.extrude([(self.c + w, self.base_z + v) for w, v in pts_wv], "xz", u0, u1)


# --------------------------------------------------------------------------
# glazing grid (frame members + panes inside a rectangular hole)
# --------------------------------------------------------------------------
def glazing_grid(f: WallFrame, u0: float, u1: float, v0: float, v1: float, *, frame_w: float = 0.4,
                 frame_d: float = 0.8, glass_t: float = 0.2, max_pane: float = 8.0,
                 transom: float | None = None, door: tuple[float, float, float] | None = None,
                 sill: bool = True, jambs: bool = True) -> tuple[list[Prism], list[Prism]]:
    """Frame + glass for the rectangle u0..u1 x v0..v1 (w centred on the wall line).

    transom: height (v) of a horizontal bar in every glazed bay.
    door: (du0, du1, dh) — open doorway between du0..du1 (outer faces of its
          posts, which run down to v0) under a door head at dh; glass above.
    sill: frame bar along the bottom (skipped under the doorway).
    jambs: False when neighbouring frames already provide the end posts
           (head/sill still span u0..u1).
    Returns (frame, glass)."""
    fw, fd2, g2 = frame_w, frame_d / 2, glass_t / 2
    frame: list[Prism] = []
    glass: list[Prism] = []
    vb = v0 + fw if sill else v0
    ends = [u0 + fw / 2, u1 - fw / 2] if jambs else [u0 - fw / 2, u1 + fw / 2]
    door_posts = [door[0] + fw / 2, door[1] - fw / 2] if door else []
    fixed = sorted(set(ends + door_posts))

    def is_door(a, b):
        return door is not None and a >= door[0] - 1e-9 and b <= door[1] + 1e-9

    posts = []
    for a, b in zip(fixed, fixed[1:]):
        posts.append(a)
        if is_door(a - fw / 2, b + fw / 2):
            continue
        n = max(1, math.ceil((b - a - fw) / max_pane - 1e-9))
        posts += [a + (b - a) * k / n for k in range(1, n)]
    posts.append(fixed[-1])
    for m in posts:
        if not jambs and (abs(m - ends[0]) < 1e-9 or abs(m - ends[1]) < 1e-9):
            continue                                                       # provided by a neighbour
        bottom = v0 if any(abs(m - d) < 1e-9 for d in door_posts) else vb
        frame.append(f.box(m - fw / 2, m + fw / 2, bottom, v1 - fw, -fd2, fd2))
    frame.append(f.box(u0, u1, v1 - fw, v1, -fd2, fd2))                     # head
    if sill:
        spans = [(u0, door[0]), (door[1], u1)] if door else [(u0, u1)]
        for a, b in spans:
            if b - a > 1e-6:
                frame.append(f.box(a, b, v0, v0 + fw, -fd2, fd2))
    for a, b in zip(posts, posts[1:]):
        lo, hi = a + fw / 2, b - fw / 2
        bands = []
        if is_door(lo, hi):
            dh = door[2]
            frame.append(f.box(lo, hi, dh, dh + fw, -fd2, fd2))             # door head
            bands.append((dh + fw, v1 - fw))
        elif transom is not None and vb < transom < v1 - fw:
            frame.append(f.box(lo, hi, transom - fw / 2, transom + fw / 2, -fd2, fd2))
            bands += [(vb, transom - fw / 2), (transom + fw / 2, v1 - fw)]
        else:
            bands.append((vb, v1 - fw))
        for g0, g1 in bands:
            if g1 - g0 > 1e-6:
                glass.append(f.box(lo, hi, g0, g1, -g2, g2))
    return frame, glass


# --------------------------------------------------------------------------
# railings (axis-aligned polylines on a deck)
# --------------------------------------------------------------------------
def railing(points: list[Vec2], z: float, *, height: float = 3.5, spacing: float = 6.0, post: float = 0.4,
            rail_h: float = 0.3, mid_z: float = 1.8, toe_h: float = 0.5,
            glass_spans: list[tuple[float, float]] = ()) -> tuple[list[Prism], list[Prism]]:
    """Safety railing along an axis-aligned polyline whose points are POST
    CENTRES at deck height z. Posts at every vertex + every <= spacing; one
    continuous top rail per edge; mid rail + toe board between posts. Spans
    whose along-edge centre falls in glass_spans (world coord ranges along the
    edge axis) get a glass infill panel instead of the mid rail.
    Returns (steel, glass)."""
    p2 = post / 2
    steel: list[Prism] = []
    glass: list[Prism] = []
    post_top = z + height - rail_h
    done_posts: set[tuple[float, float]] = set()
    for e, (a, b) in enumerate(zip(points, points[1:])):
        horiz = abs(a[1] - b[1]) < 1e-9
        i = 0 if horiz else 1
        c = a[1] if horiz else a[0]
        lo, hi = sorted((a[i], b[i]))
        n = max(1, math.ceil((hi - lo) / spacing - 1e-9))
        ts = [lo + (hi - lo) * k / n for k in range(n + 1)]

        def bx(u0, u1, z0, z1, wid):
            if horiz:
                return Prism.box((u0, c - wid / 2, z0), (u1, c + wid / 2, z1))
            return Prism.box((c - wid / 2, u0, z0), (c + wid / 2, u1, z1))

        for t in ts:
            key = (round(t if horiz else c, 6), round(c if horiz else t, 6))
            if key in done_posts:
                continue
            done_posts.add(key)
            steel.append(bx(t - p2, t + p2, z, post_top, post))
        # top rail: first edge covers both end posts; later edges start after the shared corner post
        r0 = lo - p2
        r1 = hi + p2
        if e > 0:
            if (a[i] <= b[i]):
                r0 = lo + p2
            else:
                r1 = hi - p2
        steel.append(bx(r0, r1, post_top, post_top + rail_h, post))
        for t0, t1 in zip(ts, ts[1:]):
            s0, s1 = t0 + p2, t1 - p2
            steel.append(bx(s0, s1, z, z + toe_h, post * 0.5))                    # toe board
            mid = (t0 + t1) / 2
            if any(g0 <= mid <= g1 for g0, g1 in glass_spans):
                glass.append(bx(s0, s1, z + toe_h, post_top, 0.15))
            else:
                steel.append(bx(s0, s1, z + mid_z - 0.15, z + mid_z + 0.15, post * 0.6))
    return steel, glass


# --------------------------------------------------------------------------
# floor paint: filleted polyline strips, arrow heads, hazard stripes
# --------------------------------------------------------------------------
def _n(d):  # left normal
    return (-d[1], d[0])


def _u2(a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dy)
    return (dx / L, dy / L)


def path_strips(points: list[Vec2], radii: list[float], width: float, z0: float, z1: float,
                max_chord: float = 1.5) -> list[Prism]:
    """A painted strip of `width` following the polyline `points` with each
    interior corner rounded by radii[k] (tangent arcs). Straights become
    rectangles, arcs become trapezoids sharing their radial edges — no gaps,
    no overlaps."""
    assert len(radii) == len(points) - 2
    w2 = width / 2
    parts: list[Prism] = []

    def strip(a, b):
        d = _u2(a, b)
        n = _n(d)
        quad = [(a[0] + n[0] * w2, a[1] + n[1] * w2), (a[0] - n[0] * w2, a[1] - n[1] * w2),
                (b[0] - n[0] * w2, b[1] - n[1] * w2), (b[0] + n[0] * w2, b[1] + n[1] * w2)]
        parts.append(Prism.extrude(quad, "xy", z0, z1))

    cur = points[0]
    for k in range(1, len(points) - 1):
        p, r = points[k], radii[k - 1]
        din, dout = _u2(points[k - 1], p), _u2(p, points[k + 1])
        t_in = (p[0] - din[0] * r, p[1] - din[1] * r)
        t_out = (p[0] + dout[0] * r, p[1] + dout[1] * r)
        if math.hypot(t_in[0] - cur[0], t_in[1] - cur[1]) > 1e-6:
            strip(cur, t_in)
        left = din[0] * dout[1] - din[1] * dout[0] > 0
        nn = _n(din) if left else (-_n(din)[0], -_n(din)[1])
        cen = (t_in[0] + nn[0] * r, t_in[1] + nn[1] * r)
        a0 = math.atan2(t_in[1] - cen[1], t_in[0] - cen[0])
        a1 = math.atan2(t_out[1] - cen[1], t_out[0] - cen[0])
        sweep = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        segs = max(3, math.ceil(abs(sweep) * r / max_chord))
        for s in range(segs):
            b0, b1 = a0 + sweep * s / segs, a0 + sweep * (s + 1) / segs
            q = [(cen[0] + (r - w2) * math.cos(b0), cen[1] + (r - w2) * math.sin(b0)),
                 (cen[0] + (r + w2) * math.cos(b0), cen[1] + (r + w2) * math.sin(b0)),
                 (cen[0] + (r + w2) * math.cos(b1), cen[1] + (r + w2) * math.sin(b1)),
                 (cen[0] + (r - w2) * math.cos(b1), cen[1] + (r - w2) * math.sin(b1))]
            parts.append(Prism.extrude(q, "xy", z0, z1))
        cur = t_out
    strip(cur, points[-1])
    return parts


def arrow_head(base: Vec2, direction: Vec2, width: float, length: float, z0: float, z1: float) -> Prism:
    d = _u2((0, 0), direction)
    n = _n(d)
    return Prism.extrude([(base[0] + n[0] * width / 2, base[1] + n[1] * width / 2),
                          (base[0] - n[0] * width / 2, base[1] - n[1] * width / 2),
                          (base[0] + d[0] * length, base[1] + d[1] * length)], "xy", z0, z1)


def floor_arrow(tail: Vec2, direction: Vec2, z0: float, z1: float, *, shaft_len: float = 5.0,
                shaft_w: float = 1.2, head_w: float = 3.2, head_len: float = 2.6) -> list[Prism]:
    d = _u2((0, 0), direction)
    tip_base = (tail[0] + d[0] * shaft_len, tail[1] + d[1] * shaft_len)
    n = _n(d)
    h = shaft_w / 2
    shaft = Prism.extrude([(tail[0] + n[0] * h, tail[1] + n[1] * h), (tail[0] - n[0] * h, tail[1] - n[1] * h),
                           (tip_base[0] - n[0] * h, tip_base[1] - n[1] * h),
                           (tip_base[0] + n[0] * h, tip_base[1] + n[1] * h)], "xy", z0, z1)
    return [shaft, arrow_head(tip_base, d, head_w, head_len, z0, z1)]


def hazard_stripes(r: Rect, z0: float, z1: float, stripe: float = 1.2) -> tuple[list[Prism], list[Prism]]:
    """45-degree yellow/black stripes filling rectangle r. Returns (yellow, black)."""
    x0, y0, x1, y1 = r
    yellow, black = [], []
    total = (x1 - x0) + (y1 - y0)
    k = 0
    s = 0.0
    while s < total - 1e-9:
        poly = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        # keep  s <= (x - x0) + (y - y0) <= s + stripe
        poly = clip_halfplane(poly, (x0 + s, y0), (-1, -1))
        poly = clip_halfplane(poly, (x0 + s + stripe, y0), (1, 1))
        if len(poly) >= 3:
            (yellow if k % 2 == 0 else black).append(Prism.extrude(poly, "xy", z0, z1))
        s += stripe
        k += 1
    return yellow, black


def rect_outline(r: Rect, line: float, z0: float, z1: float) -> list[Prism]:
    """Four painted lines just inside rectangle r (long sides full length)."""
    x0, y0, x1, y1 = r
    return [Prism.box((x0, y0, z0), (x1, y0 + line, z1)), Prism.box((x0, y1 - line, z0), (x1, y1, z1)),
            Prism.box((x0, y0 + line, z0), (x0 + line, y1 - line, z1)),
            Prism.box((x1 - line, y0 + line, z0), (x1, y1 - line, z1))]


# --------------------------------------------------------------------------
# hexagonal light rings (mitred honeycomb edges)
# --------------------------------------------------------------------------
def hex_centers(kind: str, R: float, flip: bool = False) -> list[Vec2]:
    """Honeycomb cluster layouts (flat-top hexes, circumradius R) about (0, 0):
    'single', 'trio' (centre + two upper neighbours; flip = lower), 'flower' (7)."""
    s3 = math.sqrt(3)
    nbrs = [(s3 * R * math.cos(math.radians(30 + 60 * k)), s3 * R * math.sin(math.radians(30 + 60 * k)))
            for k in range(6)]
    if kind == "single":
        return [(0.0, 0.0)]
    if kind == "trio":
        sgn = -1 if flip else 1
        return [(0.0, 0.0), (nbrs[0][0], sgn * nbrs[0][1]), (nbrs[2][0], sgn * nbrs[2][1])]
    if kind == "flower":
        return [(0.0, 0.0)] + nbrs
    raise ValueError(kind)


def hex_edges(centers: list[Vec2], R: float) -> tuple[list[tuple[Vec2, Vec2]], dict]:
    """Unique edges of the hex cells + vertex -> [edge index] adjacency."""
    def key(p):
        return (round(p[0], 4), round(p[1], 4))

    edges: dict[tuple, tuple[Vec2, Vec2]] = {}
    for cx, cy in centers:
        vs = [(cx + R * math.cos(math.radians(60 * k)), cy + R * math.sin(math.radians(60 * k))) for k in range(6)]
        for k in range(6):
            a, b = vs[k], vs[(k + 1) % 6]
            kk = tuple(sorted((key(a), key(b))))
            edges.setdefault(kk, (a, b))
    elist = list(edges.values())
    adj: dict[tuple, list[int]] = {}
    for i, (a, b) in enumerate(elist):
        adj.setdefault(key(a), []).append(i)
        adj.setdefault(key(b), []).append(i)
    return elist, adj


def mitred_segments(edges: list[tuple[Vec2, Vec2]], adj: dict, width: float) -> list[list[Vec2]]:
    """Plan polygons of bands of `width` along each edge, cut on the angle
    bisectors with neighbouring edges so the bands tile every joint exactly."""
    def key(p):
        return (round(p[0], 4), round(p[1], 4))

    out = []
    for i, (a, b) in enumerate(edges):
        d = _u2(a, b)
        n = _n(d)
        w2 = width / 2
        ea = (a[0] - d[0] * width, a[1] - d[1] * width)
        eb = (b[0] + d[0] * width, b[1] + d[1] * width)
        poly = [(ea[0] + n[0] * w2, ea[1] + n[1] * w2), (ea[0] - n[0] * w2, ea[1] - n[1] * w2),
                (eb[0] - n[0] * w2, eb[1] - n[1] * w2), (eb[0] + n[0] * w2, eb[1] + n[1] * w2)]
        for v, other_end in ((a, b), (b, a)):
            u = _u2(v, other_end)
            for j in adj[key(v)]:
                if j == i:
                    continue
                p, q = edges[j]
                far = q if key(p) == key(v) else p
                w = _u2(v, far)
                bis = (u[0] + w[0], u[1] + w[1])
                if math.hypot(*bis) < 1e-9:
                    continue
                bl = math.hypot(*bis)
                bis = (bis[0] / bl, bis[1] / bl)
                m = (w[0] - (w[0] * bis[0] + w[1] * bis[1]) * bis[0], w[1] - (w[0] * bis[0] + w[1] * bis[1]) * bis[1])
                poly = clip_halfplane(poly, v, m)
        out.append(clean_polygon(poly))
    return out


__all__ = [
    "Rect", "rect_minus", "merge_cells", "rect_box", "WallFrame", "glazing_grid", "railing", "path_strips",
    "arrow_head", "floor_arrow", "hazard_stripes", "rect_outline", "hex_centers", "hex_edges",
    "mitred_segments", "clip_rect",
]
