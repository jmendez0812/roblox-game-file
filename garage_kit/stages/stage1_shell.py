"""Stage 1 — Shell & Layout blockout.

Produces: floor slabs per room, all walls with door/bay/window openings,
the lobby column grid + placeholder truss bearing lines, the track link
(apron, gate posts, gantry, threshold line), the ROOT_Pivot alignment nub,
and markers (anchors, openings, zones, car slots, mezzanine reserve).

Pure Python: returns a Plan. No bpy here.
"""

from __future__ import annotations

from .. import layout as L
from ..config import GROUPS
from ..plan import Box, Marker, Plan, Room
from ..walls import resolve_walls

G = GROUPS


def _floor_rect(room: Room, rooms: list[Room], walls) -> tuple[float, float, float, float]:
    """Room rect, pushed out under exterior walls (sides with no neighbour room)
    so the slab reaches the wall's outer face — no notch at the facade base."""
    x0, y0, x1, y1 = room.rect

    def neighbour(side: str) -> bool:
        for o in rooms:
            if o is room:
                continue
            ox0, oy0, ox1, oy1 = o.rect
            if side in ("W", "E"):
                line = x0 if side == "W" else x1
                other = ox1 if side == "W" else ox0
                if abs(other - line) < 1e-6 and min(y1, oy1) - max(y0, oy0) > 1e-6:
                    return True
            else:
                line = y0 if side == "S" else y1
                other = oy1 if side == "S" else oy0
                if abs(other - line) < 1e-6 and min(x1, ox1) - max(x0, ox0) > 1e-6:
                    return True
        return False

    def wall_t(side: str) -> float:
        for w in walls:  # a wall on this side's line that actually runs along this room
            if side in ("W", "E") and w.axis == "y" and abs(w.c - (x0 if side == "W" else x1)) < 1e-6:
                if min(y1, w.hi) - max(y0, w.lo) > 1e-6:
                    return w.t
            if side in ("S", "N") and w.axis == "x" and abs(w.c - (y0 if side == "S" else y1)) < 1e-6:
                if min(x1, w.hi) - max(x0, w.lo) > 1e-6:
                    return w.t
        return 0.0

    if not neighbour("W"):
        x0 -= wall_t("W") / 2
    if not neighbour("E"):
        x1 += wall_t("E") / 2
    if not neighbour("S"):
        y0 -= wall_t("S") / 2
    if not neighbour("N"):
        y1 += wall_t("N") / 2
    return (x0, y0, x1, y1)


