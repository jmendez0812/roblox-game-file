"""Convex prism primitive + small geometry toolkit. Pure Python (no bpy).

Stage 1 only needed axis-aligned boxes. From Stage 2 on, geometry is built from
**prisms**: a convex polygon (the profile, on the prism's mid-plane) extruded
symmetrically along a unit axis. An axis-aligned box is a prism with a
rectangular profile; a sloped roof slab is a parallelogram profile extruded
along Y; a mitred hex-light segment is a 4-6 sided profile extruded along Z.

Why prisms:
  * every solid stays convex -> exact overlap test (separating axis theorem),
    so the validator can keep the "no overlapping solids" (no z-fighting) rule;
  * every face is planar -> clean flat-shaded meshes and box UVs;
  * every prism maps to Roblox exactly (rectangle -> Part, triangle -> 2
    WedgeParts) or to a close box (other profiles), see roblox_parts.py.
"""

from __future__ import annotations

import math
from dataclasses import dataclass

Vec2 = tuple[float, float]
Vec3 = tuple[float, float, float]

TOL = 1e-6           # geometric tolerance (studs)
OVERLAP_TOL = 1e-4   # penetration depth below this counts as touching


# --------------------------------------------------------------------------
# vector helpers
# --------------------------------------------------------------------------
def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def mul(a, s: float):
    return tuple(x * s for x in a)


def dot(a, b) -> float:
    return sum(x * y for x, y in zip(a, b))


def cross(a: Vec3, b: Vec3) -> Vec3:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def length(a) -> float:
    return math.sqrt(dot(a, a))


def unit(a):
    n = length(a)
    if n < 1e-12:
        raise ValueError(f"zero-length vector {a}")
    return tuple(x / n for x in a)


# --------------------------------------------------------------------------
# 2D polygon helpers
# --------------------------------------------------------------------------
def poly_area(pts: list[Vec2]) -> float:
    """Signed area (CCW positive)."""
    return 0.5 * sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1]
                     for i in range(len(pts)))


def clip_halfplane(pts: list[Vec2], q: Vec2, n: Vec2) -> list[Vec2]:
    """Sutherland-Hodgman: keep the part of convex polygon `pts` where (p - q).n <= 0."""
    out: list[Vec2] = []
    if not pts:
        return out

    def f(p):
        return (p[0] - q[0]) * n[0] + (p[1] - q[1]) * n[1]

    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        fa, fb = f(a), f(b)
        if fa <= TOL:
            out.append(a)
        if (fa < -TOL and fb > TOL) or (fa > TOL and fb < -TOL):
            t = fa / (fa - fb)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return clean_polygon(out)


def clip_rect(pts: list[Vec2], x0: float, y0: float, x1: float, y1: float) -> list[Vec2]:
    for q, n in (((x0, 0), (-1, 0)), ((x1, 0), (1, 0)), ((0, y0), (0, -1)), ((0, y1), (0, 1))):
        pts = clip_halfplane(pts, q, n)
    return pts


def clean_polygon(pts: list[Vec2], tol: float = 1e-7) -> list[Vec2]:
    """Drop duplicate and collinear vertices."""
    out: list[Vec2] = []
    for p in pts:
        if not out or abs(p[0] - out[-1][0]) > tol or abs(p[1] - out[-1][1]) > tol:
            out.append(p)
    if len(out) > 1 and abs(out[0][0] - out[-1][0]) <= tol and abs(out[0][1] - out[-1][1]) <= tol:
        out.pop()
    changed = True
    while changed and len(out) >= 3:
        changed = False
        for i in range(len(out)):
            a, b, c = out[i - 1], out[i], out[(i + 1) % len(out)]
            cr = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])
            if abs(cr) <= tol:
                out.pop(i)
                changed = True
                break
    return out


