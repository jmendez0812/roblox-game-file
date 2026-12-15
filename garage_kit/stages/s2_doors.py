"""Stage 2 — industrial roll-up doors on track_exit / showroom / bay_door openings.

Mounted on the wall face on the building-interior side (toward the lobby for
lobby walls, into the wing for exterior walls):
  * two guide channels flanking the opening (floor -> opening head),
  * a coil housing (chamfered box) above the opening,
  * the curtain: ribbed slats + bottom bar, hanging from the housing down to
    the door's resting height. The curtain is its own object in
    S2_DoorCurtains so it can be scripted (tween it up into the housing).

The curtain spans exactly the opening width in front of the hole, the guides
sit just outside it: nothing overlaps the wall.
"""

from __future__ import annotations

from ..config import GROUPS_S2
from ..kit import WallFrame
from .s2_site import Site, asm

GD, GC = GROUPS_S2["doors"], GROUPS_S2["curtains"]

GUIDE_W, GUIDE_D = 1.0, 0.6       # guide channel width (along wall) and depth (off the face)
HOUSING_H, HOUSING_D = 3.5, 2.0   # coil housing height and depth
CHAMFER = 0.6
SLAT_H = 1.0
SLAT_D = (0.35, 0.25)             # alternating slat depth -> ribbed curtain
BAR_H, BAR_D = 0.5, 0.5           # bottom bar
# clear height under the curtain's bottom bar, as a fraction of the opening height
REST_OPEN = {"track_exit": 0.7, "showroom": 1.0, "bay_door": 0.5}


def build(site: Site):
    out = []
    for op in site.openings("track_exit", "showroom", "bay_door"):
        w = op.wall
        f = WallFrame(w.axis, w.c, w.spec.base_z)
        toward = -1.0 if w.c > 0 else 1.0                   # interior side = toward the building centre
        face = toward * w.t / 2

        def W(d):
            return face + toward * d

        h, u0, u1 = op.top, op.u0, op.u1
        frame = [f.box(u0 - GUIDE_W, u0, op.sill, h, W(0), W(GUIDE_D)),
                 f.box(u1, u1 + GUIDE_W, op.sill, h, W(0), W(GUIDE_D))]
        prof = [(W(0), h), (W(HOUSING_D - CHAMFER), h), (W(HOUSING_D), h + CHAMFER),
                (W(HOUSING_D), h + HOUSING_H), (W(0), h + HOUSING_H)]
        frame.append(f.profile_vw(prof, u0 - GUIDE_W, u1 + GUIDE_W))
        # curtain: bottom bar at the resting height, ribbed slats up to the head
        bottom = op.sill + op.height * REST_OPEN[op.kind]
        bottom = min(bottom, h - BAR_H)
        curtain = [f.box(u0, u1, bottom, bottom + BAR_H, W(0), W(BAR_D))]
        z, k = bottom + BAR_H, 0
        while z < h - 1e-6:
            top = min(z + SLAT_H, h)
            curtain.append(f.box(u0, u1, z, top, W(0), W(SLAT_D[k % 2])))
            z, k = top, k + 1
        tag = op.tag
        props = (("opening", op.marker.name), ("rest_bottom", f"{bottom:g}"), ("closed_bottom", f"{op.sill:g}"),
                 ("open_bottom", f"{h - BAR_H:g}"))
        out += [asm(f"DOR_{tag}_Frame", GD, "M_Steel_Dark", frame, kind="door_frame", props=props),
                asm(f"DOR_{tag}_Curtain", GC, "M_Steel_Galvanized", curtain, kind="door_curtain", props=props)]
    return out