def build() -> Plan:
    plan = Plan(stage=1)
    plan.rooms = list(L.ROOMS)
    plan.walls = resolve_walls(L.WALLS)

    # ---- Floors ------------------------------------------------------------
    for room in plan.rooms:
        x0, y0, x1, y1 = _floor_rect(room, plan.rooms, plan.walls)
        t = room.floor_thickness
        plan.boxes.append(Box(
            name=f"FLR_{room.id}", group=G["floors"],
            center=((x0 + x1) / 2, (y0 + y1) / 2, -t / 2), size=(x1 - x0, y1 - y0, t),
            material=room.floor_material, kind="floor", origin="top",
        ))

    # ---- Lobby column grid + placeholder truss bearing lines ---------------
    col = 2.0
    inner_x = L.LOBBY_X - L.T_EXT / 2 - col / 2          # column centre, flush to wall inner face
    inner_y = L.LOBBY_Y - L.T_EXT / 2 - col / 2
    col_h = L.H_LOBBY - 2.0                               # 2-stud bearing beam sits on top
    lines_y = [-inner_y] + [float(y) for y in range(-72, 73, 24)] + [inner_y]
    for side, x in (("W", -inner_x), ("E", inner_x)):
        for n, y in enumerate(lines_y, start=1):
            plan.boxes.append(Box(
                name=f"COL_Lobby_{side}_{n:02d}", group=G["structure"],
                center=(x, y, col_h / 2), size=(col, col, col_h), material="M_Steel_Dark", kind="column",
            ))
    for side, y in (("S", -inner_y), ("N", inner_y)):
        for n, x in enumerate((-24.0, 24.0), start=1):
            plan.boxes.append(Box(
                name=f"COL_Lobby_{side}_{n:02d}", group=G["structure"],
                center=(x, y, col_h / 2), size=(col, col, col_h), material="M_Steel_Dark", kind="column",
            ))
    span = 2 * (L.LOBBY_X - L.T_EXT / 2)
    for n, y in enumerate(lines_y, start=1):
        plan.boxes.append(Box(
            name=f"TRS_BearingLine_{n:02d}", group=G["structure"],
            center=(0.0, y, col_h + 1.0), size=(span, 1.0, 2.0), material="M_Steel_Dark",
            kind="truss_placeholder",
        ))

    # ---- Track link ---------------------------------------------------------
    W, P, CH = L.TRACK_LINK_WIDTH, L.TRACK_LINK_POST, L.TRACK_LINK_CLEAR_H
    gy = L.APRON_Y - P / 2
    beam = 4.0
    for side, sx in (("W", -1), ("E", 1)):
        plan.boxes.append(Box(
            name=f"TRK_GatePost_{side}", group=G["track"],
            center=(sx * (W / 2 + P / 2), gy, (CH + beam) / 2), size=(P, P, CH + beam),
            material="M_Steel_Dark", kind="gate_post",
        ))
    plan.boxes.append(Box(
        name="TRK_Gantry", group=G["track"],
        center=(0.0, gy, CH + beam / 2), size=(W, P, beam), material="M_Steel_Dark", kind="gate_beam",
    ))
    plan.boxes.append(Box(
        name="TRK_ThresholdLine", group=G["track"],
        center=(0.0, L.APRON_Y - 1.0, 0.1), size=(W, 2.0, 0.2), material="M_Marker_Track",
        kind="marker_strip", collide=False,
    ))
    plan.boxes.append(Box(
        name="TRK_GuideLine", group=G["track"],
        center=(0.0, (L.LOBBY_Y + 4 + L.APRON_Y - 4) / 2, 0.1), size=(1.0, L.APRON_Y - L.LOBBY_Y - 8, 0.2),
        material="M_Marker_Track", kind="marker_strip", collide=False,
    ))

    # ---- Root pivot nub (buried in the lobby slab; marks world origin) -----
    plan.boxes.append(Box(
        name="ROOT_Pivot", group=G["root"], center=(0.0, 0.0, -0.5), size=(0.5, 0.5, 0.5),
        material="M_Marker_Pivot", kind="pivot", origin="center", collide=False,
    ))

    # ---- Markers -------------------------------------------------------------
    m = plan.markers
    m.append(Marker("ANC_TrackLink", "anchor", (0.0, L.APRON_Y, 0.0), (0.0, 1.0, 0.0), (W, 1.0, CH),
                    (("note", "Garage road meets the track here; forward = drive-out direction"),)))
    m.append(Marker("ANC_PlayerSpawn", "anchor", (0.0, L.SOUTH_Y + 8, 0.0), (0.0, 1.0, 0.0)))
    m.append(Marker("ANC_LobbyCenter", "anchor", (0.0, 0.0, 0.0), (0.0, 1.0, 0.0)))

    for w in plan.walls:
        counts: dict[str, int] = {}
        for o in w.spec.openings:
            counts[o.kind] = counts.get(o.kind, 0) + 1
            m.append(Marker(
                f"OPN_{w.id}_{o.kind}_{counts[o.kind]:02d}", "opening", w.opening_world(o), w.w_dir(),
                (o.width, w.t, o.height), (("kind", o.kind), ("wall", w.id), ("sill", f"{o.sill:g}")),
            ))

    for room in plan.rooms:
        cx, cy = room.center
        sx, sy = room.size
        h = room.height or 1.0
        m.append(Marker(f"ZONE_{room.id}", "zone", (cx, cy, h / 2), (0.0, 1.0, 0.0), (sx, sy, h),
                        (("name", room.name), ("kind", room.kind))))

    slot_x = L.LOBBY_X - L.T_EXT / 2 - 12 - 12          # 12-stud walkway + half of a 24-deep slot
    for side, sx in (("W", -1), ("E", 1)):
        for n, y in enumerate(range(-72, 73, 24), start=1):
            m.append(Marker(f"SLOT_Lobby_{side}_{n:02d}", "slot", (sx * slot_x, float(y), 0.0),
                            (-sx * 1.0, 0.0, 0.0), (24.0, 16.0, 0.0)))

    m.append(Marker("RES_Mezzanine", "reserve", (0.0, -L.LOBBY_Y + 1 + 8, 18.0), (0.0, 1.0, 0.0),
                    (2 * (L.LOBBY_X - 1), 16.0, 1.0), (("deck_height", "18"), ("stage", "2"))))
    return plan
