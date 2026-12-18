"""The rooms whose props and surfaces have detailed models, in the order the game applies them.

Each room is a module with ROOM, SKINS, scenery(), REPLACED_ASSEMBLIES, SURFACES, WALL_TILE, WALLS,
INSIDE, TILE and placements(report). Aero comes first, as approved in its benchmark; the other wings
share its surfaces and ceiling through wing_shell.py.
"""

from garage import aero_bay, engine_bay, exhaust_bay, paint_bay, wheels_bay

ROOMS = [aero_bay, paint_bay, wheels_bay, engine_bay, exhaust_bay]


def placements(report):
    """What the game's lobby build reads: one entry per room, as aero_bay.placements gives it."""
    return {"rooms": [room.placements(report) for room in ROOMS]}
