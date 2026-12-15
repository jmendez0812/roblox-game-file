"""Stage 2 — mezzanine deck on RES_Mezzanine, access stair, east catwalk, railings.

  * Deck: the RES_Mezzanine footprint at its deck height, notched around the
    Stage 1 lobby columns that pass through it; edge beam + slim columns
    under the front edge (kept clear of the SLOT_* car bays).
  * Stair: steel stringers + floating diamond-plate treads from the deck
    front down to the lobby floor (west of the entry walkway).
  * Catwalk: along the east lobby wall at deck height, in front of the
    columns (above the roll-up housings), on knee brackets off each column.
  * Railings: posts + top/mid rail + toe board; glass observation panels on
    the centre bay of the deck front (overlooking the entry).
"""

from __future__ import annotations

from ..config import GROUPS_S2
from ..geom import Prism, clip_halfplane
from ..kit import railing, rect_minus
from .s2_site import FLOOR_Z, Site, asm

G = GROUPS_S2["mezz"]

DECK_T = 1.0
BEAM_W, BEAM_H = 1.0, 1.0
POST = 1.0                              # mezzanine support column (square)
POST_X = (12.0, 36.0, 60.0)             # |x| of support columns (12 flanks the entry walkway)
POST_SETBACK = 1.0                      # columns stand this far behind the front beam (clear of the slots)
OBSERVATION_GLASS = (-12.0, 12.0)       # x-range of the front railing with glass infill

CAT_W = 4.0                             # catwalk width
BRACKET_DROP, BRACKET_T = 4.0, 0.4
SIDE_BEAM = (0.4, 0.6)                  # catwalk inner edge beam (w, h)

STAIR_X = (-26.0, -20.0)                # stair width span (x)
RISE, RUN = 1.0, 1.25
TREAD_T = 0.35
STRINGER_W, STRINGER_D, STRINGER_UP = 0.4, 2.0, 0.5
HANDRAIL = dict(post=0.35, height=3.5, rail_h=0.3, spacing=5.0)
RAIL_POST = 0.4


