"""Wall join resolution + opening decomposition. Pure Python (no bpy).

Walls are authored as axis-aligned centrelines (WallSpec). Before building
we resolve how each end meets its neighbours so walls never overlap (no
z-fighting, no buried duplicate faces):

At an end point P of wall W, look at the perpendicular walls touching P and
take the dominant one V (tallest; ties -> thicker).

  * T-junction (P lies inside V's span):
        W stops at V's face (trim V.t/2) if V is at least as tall as W.
  * L-corner (P is also an end of V):
        the dominant wall of the pair extends by the other's half thickness
        to close the outside corner; the other trims to its face.
        Dominant = taller; on equal height the east-west (X) wall wins.

Openings are cut by splitting the wall face into a grid of cells at every
opening edge. Solid cells become:
  * quads (watertight, no T-vertices) for the Blender mesh, and
  * greedily merged boxes (piers, lintels, sills) for the Roblox Part builder.
"""

from __future__ import annotations

from dataclasses import dataclass, field

from .plan import Box, Opening, WallSpec

EPS = 1e-6


def _axis(spec: WallSpec) -> str:
    (ax, ay), (bx, by) = spec.a, spec.b
    if abs(ay - by) < EPS and abs(ax - bx) > EPS:
        return "x"
    if abs(ax - bx) < EPS and abs(ay - by) > EPS:
        return "y"
    raise ValueError(f"Wall {spec.id} must be axis-aligned and non-zero length: {spec.a} -> {spec.b}")


@dataclass
class _Line:
    spec: WallSpec
    axis: str          # 'x' -> runs east-west, 'y' -> runs north-south
    c: float           # fixed coordinate (y for x-walls, x for y-walls)
    lo: float          # nominal start along axis
    hi: float          # nominal end along axis

    @classmethod
    def of(cls, spec: WallSpec) -> "_Line":
        axis = _axis(spec)
        i = 0 if axis == "x" else 1
        j = 1 - i
        lo, hi = sorted((spec.a[i], spec.b[i]))
        return cls(spec, axis, spec.a[j], lo, hi)

    def contains(self, p: tuple[float, float]) -> bool:
        i = 0 if self.axis == "x" else 1
        j = 1 - i
        return abs(p[j] - self.c) < EPS and self.lo - EPS <= p[i] <= self.hi + EPS

    def is_end(self, p: tuple[float, float]) -> bool:
        i = 0 if self.axis == "x" else 1
        return self.contains(p) and (abs(p[i] - self.lo) < EPS or abs(p[i] - self.hi) < EPS)

    def point(self, along: float) -> tuple[float, float]:
        return (along, self.c) if self.axis == "x" else (self.c, along)


def _end_adjust(w: _Line, p: tuple[float, float], lines: list[_Line]) -> float:
    """How far to move wall w's end at point p OUTWARD (+extend / -trim)."""
    touching = [v for v in lines if v is not w and v.axis != w.axis and v.contains(p)]
    if not touching:
        return 0.0
    v = max(touching, key=lambda t: (t.spec.height, t.spec.thickness))
    wh, vh = w.spec.height, v.spec.height
    if not v.is_end(p):                       # T-junction
        return -v.spec.thickness / 2 if vh >= wh - EPS else 0.0
    w_dominant = wh > vh + EPS or (abs(wh - vh) < EPS and w.axis == "x")
    return v.spec.thickness / 2 if w_dominant else -v.spec.thickness / 2


