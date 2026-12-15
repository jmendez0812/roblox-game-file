"""STAGE 1 LAYOUT — the single source of truth for footprint, walls and openings.

Edit numbers HERE, then rebuild (Blender), regenerate the Luau manifest and
the SVG plan (see CLAUDE.md "Commands"). Everything else derives from this.

All values are studs. Blender axes: +X east, +Y north (track side), +Z up.
World origin (0, 0, 0) = centre of the Main Garage Lobby, at finished floor level.

PLAN (north/track at top)                                 x: -144 ... +144
                         TRACK  (link gate at y = +144)
                  +---------- track apron ----------+               y = +144
  +---------------+==== 3x track-exit bay doors ====+---------------+ y = +96
  |  PAINT, WRAPS |                                 | ENGINE, SUSP. |
  |  LIGHTS, TINT |                                 | & INTERIORS   |
  |               |                                 +---------------+ y = +24
  |               |        MAIN GARAGE LOBBY        |  AERO, BUMPERS|
  +---------------+ y=-24       144 x 192           |  SPOILERS, KIT|
  |  WHEELS, TIRES|                                 +---------------+ y = -48
  |  & BRAKES     |                                 |  EXHAUST,     |
  |               +---------------------------------+  INDUCTION &  | y = -96
  |               | PARTS SHOP | ENTRY | LOUNGE      |  DYNO         |
  +---------------+-------- concourse / street -----+---------------+ y = -136
"""

from __future__ import annotations

from .plan import Opening as O
from .plan import Room, WallSpec

# --------------------------------------------------------------------------
# Key dimensions
# --------------------------------------------------------------------------
LOBBY_X = 72.0          # lobby spans x in [-72, 72]   (144 wide)
LOBBY_Y = 96.0          # lobby spans y in [-96, 96]   (192 long)
WING_X = 144.0          # wings span from the lobby wall out to |x| = 144 (72 deep)
SOUTH_Y = -136.0        # south facade (street/entry side)
APRON_Y = 144.0         # north edge of the track apron == track link line

H_LOBBY = 44.0          # lobby eaves height (Stage 2 roof/trusses sit on this)
H_WING = 28.0           # wing eaves height
H_CONCOURSE = 24.0      # entry concourse height

T_EXT = 2.0             # exterior + lobby wall thickness
T_PART = 1.0            # light interior partition thickness

# Track link (gate where the garage road meets YOUR existing track).
TRACK_LINK_WIDTH = 96.0       # clear width between gate posts — set to your track's road width
TRACK_LINK_CLEAR_H = 24.0     # clear height under the gantry
TRACK_LINK_POST = 4.0         # gate post size (square)

# Standard opening sizes (w x h). Character ~5 studs, car ~6.5 x 5 x 16 studs.
TRACK_EXIT = (28.0, 20.0)     # roll-up bay door, lobby -> apron
SHOWROOM = (20.0, 16.0)       # wide roll-up into a wing (car-capable)
WALK = (8.0, 10.0)            # pedestrian door
ENTRY = (24.0, 14.0)          # concourse -> lobby main walk-through
WINDOW = (16.0, 8.0, 4.0)     # viewing window (w, h, sill)
SERVICE = (20.0, 16.0)        # exterior service/loading door on a wing


def _door(kind, at, size):
    return O(kind, at, size[0], size[1])


def _window(at, w=WINDOW[0], h=WINDOW[1], sill=WINDOW[2]):
    return O("window", at, w, h, sill)


# --------------------------------------------------------------------------
# Rooms (floors + zones). rect = (x0, y0, x1, y1) on wall centrelines.
# --------------------------------------------------------------------------
ROOMS: list[Room] = [
    Room("Lobby", "Main Garage Lobby", (-LOBBY_X, -LOBBY_Y, LOBBY_X, LOBBY_Y), H_LOBBY, "M_Concrete_Polished", "lobby"),
    Room("Paint", "Paint, Wraps, Lights & Window Tint", (-WING_X, -24, -LOBBY_X, LOBBY_Y), H_WING, "M_Concrete_Epoxy", "wing"),
    Room("Wheels", "Wheels, Tires & Brakes", (-WING_X, SOUTH_Y, -LOBBY_X, -24), H_WING, "M_Concrete_Epoxy", "wing"),
    Room("Engine", "Suspension, Engine & Interiors", (LOBBY_X, 24, WING_X, LOBBY_Y), H_WING, "M_Concrete_Epoxy", "wing"),
    Room("Aero", "Aero, Bumpers, Spoilers & Body Kits", (LOBBY_X, -48, WING_X, 24), H_WING, "M_Concrete_Epoxy", "wing"),
    Room("Exhaust", "Exhaust, Induction & Dyno", (LOBBY_X, SOUTH_Y, WING_X, -48), H_WING, "M_Concrete_Epoxy", "wing"),
    Room("PartsShop", "Parts Shop", (-LOBBY_X, SOUTH_Y, -24, -LOBBY_Y), H_CONCOURSE, "M_Concrete_Tile", "concourse"),
    Room("Concourse", "Entry Concourse", (-24, SOUTH_Y, 24, -LOBBY_Y), H_CONCOURSE, "M_Concrete_Tile", "concourse"),
    Room("Lounge", "Lounge & Cafe", (24, SOUTH_Y, LOBBY_X, -LOBBY_Y), H_CONCOURSE, "M_Concrete_Tile", "concourse"),
    Room("TrackApron", "Track Transition / Bay Exit", (-LOBBY_X, LOBBY_Y, LOBBY_X, APRON_Y), 0.0, "M_Asphalt", "exterior"),
]

