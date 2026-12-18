"""What stands where in the Aero wing. No Blender in this file, so the tests can read it.

SKINS replaces the look of a prop from garage_kit, by the prop's name. Places are in the prop's own space:
origin on the floor at its center, front toward -Y. The prop's box, collision and prompts do not change.
"""

import math
import sys
from typing import NamedTuple

ROOM = "Aero"
ROOF = 28.0  # Underside of the wing's flat roof.

SILVER, WHITE, BLACK = (0.72, 0.74, 0.78), (0.95, 0.95, 0.95), (0.1, 0.105, 0.115)
RED, GRAPHITE = (0.62, 0.05, 0.06), (0.24, 0.26, 0.29)
PLAIN = (1.0, 1.0, 1.0)


class Place(NamedTuple):
    asset: str
    at: tuple = (0.0, 0.0, 0.0)
    yaw: float = 0.0  # Degrees, counterclockwise from above.
    tilt: float = 0.0  # Degrees. Lifts the back, as a hood propped on a shelf.
    tint: tuple = PLAIN  # Multiplies the texture: one set gives every paint color.
    scale: float = 1.0
    shadow: bool = True  # False where the shadow costs too much to draw: the brake sets.


def _with_glow(asset):
    return [Place(asset), Place(asset + "Glow")]


DECK = (0.5, 4.4, 8.3)

SKINS = {
    "AeroShelfA": _with_glow("Rack") + [
        Place("BumperSport", (-1.5, 0.1, DECK[0]), tint=SILVER, scale=0.95),
        Place("FenderRear", (3.0, -0.6, DECK[0]), tint=GRAPHITE),
        Place("HoodVented", (-2.3, 0, DECK[1]), tilt=36, tint=SILVER, scale=0.93),
        Place("HoodScoop", (2.3, 0, DECK[1]), tilt=36, tint=BLACK, scale=0.93),
        Place("WingGT", (-1.6, 0, DECK[2]), tint=BLACK),
        Place("FenderFront", (3.0, -0.4, DECK[2]), tint=RED),
    ],
    "AeroShelfB": _with_glow("Rack") + [
        Place("Diffuser", (-1.5, 0, DECK[0]), tint=GRAPHITE, scale=0.9),
        Place("FenderFront", (3.1, -0.5, DECK[0]), tint=SILVER, scale=0.95),
        Place("BumperStreet", (-1.5, 0, DECK[1]), tint=RED, scale=0.95),
        Place("FenderRear", (3.0, -0.5, DECK[1]), tint=WHITE),
        Place("WingTwin", (-1.5, 0.2, DECK[2]), tint=GRAPHITE),
    ],
    "FenderWall": _with_glow("FenderBoard") + [
        Place("FenderFront", (-2.0, -0.24, 6.5), tint=GRAPHITE),
        Place("FenderRear", (2.0, -0.24, 6.5), tint=GRAPHITE),
        Place("FenderFront", (-2.0, -0.24, 3.7), tint=SILVER),
        Place("FenderRear", (2.0, -0.24, 3.7), tint=SILVER),
    ],
    "BumperStand": [
        Place("BumperStand"),
        Place("BumperSport", (0, 0, 2.4), tint=BLACK, scale=0.93),
    ],
    "Workbench10x4": _with_glow("Workbench") + [Place("Splitter", (-1.2, -0.7, 3.2))],
}

# Existing lights that the hexagon lights replace.
REPLACED_ASSEMBLIES = ("LGT_Aero",)

# Tiling textures: {name prefix of a floor or roof: texture set}, as build.finish_building gives them.
# The walls around the wing are shared with the lobby and the other wings, so in game only their Aero
# side is covered, inside INSIDE.
SURFACES = {"FLR_Aero": "AeroFloor", "ROF_Aero": "AeroCeiling"}
WALL_TILE = "AeroWall"
WALLS = ("WAL_Aero_Exhaust", "WAL_Engine_Aero", "WAL_Lobby_E", "WAL_East_Outer")
INSIDE = ((73.0, -47.0, 0.0), (143.0, 23.0, ROOF))  # The wing inside its walls, (low, high).
TILE = 16.0  # Studs across a tile, as sheet_model.TILE.