def build(site: Site):
    res = site.marker("RES_Mezzanine")
    cx, cy, deck_top = res.position
    sx, sy, _ = res.size
    x0, x1 = cx - sx / 2, cx + sx / 2
    y0, front = cy - sy / 2, cy + sy / 2                 # deck runs from the south wall to `front`
    z0 = deck_top - DECK_T

    # ---- deck, notched around columns that pass through it ----------------
    holes = []
    for c in site.columns:
        if c.min[2] < deck_top and c.max[2] > z0:
            holes.append((c.min[0], c.min[1], c.max[0], c.max[1]))
    deck = [Prism.box((a, b, z0), (c, d, deck_top)) for a, b, c, d in rect_minus((x0, y0, x1, front), holes)]

    # ---- structure under the front edge -------------------------------------
    structure = [Prism.box((x0, front - BEAM_W, z0 - BEAM_H), (x1, front, z0))]
    for s in (-1, 1):
        for px in POST_X:
            x = s * px
            structure.append(Prism.box((x - POST / 2, front - BEAM_W - POST_SETBACK - POST, FLOOR_Z),
                                       (x + POST / 2, front - BEAM_W - POST_SETBACK, z0)))

    # ---- catwalk along the east wall, in front of the columns -----------------
    east_cols = [c for c in site.columns if c.max[0] >= site.x_in - 1e-6 and c.max[1] > front + 1e-6]
    cx1 = min(c.min[0] for c in east_cols)                              # column inner faces
    cx0 = cx1 - CAT_W
    cy1 = site.y_in
    cat_deck = [Prism.box((cx0, front, z0), (cx1, cy1, deck_top))]
    sw, sh = SIDE_BEAM
    cat_struct = [Prism.box((cx0, front, z0 - sh), (cx0 + sw, cy1, z0))]
    for c in east_cols:
        y = c.center[1]
        cat_struct.append(Prism.extrude([(cx1, z0 - BRACKET_DROP), (cx1, z0), (cx0 + sw, z0)], "xz",
                                        y - BRACKET_T / 2, y + BRACKET_T / 2))

    # ---- railings -------------------------------------------------------------
    p2 = RAIL_POST / 2
    ry = front - p2
    steel, glass = [], []
    for pts in ([(x0 + p2, ry), (STAIR_X[0] - p2, ry)],
                [(STAIR_X[1] + p2, ry), (cx0 + p2, ry), (cx0 + p2, cy1 - p2)]):
        st, gl = railing(pts, deck_top, post=RAIL_POST, glass_spans=[OBSERVATION_GLASS])
        steel += st
        glass += gl

    # ---- stair: front edge down to the floor, heading north -------------------
    sx0, sx1 = STAIR_X
    n_steps = round((deck_top - FLOOR_Z) / RISE)
    treads = []
    for i in range(1, n_steps):
        top = deck_top - i * RISE
        ya, yb = front + (i - 1) * RUN, front + i * RUN
        treads.append(Prism.box((sx0 + STRINGER_W, ya, top - TREAD_T), (sx1 - STRINGER_W, yb, top)))

    def T(y):  # stringer top line (above the nosings)
        return deck_top - (y - front) / RUN * RISE + STRINGER_UP

    y_far = front + (deck_top + STRINGER_UP + STRINGER_D) * RUN / RISE + 1
    prof = [(front, T(front) - STRINGER_D), (y_far, T(y_far) - STRINGER_D), (y_far, T(y_far)), (front, T(front))]
    prof = clip_halfplane(prof, (0.0, FLOOR_Z), (0.0, -1.0))          # sits on the floor
    stair_foot = front + (deck_top + STRINGER_UP - FLOOR_Z) * RUN / RISE
    stringers, handrails = [], []
    hp = HANDRAIL["post"] / 2
    for a in (sx0, sx1 - STRINGER_W):
        stringers.append(Prism.extrude(prof, "yz", a, a + STRINGER_W))
        mx = a + STRINGER_W / 2
        posts_y = []
        y = front + 0.5
        while y + hp < stair_foot - 1.0:
            posts_y.append(y)
            y += HANDRAIL["spacing"]
        ptop = HANDRAIL["height"] - HANDRAIL["rail_h"]
        for py in posts_y:
            ya, yb = py - hp, py + hp
            handrails.append(Prism.extrude([(ya, T(ya)), (yb, T(yb)), (yb, T(yb) + ptop), (ya, T(ya) + ptop)],
                                           "yz", mx - hp, mx + hp))
        ya, yb = front, posts_y[-1] + hp
        handrails.append(Prism.extrude([(ya, T(ya) + ptop), (yb, T(yb) + ptop), (yb, T(yb) + HANDRAIL["height"]),
                                        (ya, T(ya) + HANDRAIL["height"])], "yz", mx - hp, mx + hp))

    out = [
        asm("MEZ_Deck", G, "M_Steel_Plate", deck, kind="deck"),
        asm("MEZ_Structure", G, "M_Steel_Dark", structure, kind="mezz_structure"),
        asm("MEZ_Railing", G, "M_Steel_Dark", steel, kind="railing"),
        asm("MEZ_ObservationGlass", G, "M_Glass", glass, kind="glass"),
        asm("CAT_East_Deck", G, "M_Steel_Plate", cat_deck, kind="deck"),
        asm("CAT_East_Structure", G, "M_Steel_Dark", cat_struct, kind="mezz_structure"),
        asm("STR_Mezz_Treads", G, "M_Steel_Plate", treads, kind="stair"),
        asm("STR_Mezz_Stringers", G, "M_Steel_Dark", stringers, kind="stair"),
        asm("STR_Mezz_Handrails", G, "M_Steel_Dark", handrails, kind="railing"),
    ]
    info = dict(stair_x=STAIR_X, stair_foot=stair_foot, front=front, posts=[a for a in structure[1:]],
                catwalk=(cx0, front, cx1, cy1))
    return out, info