# --------------------------------------------------------------------------
# Walls. Openings use WORLD coordinates along the wall axis (`at`).
# Lobby side walls have columns every 24 studs (y = -72, -48, ... 72):
# keep openings centred between them (y = ±12, ±36, ±60, ±84).
# --------------------------------------------------------------------------
WALLS: list[WallSpec] = [
    # ---- Main lobby ------------------------------------------------------
    WallSpec("Lobby_N", (-LOBBY_X, LOBBY_Y), (LOBBY_X, LOBBY_Y), H_LOBBY, T_EXT, "M_Wall_Panel", (
        _door("track_exit", -48, TRACK_EXIT),
        _door("track_exit", 0, TRACK_EXIT),
        _door("track_exit", 48, TRACK_EXIT),
    )),
    WallSpec("Lobby_S", (-LOBBY_X, -LOBBY_Y), (LOBBY_X, -LOBBY_Y), H_LOBBY, T_EXT, "M_Wall_Panel", (
        _window(-48, w=28),                       # parts shop view
        _door("entry", 0, ENTRY),                 # concourse -> lobby
        _window(48, w=28),                        # lounge view
    )),
    WallSpec("Lobby_W", (-LOBBY_X, -LOBBY_Y), (-LOBBY_X, LOBBY_Y), H_LOBBY, T_EXT, "M_Wall_Panel", (
        _window(-84),                             # Wheels
        _door("showroom", -60, SHOWROOM),         # Wheels
        _door("walk_door", -36, WALK),            # Wheels
        _door("walk_door", -12, WALK),            # Paint
        _window(12),                              # Paint
        _door("showroom", 36, SHOWROOM),          # Paint
        _window(60),                              # Paint
    )),
    WallSpec("Lobby_E", (LOBBY_X, -LOBBY_Y), (LOBBY_X, LOBBY_Y), H_LOBBY, T_EXT, "M_Wall_Panel", (
        _door("walk_door", -84, WALK),            # Exhaust
        _door("showroom", -60, SHOWROOM),         # Exhaust
        _door("walk_door", -36, WALK),            # Aero
        _door("showroom", -12, SHOWROOM),         # Aero
        _window(12),                              # Aero
        _door("walk_door", 36, WALK),             # Engine
        _door("showroom", 60, SHOWROOM),          # Engine
        _window(84),                              # Engine
    )),
    # ---- West wings ------------------------------------------------------
    WallSpec("Paint_N", (-WING_X, LOBBY_Y), (-LOBBY_X, LOBBY_Y), H_WING, T_EXT, "M_Wall_Panel"),
    WallSpec("West_Outer", (-WING_X, SOUTH_Y), (-WING_X, LOBBY_Y), H_WING, T_EXT, "M_Wall_Panel", (
        _door("bay_door", -80, SERVICE),          # Wheels service/alignment bay
    )),
    WallSpec("Paint_Wheels", (-WING_X, -24), (-LOBBY_X, -24), H_WING, T_EXT, "M_Wall_Partition", (
        _door("walk_door", -108, WALK),
    )),
    WallSpec("Wheels_Shop", (-LOBBY_X, SOUTH_Y), (-LOBBY_X, -LOBBY_Y), H_WING, T_EXT, "M_Wall_Partition", (
        _door("walk_door", -116, WALK),
    )),
    WallSpec("Wheels_S", (-WING_X, SOUTH_Y), (-LOBBY_X, SOUTH_Y), H_WING, T_EXT, "M_Wall_Panel"),
    # ---- East wings ------------------------------------------------------
    WallSpec("Engine_N", (LOBBY_X, LOBBY_Y), (WING_X, LOBBY_Y), H_WING, T_EXT, "M_Wall_Panel"),
    WallSpec("East_Outer", (WING_X, SOUTH_Y), (WING_X, LOBBY_Y), H_WING, T_EXT, "M_Wall_Panel", (
        _door("bay_door", -92, SERVICE),          # Dyno / loading bay
    )),
    WallSpec("Engine_Aero", (LOBBY_X, 24), (WING_X, 24), H_WING, T_EXT, "M_Wall_Partition", (
        _door("walk_door", 108, WALK),
    )),
    WallSpec("Aero_Exhaust", (LOBBY_X, -48), (WING_X, -48), H_WING, T_EXT, "M_Wall_Partition", (
        _door("walk_door", 108, WALK),
    )),
    WallSpec("Exhaust_Lounge", (LOBBY_X, SOUTH_Y), (LOBBY_X, -LOBBY_Y), H_WING, T_EXT, "M_Wall_Partition", (
        _door("walk_door", -116, WALK),
    )),
    WallSpec("Exhaust_S", (LOBBY_X, SOUTH_Y), (WING_X, SOUTH_Y), H_WING, T_EXT, "M_Wall_Panel"),
    # ---- Entry concourse -------------------------------------------------
    WallSpec("Concourse_S", (-LOBBY_X, SOUTH_Y), (LOBBY_X, SOUTH_Y), H_CONCOURSE, T_EXT, "M_Wall_Panel", (
        O("storefront", -48, 32, 12, 2),          # parts shop glazing
        _door("entry", 0, (16, 12)),              # main street entrance
        O("storefront", 48, 32, 12, 2),           # lounge glazing
    )),
    WallSpec("Shop_Entry", (-24, SOUTH_Y), (-24, -LOBBY_Y), H_CONCOURSE, T_PART, "M_Wall_Partition", (
        _door("walk_door", -116, (12, 10)),
    )),
    WallSpec("Lounge_Entry", (24, SOUTH_Y), (24, -LOBBY_Y), H_CONCOURSE, T_PART, "M_Wall_Partition", (
        _door("walk_door", -116, (12, 10)),
    )),
]