def scenery():
    """Extra models, in the garage's own coordinates. None of them collide."""
    places = []
    for y in (-30.0, -12.0, 6.0):
        for k in range(4):
            places.append(Place("Truss", (82.0 + 17.4 * k, y, ROOF)))
    for k in range(6):
        places.append(Place("Duct", (108.0, -41.0 + 11.7 * k, ROOF - 2.5), 90))
    for x in (91.0, 125.0):
        for y in (-39.0, -21.0, -3.0, 15.0):
            places += [Place("HexLight", (x, y, ROOF)), Place("HexLightGlow", (x, y, ROOF))]
    places += [
        Place("ToolCabinet", (122.0, -27.4, 0), 270),
        Place("ToolCart", (116.4, -26.0, 0), 20),
        Place("ToolCart", (90.0, 5.0, 0), 65),
        Place("TapeLong", (137.6, -28.0, 0.02), 90),
        Place("TapeLong", (137.6, 4.0, 0.02), 90),
    ]
    for x in (86.2, 123.2):
        places += [Place("TapeShort", (x, 17.6, 0.02)), Place("TapeShort", (x, -41.6, 0.02))]
    for x, y, yaw in ((93.0, -10.0, 0), (103.0, -10.0, 90), (103.0, -2.0, 180), (93.0, -2.0, 270)):
        places.append(Place("TapeCorner", (x, y, 0.02), yaw))
    return places


def spin(point, place):
    """Where a point of an asset ends up, for a place."""
    x, y, z = (c * place.scale for c in point)
    tilt, yaw = math.radians(place.tilt), math.radians(place.yaw)
    y, z = y * math.cos(tilt) - z * math.sin(tilt), y * math.sin(tilt) + z * math.cos(tilt)
    x, y = x * math.cos(yaw) - y * math.sin(yaw), x * math.sin(yaw) + y * math.cos(yaw)
    return x + place.at[0], y + place.at[1], z + place.at[2]


def settled(place, bounds):
    """The same place, lifted so that a tilted asset rests on its surface instead of in it."""
    if not place.tilt:
        return place
    low, high = bounds
    corners = [spin((x, y, z), place) for x in (low[0], high[0]) for y in (low[1], high[1])
               for z in (low[2], high[2])]
    x, y, z = place.at
    return place._replace(at=(x, y, z + z - min(c[2] for c in corners)))


def box_of(place, bounds):
    """(low, high) of a placed asset."""
    low, high = bounds
    corners = [spin((x, y, z), place) for x in (low[0], high[0]) for y in (low[1], high[1])
               for z in (low[2], high[2])]
    return ([min(c[i] for c in corners) for i in range(3)],
            [max(c[i] for c in corners) for i in range(3)])


def _entry(place, report):
    entry = {"asset": place.asset, "at": [round(c, 4) for c in settled(place, (
        report[place.asset]["low"], report[place.asset]["high"])).at]}
    for key, default in (("yaw", 0.0), ("tilt", 0.0), ("scale", 1.0)):
        if getattr(place, key) != default:
            entry[key] = getattr(place, key)
    if place.tint != PLAIN:
        # SurfaceAppearance.Color multiplies the color map as it is stored, in sRGB, while Blender
        # multiplies linear light, so the tint is converted.
        entry["tint"] = [round(c ** (1 / 2.2), 4) for c in place.tint]
    if not place.shadow:
        entry["shadow"] = False
    return entry


def room_placements(room, report):
    """What the game's lobby build needs for one room module, in Blender's axes (up is the third number).

    props: for a prop of the room, models in the prop's own space. scenery: in the garage's.
    lights: centers of the light emitters that replace the room's old ones, under each hexagon.
    """
    scenery_now = room.scenery()
    hexes = [p for p in scenery_now if p.asset == "HexLight"]
    low = report["HexLight"]["low"]
    return {
        "room": room.ROOM,
        "replaced": list(room.REPLACED_ASSEMBLIES),
        "props": {name: [_entry(p, report) for p in places] for name, places in room.SKINS.items()},
        "scenery": [_entry(p, report) for p in scenery_now],
        "lights": [[p.at[0], p.at[1], round(p.at[2] + low[2] - 0.2, 4)] for p in hexes],
        "lightSize": round(2 * (report["HexLight"]["high"][0] - 0.4), 4),
        "surfaces": room.SURFACES,
        "walls": {"tile": room.WALL_TILE, "names": list(room.WALLS), "low": list(room.INSIDE[0]),
                  "high": list(room.INSIDE[1])},
        "tile": room.TILE,
    }


def placements(report):
    return room_placements(sys.modules[__name__], report)