def convex_hull(pts: list[Vec2]) -> list[Vec2]:
    """Monotone chain, CCW, no collinear points."""
    p = sorted(set((round(x, 6), round(y, 6)) for x, y in pts))
    if len(p) <= 2:
        return p

    def cr(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for q in p:
        while len(lower) >= 2 and cr(lower[-2], lower[-1], q) <= 0:
            lower.pop()
        lower.append(q)
    for q in reversed(p):
        while len(upper) >= 2 and cr(upper[-2], upper[-1], q) <= 0:
            upper.pop()
        upper.append(q)
    return lower[:-1] + upper[:-1]


# --------------------------------------------------------------------------
# Prism
# --------------------------------------------------------------------------
_PLANES = {
    # plane: (axis index of extrusion, (index of 2D u, index of 2D v))
    "xy": (2, (0, 1)),
    "xz": (1, (0, 2)),
    "yz": (0, (1, 2)),
}


def _cos_sin(deg: float) -> tuple[float, float]:
    q = deg / 90.0
    if abs(q - round(q)) < 1e-12:
        return ((1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0))[round(q) % 4]
    r = math.radians(deg)
    return math.cos(r), math.sin(r)


@dataclass(frozen=True)
class Prism:
    """Convex polygon `profile` (world-space points on the mid-plane) extruded
    by depth/2 to both sides along unit `axis`. Profile winding is normalised
    to CCW about `axis` on construction (use the factories below)."""
    profile: tuple[Vec3, ...]
    axis: Vec3
    depth: float

    # ---- factories -------------------------------------------------------
    @staticmethod
    def make(profile, axis, depth) -> "Prism":
        axis = unit(axis)
        pts = [tuple(float(c) for c in p) for p in profile]
        if len(pts) < 3:
            raise ValueError("prism profile needs >= 3 points")
        if depth <= TOL:
            raise ValueError(f"prism depth must be > 0 (got {depth})")
        # Newell normal -> make winding CCW about the axis
        nx = ny = nz = 0.0
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            nx += (a[1] - b[1]) * (a[2] + b[2])
            ny += (a[2] - b[2]) * (a[0] + b[0])
            nz += (a[0] - b[0]) * (a[1] + b[1])
        if dot((nx, ny, nz), axis) < 0:
            pts.reverse()
        p = Prism(tuple(pts), axis, float(depth))
        p._check()
        return p

    @staticmethod
    def extrude(pts2d, plane: str, lo: float, hi: float) -> "Prism":
        """2D convex polygon in an axis plane, extruded from lo to hi along the
        remaining axis.  plane 'xy': points (x, y), extruded along z;
        'xz': (x, z) along y;  'yz': (y, z) along x."""
        ax, (iu, iv) = _PLANES[plane]
        mid = (lo + hi) / 2
        pts2d = clean_polygon([(float(u), float(v)) for u, v in pts2d])
        prof = []
        for u, v in pts2d:
            p = [0.0, 0.0, 0.0]
            p[iu], p[iv], p[ax] = u, v, mid
            prof.append(tuple(p))
        axis = [0.0, 0.0, 0.0]
        axis[ax] = 1.0
        return Prism.make(prof, tuple(axis), hi - lo)

    @staticmethod
    def box(mn, mx) -> "Prism":
        x0, y0, z0 = mn
        x1, y1, z1 = mx
        return Prism.extrude([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], "xy", z0, z1)

    @staticmethod
    def box_c(center, size) -> "Prism":
        return Prism.box(tuple(c - s / 2 for c, s in zip(center, size)),
                         tuple(c + s / 2 for c, s in zip(center, size)))

    def placed(self, yaw: float = 0.0, offset: Vec3 = (0.0, 0.0, 0.0)) -> "Prism":
        """Rotate about +Z by `yaw` degrees (CCW seen from above), then translate.
        Multiples of 90 use exact sin/cos so axis-aligned boxes stay exact."""
        c, s = _cos_sin(yaw)

        def rot(p):
            return (p[0] * c - p[1] * s + offset[0], p[0] * s + p[1] * c + offset[1], p[2] + offset[2])

        ax = self.axis
        axis = (ax[0] * c - ax[1] * s, ax[0] * s + ax[1] * c, ax[2])
        return Prism(tuple(rot(p) for p in self.profile), axis, self.depth)

    # ---- basic queries ---------------------------------------------------
    def _check(self) -> None:
        n = len(self.profile)
        for i in range(n):
            a, b, c = self.profile[i - 1], self.profile[i], self.profile[(i + 1) % n]
            turn = dot(cross(sub(b, a), sub(c, b)), self.axis)
            if turn < -1e-7:
                raise ValueError(f"prism profile is not convex: {self.profile}")
            if abs(dot(sub(b, self.profile[0]), self.axis)) > 1e-6:
                raise ValueError("prism profile is not planar / not perpendicular to its axis")

    @property
    def half(self) -> Vec3:
        return mul(self.axis, self.depth / 2)

    def vertices(self) -> list[Vec3]:
        h = self.half
        return [add(p, h) for p in self.profile] + [sub(p, h) for p in self.profile]

    def aabb(self) -> tuple[Vec3, Vec3]:
        vs = self.vertices()
        return (tuple(min(v[i] for v in vs) for i in range(3)),  # type: ignore[return-value]
                tuple(max(v[i] for v in vs) for i in range(3)))

    def centroid(self) -> Vec3:
        n = len(self.profile)
        return tuple(sum(p[i] for p in self.profile) / n for i in range(3))  # type: ignore[return-value]

    def side_normals(self) -> list[Vec3]:
        n = len(self.profile)
        return [unit(cross(sub(self.profile[(i + 1) % n], self.profile[i]), self.axis)) for i in range(n)]

    def edge_dirs(self) -> list[Vec3]:
        n = len(self.profile)
        return [unit(sub(self.profile[(i + 1) % n], self.profile[i])) for i in range(n)] + [self.axis]

    def is_axis_box(self) -> bool:
        """True if this is an axis-aligned box (rectangle profile, world-aligned edges)."""
        if len(self.profile) != 4:
            return False
        for d in self.edge_dirs():
            if sum(1 for c in d if abs(c) > 1e-9) != 1:
                return False
        return True

    def faces(self, skip_bottom: bool = False) -> list[tuple[list[Vec3], Vec3]]:
        """[(polygon corners, outward normal)]. skip_bottom drops faces facing
        straight down (never visible on things that sit on the floor)."""
        h = self.half
        top = [add(p, h) for p in self.profile]
        bot = [sub(p, h) for p in self.profile]
        out = [(top, self.axis), (list(reversed(bot)), mul(self.axis, -1.0))]
        n = len(self.profile)
        for i, nrm in enumerate(self.side_normals()):
            j = (i + 1) % n
            out.append(([bot[i], bot[j], top[j], top[i]], nrm))
        if skip_bottom:
            out = [f for f in out if f[1][2] > -0.999999]
        return out

    def tri_count(self, skip_bottom: bool = False) -> int:
        return sum(len(c) - 2 for c, _ in self.faces(skip_bottom))

    def volume(self) -> float:
        n = len(self.profile)
        a = 0.0
        for i in range(1, n - 1):
            a += length(cross(sub(self.profile[i], self.profile[0]), sub(self.profile[i + 1], self.profile[0]))) / 2
        return a * self.depth


# --------------------------------------------------------------------------
# Overlap (separating axis theorem)
# --------------------------------------------------------------------------
def aabb_overlap(a: tuple[Vec3, Vec3], b: tuple[Vec3, Vec3], tol: float = OVERLAP_TOL) -> bool:
    return all(min(a[1][i], b[1][i]) - max(a[0][i], b[0][i]) > tol for i in range(3))


def penetration(a: Prism, b: Prism) -> float:
    """Minimum overlap depth over all separating-axis candidates.
    0.0 means separated or merely touching (faces/edges in contact)."""
    va, vb = a.vertices(), b.vertices()
    axes: list[Vec3] = [a.axis, b.axis] + a.side_normals() + b.side_normals()
    for ea in a.edge_dirs():
        for eb in b.edge_dirs():
            c = cross(ea, eb)
            if length(c) > 1e-6:
                axes.append(unit(c))
    seen = set()
    best = math.inf
    for ax in axes:
        key = tuple(round(c, 6) for c in (ax if (ax[0], ax[1], ax[2]) >= (0, 0, 0) else mul(ax, -1)))
        if key in seen:
            continue
        seen.add(key)
        pa = [dot(v, ax) for v in va]
        pb = [dot(v, ax) for v in vb]
        ov = min(max(pa), max(pb)) - max(min(pa), min(pb))
        if ov <= OVERLAP_TOL:
            return 0.0
        best = min(best, ov)
    return best
