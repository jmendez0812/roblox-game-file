"""Stage 2 — floor markings (decal-like paint, 0.05 thick, no collision).

  * Colour-coded lanes (config.LANE_COLORS / LANE_MATERIALS): from the entry
    concourse, through the lobby entry, fanning out to run along the drive
    aisle edges, then turning through the gap between car slots and the
    wing's showroom door, ending in an arrow inside the wing.
    Lanes on one side form a concentric bundle (radius = base +/- offset) so
    they stay parallel through every bend and never cross; the lane whose
    door comes first is the outermost.
  * Yellow/black 45-degree hazard stripes inside each track exit and service
    bay door, and at the mezzanine stair foot.
  * White outlines on every SLOT_* car display bay; yellow aisle arrows
    pointing to the track exits.

Paint sits ON the slab (z 0 -> 0.05): touching, not overlapping; pieces never
overlap each other (checked by the validator) -> no z-fighting.
"""

from __future__ import annotations

from ..config import GROUPS_S2, LANE_MATERIALS
from ..kit import arrow_head, floor_arrow, hazard_stripes, path_strips, rect_outline
from .s2_site import FLOOR_Z, Site, asm

G = GROUPS_S2["floor"]
Z0, Z1 = FLOOR_Z, FLOOR_Z + 0.05

LANE_W = 1.0
LANE_PITCH = 2.0          # centre-to-centre spacing inside a bundle
LANE_START_IN = 10.0      # lanes start this far inside the street facade
SHIFT_FROM_WALL = 9.0     # bundle's sideways run this far north of the lobby south wall face
RUN_X = 28.0              # |x| of the innermost lane along the aisle edge
R_FIRST, R_SECOND, R_DOOR = 2.0, 3.0, 3.0
INTO_WING = 10.0          # lane end past the wing side of the wall
ARROW = (3.0, 2.5)        # lane end arrow head (width, length)
HAZARD_DEPTH = 4.0
HAZARD_STRIPE = 1.2
SLOT_LINE = 0.4
AISLE_ARROW_Y = (36.0, 60.0)
EXIT_ARROW_GAP = 1.5      # between an exit arrow tip and its hazard band


def _lanes(site: Site):
    conc = site.inner_rect(site.rooms["Concourse"])
    y_start = conc[1] + LANE_START_IN
    y_shift = -site.y_in + SHIFT_FROM_WALL
    doors = {}
    for op in site.openings("showroom"):
        if op.wall.id not in ("Lobby_W", "Lobby_E"):
            continue
        side = 1 if op.wall.c > 0 else -1
        room = site.room_at(op.wall.c + side * 5, op.at)
        doors.setdefault(side, []).append((op, room))
    out = []
    for side, items in doors.items():
        items.sort(key=lambda t: -t[0].at)               # door furthest north = innermost lane
        n = len(items)
        for k, (op, room) in enumerate(items):
            xs = side * (1 + LANE_PITCH * k)
            yh = y_shift - LANE_PITCH * k
            xr = side * (RUN_X + LANE_PITCH * k)
            x_end = op.wall.c + side * (op.wall.t / 2 + INTO_WING)
            pts = [(xs, y_start), (xs, yh), (xr, yh), (xr, op.at), (x_end, op.at)]
            radii = [R_FIRST + LANE_PITCH * (n - 1 - k), R_SECOND + LANE_PITCH * k, R_DOOR]
            parts = path_strips(pts, radii, LANE_W, Z0, Z1)
            parts.append(arrow_head((x_end, op.at), (side, 0.0), ARROW[0], ARROW[1], Z0, Z1))
            out.append(asm(f"LNE_{room.id}", G, LANE_MATERIALS[room.id], parts, kind="floor_marking",
                           collide=False, skip_bottom=True,
                           props=(("room", room.id), ("door", op.marker.name), ("name", room.name))))
    return out


def _hazards(site: Site, mezz_info: dict):
    zones = []
    for op in site.openings("track_exit", "bay_door"):
        w = op.wall
        toward = -1.0 if w.c > 0 else 1.0
        a, b = w.c + toward * w.t / 2, w.c + toward * (w.t / 2 + HAZARD_DEPTH)
        lo, hi = sorted((a, b))
        r = (op.u0, lo, op.u1, hi) if w.axis == "x" else (lo, op.u0, hi, op.u1)
        zones.append((op.tag, r))
    sx0, sx1 = mezz_info["stair_x"]
    foot = mezz_info["stair_foot"]
    zones.append(("MezzStair", (sx0, foot, sx1, foot + 2.0)))
    out = []
    for tag, r in zones:
        yel, blk = hazard_stripes(r, Z0, Z1, HAZARD_STRIPE)
        kw = dict(kind="floor_marking", collide=False, skip_bottom=True)
        out += [asm(f"MRK_Hazard_{tag}_Yellow", G, "M_Paint_Yellow", yel, **kw),
                asm(f"MRK_Hazard_{tag}_Black", G, "M_Paint_Black", blk, **kw)]
    return out


def _slots_and_arrows(site: Site):
    lines = []
    for m in site.markers("slot"):
        x, y, _ = m.position
        sx, sy, _ = m.size
        lines += rect_outline((x - sx / 2, y - sy / 2, x + sx / 2, y + sy / 2), SLOT_LINE, Z0, Z1)
    arrows = []
    exits = site.openings("track_exit")
    mid = min(exits, key=lambda o: abs(o.at))
    for y in AISLE_ARROW_Y:
        arrows += floor_arrow((mid.at, y), (0.0, 1.0), Z0, Z1)
    for op in exits:
        tip = op.wall.c - op.wall.t / 2 - HAZARD_DEPTH - EXIT_ARROW_GAP
        arrows += floor_arrow((op.at, tip - 5.0 - 2.6), (0.0, 1.0), Z0, Z1)
    kw = dict(kind="floor_marking", collide=False, skip_bottom=True)
    return [asm("MRK_Lobby_SlotLines", G, "M_Paint_White", lines, **kw),
            asm("MRK_Lobby_Arrows", G, "M_Paint_Yellow", arrows, **kw)]


def build(site: Site, mezz_info: dict):
    return _lanes(site) + _hazards(site, mezz_info) + _slots_and_arrows(site)
