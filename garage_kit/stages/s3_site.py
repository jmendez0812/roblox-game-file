"""Stage 3 placement engine: where props may go, derived from Stages 1-2.

Site3 extends the Stage 2 Site with:
  * an index of every Stage 1/2 solid's AABB (walls, columns, stair, mezzanine
    posts, booth glass, door guides, floor paint ...) -> props never touch them;
  * CLR_* clearance zones (Markers, exported to Luau + validated): in front of
    every door on both sides, straight walk-throughs between facing doors, each
    car slot's drive-out path to the aisle, the lobby side walkways, the player
    spawn, the paint booth door and the mezzanine stair foot;
  * lane corridors: each LNE_* lane part grown by CLEARANCE["lane"];
  * window keep-outs: nothing taller than a window's sill stands in front of it;
  * helpers that fill a wall run with modules or drop a prop near a target,
    trying positions until one is free. Nothing here types a coordinate: every
    number comes from the previous plan or from config.CLEARANCE.
"""

from __future__ import annotations

import math
from collections import defaultdict

from ..config import CLEARANCE, GROUPS_S3
from ..plan import Marker, Plan, PropDef, PropInstance, Room, placed_aabb
from .s2_glazing import BOOTH_DOOR, BOOTH_POST
from .s2_site import Site

TOL = 1e-6
TALL = 1e4
DOOR_KINDS = ("walk_door", "entry", "showroom", "track_exit", "bay_door")
WALK_KINDS = ("walk_door", "entry", "showroom")
WINDOW_KINDS = ("window", "storefront")
WINDOW_CLEAR = 3.0          # keep-out depth in front of windows (both sides)
STAIR_FOOT = 6.0            # clear run-out at the mezzanine stair foot
BOOTH_APPROACH = 10.0       # clear depth in front of the paint booth door
BOOTH_BAY_W = 10.0          # clear car bay width down the booth centre


class BoxIndex:
    """Uniform 2D grid of 3D AABBs: 'does this box overlap anything?'"""

    def __init__(self, cell: float = 16.0):
        self.cell = cell
        self.cells: dict[tuple[int, int], list] = defaultdict(list)

    def _keys(self, mn, mx):
        c = self.cell
        for i in range(math.floor(mn[0] / c), math.floor((mx[0] - TOL) / c) + 1):
            for j in range(math.floor(mn[1] / c), math.floor((mx[1] - TOL) / c) + 1):
                yield (i, j)

    def add(self, mn, mx, tag: str) -> None:
        item = (tuple(mn), tuple(mx), tag)
        for k in self._keys(mn, mx):
            self.cells[k].append(item)

    def hits(self, mn, mx, tol: float = TOL) -> list[str]:
        out = []
        for k in self._keys(mn, mx):
            for bmn, bmx, tag in self.cells.get(k, ()):
                if all(min(mx[i], bmx[i]) - max(mn[i], bmn[i]) > tol for i in range(3)):
                    out.append(tag)
        return out


def rect_marker(name: str, rect, kind_for: str, room: str, height: float = CLEARANCE["head"]) -> Marker:
    x0, y0, x1, y1 = rect
    return Marker(name, "clearance", ((x0 + x1) / 2, (y0 + y1) / 2, 0.0), (0.0, 1.0, 0.0),
                  (x1 - x0, y1 - y0, height), (("for", kind_for), ("room", room)), group=GROUPS_S3["markers"])


def marker_rect(m: Marker):
    x, y, _ = m.position
    return (x - m.size[0] / 2, y - m.size[1] / 2, x + m.size[0] / 2, y + m.size[1] / 2)


def _clip(r, b):
    out = (max(r[0], b[0]), max(r[1], b[1]), min(r[2], b[2]), min(r[3], b[3]))
    return out if out[2] - out[0] > TOL and out[3] - out[1] > TOL else None


