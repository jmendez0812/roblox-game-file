"""Stage 2 — overhead light fixtures (ref 02/03/04).

Every fixture is two objects: *_Frame (dark steel housing + hanger cables,
M_Steel_Dark) and *_Diffuser (M_Light_Emissive -> Roblox Neon, or swap for a
SurfaceLight later). Diffusers sit directly under the frame (touching).

  * Lobby: honeycomb hex clusters down the centre, one per truss line
    (flower / trio alternating), hung by cables from the truss bottom chord.
  * Lobby: a linear fixture over every SLOT_* car display slot (slots sit on
    the truss lines), hung from the bottom chord.
  * Wings + concourse rooms: a grid of linear fixtures (single hexes in the
    Paint wing) hung from the flat roof.
"""

from __future__ import annotations

from ..config import GROUPS_S2
from ..geom import Prism
from ..kit import hex_centers, hex_edges, mitred_segments
from .s2_site import Site, asm

G = GROUPS_S2["lights"]

HEX_R = 4.5                 # lobby hex circumradius (ring centreline)
HEX_Z = 33.0                # bottom of the lobby hex frames (diffuser hangs below)
FRAME_W, FRAME_H = 0.7, 0.5
DIFF_W, DIFF_H = 0.45, 0.2
CABLE = 0.15
LOBBY_CLUSTERS = ("trio", "flower")   # alternate along the truss lines, flower on y = 0

LIN_LEN, LIN_W, LIN_H = 14.0, 0.8, 0.5   # lobby slot light housing (along x)
LIN_Z = 34.0
WING_LIN_LEN = 12.0                      # wing fixtures run along y
WING_DROP = 4.0                          # housing top this far below the roof underside
WING_GRID = (18.0, 22.0)                 # target spacing (x, y)
WING_MARGIN = 9.0
WING_HEX_R = 3.0
WING_HEX_GRID = (24.0, 30.0)             # hex rooms use a coarser grid (bigger fixtures)
HEX_ROOMS = {"Paint"}                    # rooms with hex singles instead of linear strips


def _ring(centers, R, cx, cy, z):
    """Frame + diffuser prisms of a honeycomb cluster at (cx, cy) with frame bottom at z."""
    pts = [(cx + x, cy + y) for x, y in centers]
    edges, adj = hex_edges(pts, R)
    frame = [Prism.extrude(p, "xy", z, z + FRAME_H) for p in mitred_segments(edges, adj, FRAME_W)]
    diff = [Prism.extrude(p, "xy", z - DIFF_H, z) for p in mitred_segments(edges, adj, DIFF_W)]
    return frame, diff


def _cable(x, y, z0, z1):
    c = CABLE / 2
    return Prism.box((x - c, y - c, z0), (x + c, y + c, z1))


def _lobby_hex(site: Site):
    out = []
    chord_bottom = {round(b.center[1], 3): b.min[2] for b in site.truss_lines}
    lines = [b for b in site.truss_lines if abs(b.center[1]) < site.y_in - 4]   # skip end trusses at the walls
    for n, b in enumerate(lines, start=1):
        ty = b.center[1]
        idx = round(ty / 24.0)
        kind = "flower" if idx % 2 == 0 else "trio"
        centers = hex_centers(kind, HEX_R, flip=ty < 0)
        frame, diff = _ring(centers, HEX_R, 0.0, ty, HEX_Z)
        top = HEX_Z + FRAME_H
        zc = chord_bottom[round(ty, 3)]
        for x in (-2 * HEX_R, -HEX_R, HEX_R, 2 * HEX_R):     # ring vertices on the truss line
            frame.append(_cable(x, ty, top, zc))
        tag = f"LGT_Lobby_Hex_{n:02d}"
        out += [asm(f"{tag}_Frame", G, "M_Steel_Dark", frame, kind="light_frame", collide=False),
                asm(f"{tag}_Diffuser", G, "M_Light_Emissive", diff, kind="light_diffuser", collide=False,
                    props=(("cluster", kind),))]
    return out


def _lobby_slot_lights(site: Site):
    chord = {round(b.center[1], 3): b for b in site.truss_lines}
    frame, diff = [], []
    for m in site.markers("slot"):
        x, y, _ = m.position
        b = chord.get(round(y, 3))
        if b is None:
            continue
        x0, x1 = x - LIN_LEN / 2, x + LIN_LEN / 2
        frame.append(Prism.box((x0, y - LIN_W / 2, LIN_Z), (x1, y + LIN_W / 2, LIN_Z + LIN_H)))
        diff.append(Prism.box((x0 + 0.4, y - DIFF_W / 2, LIN_Z - DIFF_H), (x1 - 0.4, y + DIFF_W / 2, LIN_Z)))
        for cx in (x0 + 2, x1 - 2):
            frame.append(_cable(cx, y, LIN_Z + LIN_H, b.min[2]))
    return [asm("LGT_Lobby_SlotLights_Frame", G, "M_Steel_Dark", frame, kind="light_frame", collide=False),
            asm("LGT_Lobby_SlotLights_Diffuser", G, "M_Light_Emissive", diff, kind="light_diffuser", collide=False)]


def _grid(lo, hi, step):
    span = hi - lo
    n = max(1, round(span / step) + 1) if span > 0 else 1
    return [lo + span / 2] if n == 1 else [lo + span * k / (n - 1) for k in range(n)]


def _room_lights(site: Site):
    out = []
    for r in site.rooms.values():
        if r.kind not in ("wing", "concourse"):
            continue
        x0, y0, x1, y1 = site.inner_rect(r)
        roof_under = r.height
        top = roof_under - WING_DROP
        frame, diff = [], []
        step = WING_HEX_GRID if r.id in HEX_ROOMS else WING_GRID
        xs = _grid(x0 + WING_MARGIN, x1 - WING_MARGIN, step[0])
        ys = _grid(y0 + WING_MARGIN, y1 - WING_MARGIN, step[1])
        for x in xs:
            for y in ys:
                if r.id in HEX_ROOMS:
                    f, d = _ring(hex_centers("single", WING_HEX_R), WING_HEX_R, x, y, top - FRAME_H)
                    frame += f
                    diff += d
                    for cx in (x - WING_HEX_R, x + WING_HEX_R):
                        frame.append(_cable(cx, y, top, roof_under))
                else:
                    ya, yb = y - WING_LIN_LEN / 2, y + WING_LIN_LEN / 2
                    frame.append(Prism.box((x - LIN_W / 2, ya, top - LIN_H), (x + LIN_W / 2, yb, top)))
                    diff.append(Prism.box((x - DIFF_W / 2, ya + 0.4, top - LIN_H - DIFF_H),
                                          (x + DIFF_W / 2, yb - 0.4, top - LIN_H)))
                    for cy in (ya + 2, yb - 2):
                        frame.append(_cable(x, cy, top, roof_under))
        out += [asm(f"LGT_{r.id}_Frame", G, "M_Steel_Dark", frame, kind="light_frame", collide=False),
                asm(f"LGT_{r.id}_Diffuser", G, "M_Light_Emissive", diff, kind="light_diffuser", collide=False)]
    return out


def build(site: Site):
    return _lobby_hex(site) + _lobby_slot_lights(site) + _room_lights(site)
