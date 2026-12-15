"""Read-only view of the Stage 1 plan for Stage 2 builders.

Everything Stage 2 places is derived from here (rooms, resolved walls,
opening/slot/reserve markers, columns, truss placeholders) — no Stage 2
module re-types Stage 1 coordinates.
"""

from __future__ import annotations

from dataclasses import dataclass

from ..geom import Prism
from ..plan import Assembly, Marker, Plan, Room

FLOOR_Z = 0.0          # finished floor level (top of slabs)


@dataclass
class Opening:
    """An OPN_* marker resolved against its wall."""
    marker: Marker
    wall: object          # walls.ResolvedWall
    kind: str
    at: float             # world coordinate along the wall axis
    width: float
    height: float
    sill: float

    @property
    def u0(self) -> float:
        return self.at - self.width / 2

    @property
    def u1(self) -> float:
        return self.at + self.width / 2

    @property
    def top(self) -> float:
        return self.sill + self.height

    @property
    def tag(self) -> str:
        """OPN_<wall>_<kind>_NN -> <wall>_<Kind>_NN for derived object names."""
        n = self.marker.name.rsplit("_", 1)[-1]
        kind = "".join(p.capitalize() for p in self.kind.split("_"))
        return f"{self.wall.id}_{kind}_{n}"


class Site:
    def __init__(self, prev: Plan):
        self.prev = prev
        self.rooms: dict[str, Room] = {r.id: r for r in prev.rooms}
        self.walls = {w.id: w for w in prev.walls}
        self.lobby = self.rooms["Lobby"]
        lx0, ly0, lx1, ly1 = self.lobby.rect
        self.H = self.lobby.height
        tw = self.walls["Lobby_W"].t
        tn = self.walls["Lobby_N"].t
        # lobby wall faces
        self.x_in, self.x_out = lx1 - tw / 2, lx1 + tw / 2       # |x| of inner / outer face (E-W symmetric)
        self.y_in, self.y_out = ly1 - tn / 2, ly1 + tn / 2       # |y| of inner / outer face
        self.columns = [b for b in prev.boxes if b.kind == "column"]
        self.truss_lines = sorted((b for b in prev.boxes if b.kind == "truss_placeholder"), key=lambda b: b.center[1])

    # ---- markers -------------------------------------------------------
    def markers(self, kind: str) -> list[Marker]:
        return [m for m in self.prev.markers if m.kind == kind]

    def marker(self, name: str) -> Marker:
        return next(m for m in self.prev.markers if m.name == name)

    def openings(self, *kinds: str) -> list[Opening]:
        out = []
        for m in self.markers("opening"):
            p = dict(m.props)
            if kinds and p["kind"] not in kinds:
                continue
            w = self.walls[p["wall"]]
            at = m.position[0] if w.axis == "x" else m.position[1]
            out.append(Opening(m, w, p["kind"], at, m.size[0], m.size[2], float(p["sill"])))
        return out

    # ---- rooms -----------------------------------------------------------
    def room_at(self, x: float, y: float) -> Room | None:
        for r in self.rooms.values():
            x0, y0, x1, y1 = r.rect
            if x0 < x < x1 and y0 < y < y1:
                return r
        return None

    def inner_rect(self, room: Room) -> tuple[float, float, float, float]:
        """Room rect shrunk to the faces of the walls around it (clear floor)."""
        x0, y0, x1, y1 = room.rect

        def t_on(axis, c, lo, hi):
            ts = [w.t for w in self.walls.values() if w.axis == axis and abs(w.c - c) < 1e-6
                  and min(hi, w.hi) - max(lo, w.lo) > 1e-6]
            return max(ts, default=0.0) / 2

        return (x0 + t_on("y", x0, y0, y1), y0 + t_on("x", y0, x0, x1),
                x1 - t_on("y", x1, y0, y1), y1 - t_on("x", y1, x0, x1))


def asm(name: str, group: str, material: str, parts, **kw) -> Assembly:
    return Assembly(name=name, group=group, material=material, parts=tuple(parts), **kw)


def by_material(name_prefix: str, group: str, parts_by_mat: dict[str, list[Prism]], suffixes: dict[str, str],
                **kw) -> list[Assembly]:
    """One assembly per material: name_prefix + suffixes[material]."""
    return [asm(name_prefix + suffixes[m], group, m, ps, **kw) for m, ps in parts_by_mat.items() if ps]