@dataclass
class ResolvedWall:
    spec: WallSpec
    axis: str
    c: float
    lo: float          # resolved start along axis (after joins)
    hi: float          # resolved end along axis
    u_breaks: list[float] = field(default_factory=list)
    v_breaks: list[float] = field(default_factory=list)
    solid: list[list[bool]] = field(default_factory=list)   # solid[i][j]: u-interval i, v-interval j

    # ---- basic geometry ------------------------------------------------
    @property
    def id(self) -> str:
        return self.spec.id

    @property
    def name(self) -> str:
        return f"WAL_{self.spec.id}"

    @property
    def length(self) -> float:
        return self.hi - self.lo

    @property
    def t(self) -> float:
        return self.spec.thickness

    @property
    def h(self) -> float:
        return self.spec.height

    def world(self, u: float, v: float, w: float) -> tuple[float, float, float]:
        """Local (u along wall from lo, v up from base, w across thickness) -> world."""
        z = self.spec.base_z + v
        if self.axis == "x":
            return (self.lo + u, self.c + w, z)
        return (self.c + w, self.lo + u, z)

    def u_dir(self) -> tuple[float, float, float]:
        return (1.0, 0.0, 0.0) if self.axis == "x" else (0.0, 1.0, 0.0)

    def w_dir(self) -> tuple[float, float, float]:
        return (0.0, 1.0, 0.0) if self.axis == "x" else (1.0, 0.0, 0.0)

    def aabb(self) -> tuple[tuple[float, float, float], tuple[float, float, float]]:
        a = self.world(0, 0, -self.t / 2)
        b = self.world(self.length, self.h, self.t / 2)
        return (tuple(min(p, q) for p, q in zip(a, b)), tuple(max(p, q) for p, q in zip(a, b)))  # type: ignore[return-value]

    def origin(self) -> tuple[float, float, float]:
        """Object origin: bottom-centre of the wall footprint."""
        return self.world(self.length / 2, 0, 0)

    def opening_u(self, o: Opening) -> tuple[float, float]:
        u_mid = o.at - self.lo
        return (u_mid - o.width / 2, u_mid + o.width / 2)

    # ---- cell grid -----------------------------------------------------
    def build_cells(self) -> None:
        us = {0.0, self.length}
        vs = {0.0, self.h}
        for o in self.spec.openings:
            u0, u1 = self.opening_u(o)
            us |= {min(max(u0, 0.0), self.length), min(max(u1, 0.0), self.length)}
            vs |= {min(o.sill, self.h), min(o.top, self.h)}
        self.u_breaks = sorted(us)
        self.v_breaks = sorted(vs)
        self.solid = []
        for i in range(len(self.u_breaks) - 1):
            um = (self.u_breaks[i] + self.u_breaks[i + 1]) / 2
            col = []
            for j in range(len(self.v_breaks) - 1):
                vm = (self.v_breaks[j] + self.v_breaks[j + 1]) / 2
                hole = any(
                    self.opening_u(o)[0] < um < self.opening_u(o)[1] and o.sill < vm < o.top
                    for o in self.spec.openings
                )
                col.append(not hole)
            self.solid.append(col)

    def _is_solid(self, i: int, j: int) -> bool:
        return 0 <= i < len(self.solid) and 0 <= j < len(self.solid[0]) and self.solid[i][j]

    # ---- mesh faces ----------------------------------------------------
    def quads(self):
        """[(4 world-space corners, outward normal)] for every visible face.
        The bottom face is skipped when the wall sits on the floor (base_z == 0)."""
        out = []
        ud, wd = self.u_dir(), self.w_dir()
        neg = lambda d: tuple(-x for x in d)  # noqa: E731
        up, down = (0.0, 0.0, 1.0), (0.0, 0.0, -1.0)
        t2 = self.t / 2
        ni, nj = len(self.u_breaks) - 1, len(self.v_breaks) - 1
        for i in range(ni):
            u0, u1 = self.u_breaks[i], self.u_breaks[i + 1]
            for j in range(nj):
                if not self.solid[i][j]:
                    continue
                v0, v1 = self.v_breaks[j], self.v_breaks[j + 1]
                W = self.world
                # front / back faces
                out.append(([W(u0, v0, t2), W(u1, v0, t2), W(u1, v1, t2), W(u0, v1, t2)], wd))
                out.append(([W(u0, v0, -t2), W(u0, v1, -t2), W(u1, v1, -t2), W(u1, v0, -t2)], neg(wd)))
                # u- side (wall end or opening jamb)
                if not self._is_solid(i - 1, j):
                    out.append(([W(u0, v0, -t2), W(u0, v0, t2), W(u0, v1, t2), W(u0, v1, -t2)], neg(ud)))
                if not self._is_solid(i + 1, j):
                    out.append(([W(u1, v0, -t2), W(u1, v1, -t2), W(u1, v1, t2), W(u1, v0, t2)], ud))
                # bottom (opening head / soffit) and top (wall cap / window sill)
                if (j > 0 and not self._is_solid(i, j - 1)) or (j == 0 and self.spec.base_z > EPS):
                    out.append(([W(u0, v0, -t2), W(u1, v0, -t2), W(u1, v0, t2), W(u0, v0, t2)], down))
                if not self._is_solid(i, j + 1):
                    out.append(([W(u0, v1, -t2), W(u0, v1, t2), W(u1, v1, t2), W(u1, v1, -t2)], up))
        return out

    # ---- box decomposition (Roblox Parts) ------------------------------
    def piece_ranges(self) -> list[tuple[float, float, float, float]]:
        """Greedy merge of solid cells into rectangles (u0, u1, v0, v1)."""
        runs_per_col: list[list[tuple[int, int]]] = []
        for i in range(len(self.solid)):
            runs, j = [], 0
            nj = len(self.solid[i])
            while j < nj:
                if self.solid[i][j]:
                    k = j
                    while k + 1 < nj and self.solid[i][k + 1]:
                        k += 1
                    runs.append((j, k))
                    j = k + 1
                else:
                    j += 1
            runs_per_col.append(runs)
        used = [set() for _ in runs_per_col]
        rects = []
        for i, runs in enumerate(runs_per_col):
            for r in runs:
                if r in used[i]:
                    continue
                k = i
                while k + 1 < len(runs_per_col) and r in runs_per_col[k + 1] and r not in used[k + 1]:
                    k += 1
                for m in range(i, k + 1):
                    used[m].add(r)
                rects.append((self.u_breaks[i], self.u_breaks[k + 1], self.v_breaks[r[0]], self.v_breaks[r[1] + 1]))
        return rects

    def piece_boxes(self) -> list[Box]:
        boxes = []
        for n, (u0, u1, v0, v1) in enumerate(self.piece_ranges(), start=1):
            a = self.world(u0, v0, -self.t / 2)
            b = self.world(u1, v1, self.t / 2)
            mn = tuple(min(p, q) for p, q in zip(a, b))
            mx = tuple(max(p, q) for p, q in zip(a, b))
            boxes.append(Box(
                name=f"{self.name}_P{n:02d}",
                group=self.spec.group,
                center=tuple((p + q) / 2 for p, q in zip(mn, mx)),  # type: ignore[arg-type]
                size=tuple(q - p for p, q in zip(mn, mx)),  # type: ignore[arg-type]
                material=self.spec.material,
                kind="wall_piece",
            ))
        return boxes

    def opening_world(self, o: Opening) -> tuple[float, float, float]:
        """Bottom-centre of an opening, on the wall centreline."""
        return self.world(o.at - self.lo, o.sill, 0.0)


def resolve_walls(specs: list[WallSpec]) -> list[ResolvedWall]:
    lines = [_Line.of(s) for s in specs]
    ids = [s.id for s in specs]
    dupes = {i for i in ids if ids.count(i) > 1}
    if dupes:
        raise ValueError(f"Duplicate wall ids: {sorted(dupes)}")
    out = []
    for ln in lines:
        lo = ln.lo - _end_adjust(ln, ln.point(ln.lo), lines)
        hi = ln.hi + _end_adjust(ln, ln.point(ln.hi), lines)
        rw = ResolvedWall(ln.spec, ln.axis, ln.c, lo, hi)
        rw.build_cells()
        out.append(rw)
    return out


def box_quads(mn, mx, skip_bottom: bool = False):
    """Six (or five) outward quads of an axis-aligned box."""
    x0, y0, z0 = mn
    x1, y1, z1 = mx
    q = [
        ([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1)),
        ([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, -1, 0)),
        ([(x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)], (0, 1, 0)),
        ([(x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)], (-1, 0, 0)),
        ([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], (1, 0, 0)),
    ]
    if not skip_bottom:
        q.append(([(x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0)], (0, 0, -1)))
    return q