class Site3(Site):
    def __init__(self, prev: Plan):
        super().__init__(prev)
        self.index = BoxIndex()
        for name, kind, prism in prev.solids():
            if kind in ("floor", "pivot"):
                continue
            mn, mx = prism.aabb()
            self.index.add(mn, mx, name)
        self.inner = {r.id: self.inner_rect(r) for r in self.rooms.values()}
        self.clearances: list[Marker] = []
        self.defs: dict[str, PropDef] = {}
        self.instances: list[PropInstance] = []
        self._count: dict[tuple[str, str], int] = defaultdict(int)
        self._aabb_cache: dict = {}
        self._build_clearances()
        for m in self.clearances:                       # zones are walk/drive space up to head height
            x0, y0, x1, y1 = marker_rect(m)
            self.index.add((x0, y0, -TALL), (x1, y1, m.size[2]), m.name)
        lane = CLEARANCE["lane"]
        for a in prev.assemblies:
            if a.name.startswith("LNE_"):
                for p in a.parts:
                    mn, mx = p.aabb()
                    self.index.add((mn[0] - lane, mn[1] - lane, -TALL), (mx[0] + lane, mx[1] + lane, TALL), a.name)
        for op in self.openings(*WINDOW_KINDS):
            for room, face, s in self._door_sides(op):
                a, b = sorted((face, face + s * WINDOW_CLEAR))
                r = (op.u0, a, op.u1, b) if op.wall.axis == "x" else (a, op.u0, b, op.u1)
                self.index.add((r[0], r[1], op.sill), (r[2], r[3], op.top), f"window:{op.tag}")

    # ---- clearance zones --------------------------------------------------
    def _door_sides(self, op):
        """[(room, wall face coordinate, s)] for each side of the opening that is a room."""
        w = op.wall
        out = []
        for s in (-1.0, 1.0):
            face = w.c + s * w.t / 2
            probe = face + s * 1.0
            r = self.room_at(op.at, probe) if w.axis == "x" else self.room_at(probe, op.at)
            if r is not None and r.kind != "exterior":
                out.append((r, face, s))
        return out

    def _build_clearances(self) -> None:
        C = CLEARANCE
        m = C["door_margin"]
        add = self.clearances.append
        doors_by_room: dict[str, list] = defaultdict(list)
        for op in self.openings(*DOOR_KINDS):
            for room, face, s in self._door_sides(op):
                a, b = sorted((face, face + s * C["door_depth"][op.kind]))
                r = (op.u0 - m, a, op.u1 + m, b) if op.wall.axis == "x" else (a, op.u0 - m, b, op.u1 + m)
                r = _clip(r, self.inner[room.id])
                if r:
                    add(rect_marker(f"CLR_{op.tag}_{room.id}", r, op.kind, room.id))
                if op.kind in WALK_KINDS:
                    doors_by_room[room.id].append((op, s))
        # straight walk-throughs between doors on facing walls of one room
        for rid, items in doors_by_room.items():
            if self.rooms[rid].kind not in ("wing", "concourse"):
                continue                      # the lobby is circulation already (lanes + aisle)
            ix0, iy0, ix1, iy1 = self.inner[rid]
            n = 0
            for i, (a, sa) in enumerate(items):
                for b, sb in items[i + 1:]:
                    if a.wall.axis != b.wall.axis or abs(a.wall.c - b.wall.c) < TOL:
                        continue
                    lo, hi = max(a.u0, b.u0), min(a.u1, b.u1)
                    if hi - lo <= TOL:
                        continue
                    n += 1
                    r = (lo - m, iy0, hi + m, iy1) if a.wall.axis == "x" else (ix0, lo - m, ix1, hi + m)
                    add(rect_marker(f"CLR_Path_{rid}_{n:02d}", _clip(r, self.inner[rid]), "walkway", rid))
        # lobby: drive-out path of every car slot + side walkways behind the slots
        slots = self.markers("slot")
        lx0, ly0, lx1, ly1 = self.inner["Lobby"]
        for sl in slots:
            x, y, _ = sl.position
            fx = sl.forward[0]
            front = x + fx * sl.size[0] / 2
            edge = math.copysign(C["aisle_edge"], x)
            a, b = sorted((front, edge))
            add(rect_marker(f"CLR_Drive_{sl.name.removeprefix('SLOT_')}", (a, y - sl.size[1] / 2, b, y + sl.size[1] / 2),
                            "drive_path", "Lobby"))
        for side in (-1, 1):
            ss = [s for s in slots if s.position[0] * side > 0]
            if not ss:
                continue
            back = max(abs(s.position[0]) + s.size[0] / 2 for s in ss)
            y0 = min(s.position[1] - s.size[1] / 2 for s in ss)
            y1 = max(s.position[1] + s.size[1] / 2 for s in ss)
            xa, xb = sorted((side * back, side * self.x_in))
            add(rect_marker(f"CLR_Walkway_Lobby_{'W' if side < 0 else 'E'}", (xa, y0, xb, y1), "walkway", "Lobby"))
        # player spawn
        sp = self.marker("ANC_PlayerSpawn")
        h = C["spawn"] / 2
        room = self.room_at(sp.position[0], sp.position[1])
        add(rect_marker("CLR_Spawn", _clip((sp.position[0] - h, sp.position[1] - h, sp.position[0] + h,
                                            sp.position[1] + h), self.inner[room.id]), "spawn", room.id))
        # paint booth: approach in front of its door + car bay down the middle
        res = self.marker("RES_PaintBooth")
        bx, by, _ = res.position
        bsx, bsy, _ = res.size
        fy = res.forward[1]                                   # booth door faces -y (south)
        shell_front = by + fy * (bsy / 2 + BOOTH_POST)
        hw = BOOTH_DOOR[0] / 2 + m
        a, b = sorted((shell_front, shell_front + fy * BOOTH_APPROACH))
        add(rect_marker("CLR_PaintBooth_Door", (bx - hw, a, bx + hw, b), "booth_door", "Paint"))
        add(rect_marker("CLR_PaintBooth_Bay", (bx - BOOTH_BAY_W / 2, by - bsy / 2, bx + BOOTH_BAY_W / 2, by + bsy / 2),
                        "booth_bay", "Paint"))
        # mezzanine stair run-out
        stair = next((a for a in self.prev.assemblies if a.name == "STR_Mezz_Stringers"), None)
        if stair is not None:
            (sx0, _, _), (sx1, foot, _) = stair.aabb()
            add(rect_marker("CLR_MezzStair", (sx0 - m, foot, sx1 + m, foot + STAIR_FOOT), "stair", "Lobby"))

    # ---- placement --------------------------------------------------------
    def aabb_at(self, d: PropDef, pos, yaw: float):
        key = (id(d), round(yaw % 360.0, 6))
        r = self._aabb_cache.get(key)
        if r is None:
            r = self._aabb_cache[key] = placed_aabb(d, PropInstance("tmp", d.name, "", "", (0.0, 0.0, 0.0), yaw))
        mn, mx = r
        return (tuple(a + b for a, b in zip(mn, pos)), tuple(a + b for a, b in zip(mx, pos)))

    def free(self, d: PropDef, room: str, pos, yaw: float) -> bool:
        mn, mx = self.aabb_at(d, pos, yaw)
        x0, y0, x1, y1 = self.inner[room]
        if mn[0] < x0 - TOL or mn[1] < y0 - TOL or mx[0] > x1 + TOL or mx[1] > y1 + TOL:
            return False
        return not self.index.hits(mn, mx)

    def place(self, d: PropDef, room: str, pos, yaw: float = 0.0, *, check: bool = True, pad: float = 0.5,
              fine: bool = False, props: tuple = ()) -> PropInstance | None:
        """Place `d` if its AABB is free (inside the room, clear of every solid,
        zone and earlier prop). pad: walking gap reserved around it."""
        pos = tuple(float(round(c, 4)) for c in pos)
        if check and not self.free(d, room, pos, yaw):
            return None
        self.defs.setdefault(d.name, d)
        if self.defs[d.name] is not d and self.defs[d.name] != d:
            raise ValueError(f"two different props named {d.name}")
        self._count[(room, d.name)] += 1
        inst = PropInstance(f"PRP_{room}_{d.name}_{self._count[(room, d.name)]:02d}", d.name, GROUPS_S3[room], room,
                            pos, yaw % 360.0, props=props)
        self.instances.append(inst)
        if fine:
            from ..plan import placed_parts
            for _, p in placed_parts(d, inst):
                mn, mx = p.aabb()
                self.index.add(mn, mx, inst.name)
        else:
            mn, mx = self.aabb_at(d, pos, yaw)
            self.index.add((mn[0] - pad, mn[1] - pad, mn[2]), (mx[0] + pad, mx[1] + pad, mx[2]), inst.name)
        return inst

    def wall(self, room: str, side: str):
        """(face coordinate, outward normal, u0, u1, axis of u) of a room's inner wall face."""
        x0, y0, x1, y1 = self.inner[room]
        return {"N": (y1, (0, 1), x0, x1, "x"), "S": (y0, (0, -1), x0, x1, "x"),
                "W": (x0, (-1, 0), y0, y1, "y"), "E": (x1, (1, 0), y0, y1, "y")}[side]

    def _wall_pos(self, d: PropDef, room: str, side: str, u: float, z: float = 0.0):
        from ..propkit import yaw_for_back
        face, n, _, _, _ = self.wall(room, side)
        yaw = yaw_for_back(*n)
        mn, mx = self.aabb_at(d, (0.0, 0.0, 0.0), yaw)
        if side == "N":
            return (u - mn[0], face - mx[1], z), yaw, mx[0] - mn[0]
        if side == "S":
            return (u - mn[0], face - mn[1], z), yaw, mx[0] - mn[0]
        if side == "W":
            return (face - mn[0], u - mn[1], z), yaw, mx[1] - mn[1]
        return (face - mx[0], u - mn[1], z), yaw, mx[1] - mn[1]

    def fill_wall(self, room: str, side: str, defs: list[PropDef], *, gap: float = 0.0, margin: float = 0.5,
                  step: float = 0.5, limit: int | None = None, span: tuple[float, float] | None = None,
                  z: float = 0.0, props: tuple = ()) -> list[PropInstance]:
        """Line a wall face with modules (cycling through `defs`), backs against
        the wall, skipping anything blocked (doors, windows, lanes, earlier props)."""
        _, _, u0, u1, _ = self.wall(room, side)
        if span:
            u0, u1 = max(u0, span[0]), min(u1, span[1])
        out = []
        u, k = u0 + margin, 0
        while limit is None or len(out) < limit:
            d = defs[k % len(defs)]
            pos, yaw, width = self._wall_pos(d, room, side, u, z)
            if u + width > u1 - margin + TOL:
                break
            inst = self.place(d, room, pos, yaw, pad=0.0, props=props)
            if inst:
                out.append(inst)
                u += width + gap
                k += 1
            else:
                u += step
        return out

    def place_near(self, d: PropDef, room: str, target, yaws=(0.0,), *, radius: float = 40.0, step: float = 1.0,
                   pad: float = 1.0, z: float = 0.0, props: tuple = ()) -> PropInstance | None:
        """Free spot closest to `target` (x, y), trying each yaw at each spot."""
        tx, ty = target
        n = int(radius / step)
        cands = sorted(((i * step) ** 2 + (j * step) ** 2, i, j) for i in range(-n, n + 1) for j in range(-n, n + 1)
                       if (i * step) ** 2 + (j * step) ** 2 <= radius * radius)
        for _, i, j in cands:
            for yaw in yaws:
                inst = self.place(d, room, (tx + i * step, ty + j * step, z), yaw, pad=pad, props=props)
                if inst:
                    return inst
        return None

    def place_in_line(self, d: PropDef, room: str, kind: str, *, extra: float = 1.0, pad: float = 1.0,
                      props: tuple = ()) -> list[PropInstance]:
        """Place `d` centred on every `kind` opening into `room`, its front (-Y)
        toward the door and its near end just past the door's clearance zone
        (+ extra): a car drives straight in through the door onto it."""
        out = []
        for op in self.openings(kind):
            for r, face, s in self._door_sides(op):
                if r.id != room:
                    continue
                start = face + s * (CLEARANCE["door_depth"][op.kind] + extra)
                if op.wall.axis == "y":                       # wall runs along y: door faces +-x
                    from ..propkit import yaw_for_front
                    yaw = yaw_for_front(-s, 0.0)
                    mn, mx = self.aabb_at(d, (0.0, 0.0, 0.0), yaw)
                    pos = (start - (mn[0] if s > 0 else mx[0]), op.at, 0.0)
                else:
                    from ..propkit import yaw_for_front
                    yaw = yaw_for_front(0.0, -s)
                    mn, mx = self.aabb_at(d, (0.0, 0.0, 0.0), yaw)
                    pos = (op.at, start - (mn[1] if s > 0 else mx[1]), 0.0)
                inst = self.place(d, room, pos, yaw, pad=pad, props=(("door", op.marker.name),) + tuple(props))
                if inst:
                    out.append(inst)
        return out

    def room(self, rid: str) -> Room:
        return self.rooms[rid]
