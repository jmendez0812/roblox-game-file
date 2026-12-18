"""Aero's floor, walls, ceiling and lights for any wing, spaced from the wing's own size. No Blender here.

The wings are 72 studs wide, as Aero is, but deeper or shallower, so the ceiling is laid out from each wing's
rectangle in garage_kit/layout.py with Aero's spacing, and nothing is typed in by position. A model that would
stand in anything (a wall, a door housing, the paint booth, a prop, a clearance zone or a floor lane) is left
out, and left_out() lists it.
"""

import sys
from functools import lru_cache

from garage import aero_bay, solids
from garage.aero_bay import Place

TRUSS_PITCH = 17.4  # Along the wing, 4 per row, as in Aero.
ROW_PITCH = 18.0  # Between rows of trusses, and between hexagon lights.
LIGHT_SIDE = 17.0  # The two rows of lights, either side of the wing's middle.
DUCT_LENGTH = 11.7
DUCT_DROP = 2.5
INSET = 1.0  # The inside of a wing, from its wall centrelines.
TILE = aero_bay.TILE


def _rect(room_id):
    return solids.room_of(solids.plan(), room_id).rect


def _candidates(room_id):
    """Every model Aero's spacing would give the wing, before anything is left out."""
    x0, y0, x1, y1 = _rect(room_id)
    roof = solids.room_of(solids.plan(), room_id).height
    cx, cy, depth = (x0 + x1) / 2, (y0 + y1) / 2, y1 - y0
    lights = int(depth // ROW_PITCH)
    rows = lights - 1  # Between the lights, as in Aero, so the two never meet.
    places = []
    for r in range(rows):
        y = cy + ROW_PITCH * (r - (rows - 1) / 2)
        places += [Place("Truss", (cx + TRUSS_PITCH * (k - 1.5), y, roof)) for k in range(4)]
    ducts = int((depth - 2 * INSET) // DUCT_LENGTH)
    places += [Place("Duct", (cx, cy + DUCT_LENGTH * (k - (ducts - 1) / 2), roof - DUCT_DROP), 90)
               for k in range(ducts)]
    for x in (cx - LIGHT_SIDE, cx + LIGHT_SIDE):
        for k in range(lights):
            y = cy + ROW_PITCH * (k - (lights - 1) / 2)
            places += [Place("HexLight", (x, y, roof)), Place("HexLightGlow", (x, y, roof))]
    for x in (x0 + 14.2, x1 - 20.8):  # Aero's tape, from the same walls.
        places += [Place("TapeShort", (x, y1 - 6.4, 0.02)), Place("TapeShort", (x, y0 + 6.4, 0.02))]
    places += [Place("TapeLong", (x1 - 6.4, cy - 16.0, 0.02), 90),
               Place("TapeLong", (x1 - 6.4, cy + 16.0, 0.02), 90)]
    return places


@lru_cache(maxsize=8)
def _split(room_id):
    """(kept, left out). A hexagon light and its glow are kept or left out together."""
    report = _report()
    places = _candidates(room_id)
    hit = {i for i, p in enumerate(places)
           if solids.blocked(solids.plan(), room_id, p, report)}
    for i, p in enumerate(places):
        if p.asset == "HexLight" and (i in hit or i + 1 in hit):
            hit |= {i, i + 1}
    return ([p for i, p in enumerate(places) if i not in hit],
            [p for i, p in enumerate(places) if i in hit])


@lru_cache(maxsize=1)
def _report():
    import json
    import pathlib

    return json.loads((pathlib.Path(__file__).parent / "assets.json").read_text("utf-8"))


def left_out(room_id):
    return list(_split(room_id)[1])


def walls_of(room_id):
    """Names of the walls whose centreline runs along the room's edge."""
    x0, y0, x1, y1 = _rect(room_id)
    names = []
    for wall in solids.plan().walls:
        edge, (a, b) = ((y0, y1), (x0, x1)) if wall.axis == "x" else ((x0, x1), (y0, y1))
        along = min(wall.hi, b) - max(wall.lo, a)
        if along > INSET and any(abs(wall.c - e) < 1e-6 for e in edge):
            names.append(f"WAL_{wall.id}")
    return tuple(sorted(names))


def room(room_id, module_name=None):
    """The fields of a room module (see rooms.py). With `module_name`, placements() reads that module,
    so a room that adds SKINS later still writes them."""
    x0, y0, x1, y1 = _rect(room_id)
    roof = solids.room_of(solids.plan(), room_id).height
    fields = {
        "ROOM": room_id,
        "ROOF": roof,
        "SKINS": {},
        "REPLACED_ASSEMBLIES": (f"LGT_{room_id}",),
        "SURFACES": {f"FLR_{room_id}": "AeroFloor", f"ROF_{room_id}": "AeroCeiling"},
        "WALL_TILE": "AeroWall",
        "WALLS": walls_of(room_id),
        "INSIDE": ((x0 + INSET, y0 + INSET, 0.0), (x1 - INSET, y1 - INSET, roof)),
        "TILE": TILE,
        "scenery": lambda: list(_split(room_id)[0]),
    }
    if module_name:
        fields["placements"] = lambda report: aero_bay.room_placements(sys.modules[module_name], report)
    return fields
