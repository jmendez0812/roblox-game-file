"""Stage 4 placement engine: Site3 + exact (SAT) checks, fixed assemblies and
props that stand ON other props (hero cars on lifts, the dyno, the alignment rack).

Site4(prev) re-derives everything from the cumulative Stage 1-3 plan:
  * Site3's per-part AABB index (walls, Stage 2 detail, every Stage 3 prop part,
    the re-derived CLR_* zones, lane corridors, window keep-outs);
  * a prism index for exact separating-axis checks (a car's tyre may touch a
    scissor-lift runway, never sink into it);
  * instance counters continue from Stage 3 so names never collide.
Stage 3's CLR_* zones are NOT re-emitted (they already exist in `prev`); only
zones created here (`new_clearances`) go into the Stage 4 plan.
"""

from __future__ import annotations

from collections import defaultdict

from ..geom import Prism, penetration
from ..plan import Assembly, Marker, Plan, PropDef, PropInstance, SignSpec, placed_parts
from .s3_site import TOL, BoxIndex, Site3

# Index tags that only matter at walking height (zones, lane corridors, window keep-outs):
# fixed things mounted above head height (signs) ignore them.
LOW_ONLY = ("CLR_", "LNE_", "window:")


class Site4(Site3):
    def __init__(self, prev: Plan):
        super().__init__(prev)
        self.stage3_clearances = self.clearances
        self.clearances = []                                   # Stage 4 emits only its own zones
        self.new_clearances: list[Marker] = self.clearances
        self._count = defaultdict(int)
        for inst in prev.props:                                # PRP_<Room>_<Def>_NN continues after Stage 3
            self._count[(inst.room, inst.prop)] += 1
        self.prisms: list[tuple[str, Prism]] = []
        self.pidx = BoxIndex()
        for name, kind, p in prev.solids():
            if kind != "pivot":
                self._add_prism(name, p)
        self.assemblies: list[Assembly] = []
        self.out_markers: list[Marker] = []
        self.signs: list[SignSpec] = []
        self.collision: dict = {}

    # ---- exact prism index --------------------------------------------------
    def _add_prism(self, name: str, p: Prism) -> None:
        mn, mx = p.aabb()
        self.pidx.add(mn, mx, str(len(self.prisms)))
        self.prisms.append((name, p))

    def penetrating(self, prisms, ignore: tuple[str, ...] = ()) -> list[str]:
        """Names of indexed solids that any of `prisms` sinks into (SAT depth > tol)."""
        out = []
        for q in prisms:
            mn, mx = q.aabb()
            for k in set(self.pidx.hits(mn, mx)):
                name, p = self.prisms[int(k)]
                if ignore and name.startswith(ignore):
                    continue
                if penetration(q, p) > 1e-4:
                    out.append(name)
        return out

    # ---- boxes / assemblies ---------------------------------------------------
    def box_free(self, mn, mx, *, high: bool = False, ignore: tuple[str, ...] = ()) -> bool:
        """AABB test against the Site3 index. high=True: the box is above head
        height, so walking zones / lane corridors / window keep-outs don't apply."""
        for tag in self.index.hits(mn, mx):
            if high and tag.startswith(LOW_ONLY):
                continue
            if ignore and tag.startswith(ignore):
                continue
            return False
        return True

    def add_assembly(self, a: Assembly) -> Assembly:
        self.assemblies.append(a)
        for i, p in enumerate(a.parts):
            mn, mx = p.aabb()
            self.index.add(mn, mx, a.name)
            self._add_prism(f"{a.name}[{i}]", p)
        return a

    # ---- props -----------------------------------------------------------------
    def parts_free(self, d: PropDef, room: str | None, pos, yaw: float, *, ignore: tuple[str, ...] = (),
                   exact: bool = False) -> bool:
        """Per-part test (tighter than Site3.free's whole-prop AABB): every part's
        AABB clear of the index (zones/lanes included) and, with exact=True,
        only SAT contact with solids whose AABBs it touches."""
        inst = PropInstance("tmp", d.name, "", room or "", tuple(pos), yaw)
        parts = [p for _, p in placed_parts(d, inst)]
        if room is not None:
            x0, y0, x1, y1 = self.inner[room]
            for p in parts:
                mn, mx = p.aabb()
                if mn[0] < x0 - TOL or mn[1] < y0 - TOL or mx[0] > x1 + TOL or mx[1] > y1 + TOL:
                    return False
        for p in parts:
            mn, mx = p.aabb()
            hits = [t for t in self.index.hits(mn, mx) if not (ignore and t.startswith(ignore))]
            if hits and not exact:
                return False
            if hits and exact:
                # zones / corridors are boxes: any AABB hit is a real hit
                if any(t.startswith(LOW_ONLY) for t in hits):
                    return False
        if exact and self.penetrating(parts, ignore):
            return False
        return True

    def place_fine(self, d: PropDef, room: str, pos, yaw: float = 0.0, *, props: tuple = (),
                   ignore: tuple[str, ...] = (), exact: bool = False, check: bool = True) -> PropInstance | None:
        pos = tuple(float(round(c, 4)) for c in pos)
        if check and not self.parts_free(d, room, pos, yaw, ignore=ignore, exact=exact):
            return None
        inst = self.place(d, room, pos, yaw, check=False, fine=True, props=props)
        for i, (pc, p) in enumerate(placed_parts(d, inst)):
            self._add_prism(f"{inst.name}/{pc.suffix}[{i}]", p)
        return inst

    def place_near_fine(self, d: PropDef, room: str, target, yaws=(0.0,), *, radius: float = 30.0,
                        step: float = 1.0, props: tuple = (), pad: float = 1.0) -> PropInstance | None:
        """Closest free spot to target; the whole AABB grown by `pad` must be
        free (walking room around the prop), like Site3.place_near."""
        tx, ty = target
        n = int(radius / step)
        cands = sorted(((i * step) ** 2 + (j * step) ** 2, i, j) for i in range(-n, n + 1) for j in range(-n, n + 1)
                       if (i * step) ** 2 + (j * step) ** 2 <= radius * radius)
        for _, i, j in cands:
            for yaw in yaws:
                pos = (tx + i * step, ty + j * step, 0.0)
                mn, mx = self.aabb_at(d, pos, yaw)
                x0, y0, x1, y1 = self.inner[room]
                if mn[0] < x0 - TOL or mn[1] < y0 - TOL or mx[0] > x1 + TOL or mx[1] > y1 + TOL:
                    continue
                if self.index.hits((mn[0] - pad, mn[1] - pad, mn[2]), (mx[0] + pad, mx[1] + pad, mx[2])):
                    continue
                inst = self.place_fine(d, room, pos, yaw, props=props, check=False)
                mn, mx = self.aabb_at(d, inst.position, yaw)
                self.index.add((mn[0] - pad, mn[1] - pad, mn[2]), (mx[0] + pad, mx[1] + pad, mx[2]), inst.name)
                return inst
        return None

    def settle(self, d: PropDef, room: str, xy, yaw: float, z0: float, *, z_max: float = 4.0, step: float = 0.01,
               ignore: tuple[str, ...] = ()) -> float | None:
        """Lowest z >= z0 at which `d` touches but doesn't sink into anything
        (exact SAT), e.g. a car's tyres on a lift runway or dyno rollers."""
        def ok(z):
            return self.parts_free(d, room, (xy[0], xy[1], round(z, 4)), yaw, ignore=ignore, exact=True)

        if ok(z0):
            return round(z0, 4)
        lo, hi = z0, None
        z = z0
        while z < z_max:                        # coarse climb, then bisect down to `step`
            z = min(z + 0.25, z_max)
            if ok(z):
                hi = z
                break
            lo = z
        if hi is None:
            return None
        while hi - lo > step:
            mid = (lo + hi) / 2
            if ok(mid):
                hi = mid
            else:
                lo = mid
        z = round(round(hi / step + 0.4999) * step, 4)
        return z if ok(z) else round(hi, 4)
