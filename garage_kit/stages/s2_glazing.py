"""Stage 2 — glazing: window / storefront / entry frames + glass, paint booth shell.

Frames and panes sit INSIDE the Stage 1 wall holes (the hole volume is empty,
so nothing overlaps the wall); frames are narrower than the wall (a reveal),
glass is a thin pane centred in the wall. Each opening -> GLZ_<tag>_Frame
(M_Steel_Dark) + GLZ_<tag>_Glass (M_Glass).

The Paint wing gets a glass cleanroom / paint booth shell (BTH_PaintBooth_*)
plus a RES_PaintBooth marker that Stage 3 fills (extraction ceiling, props).
"""

from __future__ import annotations

from ..config import GROUPS_S2
from ..kit import WallFrame, glazing_grid
from ..plan import Marker
from .s2_site import Site, asm

G = GROUPS_S2["glazing"]

FRAME_W = 0.4                 # face width of frame members
FRAME_D = 0.8                 # frame depth across the wall (walls are 2 thick -> 0.6 reveal each side)
TRANSOM_FROM_TOP = 3.0        # storefronts >= 10 tall get a transom this far below the head
ENTRY_DOOR_H = 10.0           # entries: open doorway (walkable) under a glazed transom

BOOTH_SIZE = (28.0, 32.0)     # paint booth footprint (x, y) in the Paint wing's NW corner
BOOTH_INSET = (5.0, 3.0)      # from the Paint wing's west / north wall faces
BOOTH_H = 16.0
BOOTH_POST = 0.5
BOOTH_DOOR = (12.0, 10.0)     # opening in the booth's south face (w, h)


def _openings(site: Site):
    out = []
    for op in site.openings("window", "storefront", "entry"):
        w = op.wall
        f = WallFrame(w.axis, w.c, w.spec.base_z)
        kw = dict(frame_w=FRAME_W, frame_d=min(FRAME_D, w.t))
        if op.kind == "entry":
            frame, glass = glazing_grid(f, op.u0, op.u1, op.sill, op.top, sill=False,
                                        door=(op.u0, op.u1, ENTRY_DOOR_H), **kw)
        else:
            transom = op.top - TRANSOM_FROM_TOP if op.height >= 10 else None
            frame, glass = glazing_grid(f, op.u0, op.u1, op.sill, op.top, transom=transom, **kw)
        props = (("opening", op.marker.name),)
        out += [asm(f"GLZ_{op.tag}_Frame", G, "M_Steel_Dark", frame, kind="glazing_frame", props=props),
                asm(f"GLZ_{op.tag}_Glass", G, "M_Glass", glass, kind="glass", props=props)]
    return out


def _paint_booth(site: Site):
    ix0, iy0, ix1, iy1 = site.inner_rect(site.rooms["Paint"])
    x0 = ix0 + BOOTH_INSET[0]
    x1 = x0 + BOOTH_SIZE[0]
    y1 = iy1 - BOOTH_INSET[1]
    y0 = y1 - BOOTH_SIZE[1]
    p = BOOTH_POST
    kw = dict(frame_w=p, frame_d=p, max_pane=7.0)
    frame, glass = [], []
    dx = (x0 + x1) / 2
    door = (dx - BOOTH_DOOR[0] / 2, dx + BOOTH_DOOR[0] / 2, BOOTH_DOOR[1])
    # south + north faces own the corner posts; west + east faces fit between them
    for c, d in ((y0 + p / 2, door), (y1 - p / 2, None)):
        fr, gl = glazing_grid(WallFrame("x", c), x0, x1, 0.0, BOOTH_H, door=d, **kw)
        frame += fr
        glass += gl
    for c in (x0 + p / 2, x1 - p / 2):
        fr, gl = glazing_grid(WallFrame("y", c), y0 + p, y1 - p, 0.0, BOOTH_H, jambs=False, **kw)
        frame += fr
        glass += gl
    marker = Marker("RES_PaintBooth", "reserve", ((x0 + x1) / 2, (y0 + y1) / 2, 0.0), (0.0, -1.0, 0.0),
                    (x1 - x0 - 2 * p, y1 - y0 - 2 * p, BOOTH_H),
                    (("stage", "3"), ("note", "paint booth interior: extraction ceiling, car slot, lights")),
                    group=GROUPS_S2["markers"])
    return [asm("BTH_PaintBooth_Frame", G, "M_Steel_Galvanized", frame, kind="booth_frame"),
            asm("BTH_PaintBooth_Glass", G, "M_Glass", glass, kind="glass")], [marker]


def build(site: Site):
    booth, markers = _paint_booth(site)
    return _openings(site) + booth, markers

