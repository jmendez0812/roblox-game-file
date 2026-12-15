"""Global constants shared by every stage and every backend.

Pure Python: no bpy import, so tools/tests can use it outside Blender.

UNITS
-----
1 Blender unit == 1 Roblox stud. Everything in this repo is authored in studs.
Real-world reference: 1 stud ~= 0.28 m (a 1.75 m person ~= 6.25 studs; the
default R15 avatar is ~5 studs). See CLAUDE.md "Units & axes".

AXES
----
Blender:  +X = east, +Y = north (toward the track), +Z = up.
Roblox:   +X = east, +Y = up, -Z = north.
Conversion (Blender -> Roblox): (x, y, z) -> (x, z, -y). See to_roblox().
"""

from __future__ import annotations

# --------------------------------------------------------------------------
# Grid / snapping
# --------------------------------------------------------------------------
GRID = 4.0            # footprint snap grid (room corners, wall lines) in studs
FINE_GRID = 2.0       # snap for opening centres/widths and heights
COLUMN_BAY = 24.0     # structural column spacing along the lobby's long walls
UV_TILE = 8.0         # studs per UV unit (world-space box mapping => consistent texel density)

# --------------------------------------------------------------------------
# Roblox limits / budgets (checked by the validator and build summary)
# --------------------------------------------------------------------------
ROBLOX_MAX_TRIS_PER_MESH = 20_000   # MeshPart triangle cap at time of writing
ROBLOX_MAX_PART_SIZE = 2048.0       # max size of a single part along any axis
STAGE_TRI_BUDGET = {                # soft budget for the whole stage's exported meshes
    1: 6_000,
    2: 40_000,
    3: 150_000,
    4: 200_000,
}

# --------------------------------------------------------------------------
# Materials (Roblox-friendly names). One entry per material slot.
#   roblox    : Enum.Material name used by the Luau Part blockout builder
#   rgb       : sRGB 0-255 base colour (Blender viewport/PBR + Roblox Part.Color)
#   roughness / metallic : PBR hints for Blender + later SurfaceAppearance
#   plan      : hex colour used in the SVG floor plan
# Stage 2+ adds glass, lane paint, light housings etc. Keep names stable —
# Roblox MaterialVariants / SurfaceAppearances are matched by these names.
# --------------------------------------------------------------------------
MATERIALS: dict[str, dict] = {
    "M_Concrete_Polished": dict(roblox="Concrete", rgb=(58, 60, 64), roughness=0.35, metallic=0.0, plan="#3a3c40"),
    "M_Concrete_Epoxy":    dict(roblox="SmoothPlastic", rgb=(66, 69, 74), roughness=0.45, metallic=0.0, plan="#42454a"),
    "M_Concrete_Tile":     dict(roblox="Slate", rgb=(92, 94, 98), roughness=0.5, metallic=0.0, plan="#5c5e62"),
    "M_Asphalt":           dict(roblox="Asphalt", rgb=(42, 43, 46), roughness=0.9, metallic=0.0, plan="#2a2b2e"),
    "M_Wall_Panel":        dict(roblox="Concrete", rgb=(78, 80, 85), roughness=0.7, metallic=0.1, plan="#16171a"),
    "M_Wall_Partition":    dict(roblox="Concrete", rgb=(96, 98, 103), roughness=0.7, metallic=0.0, plan="#26272b"),
    "M_Steel_Dark":        dict(roblox="Metal", rgb=(38, 40, 44), roughness=0.4, metallic=0.9, plan="#0d0e10"),
    "M_Marker_Track":      dict(roblox="Neon", rgb=(255, 196, 0), roughness=0.5, metallic=0.0, plan="#ffc400"),
    "M_Marker_Pivot":      dict(roblox="Neon", rgb=(0, 255, 140), roughness=0.5, metallic=0.0, plan="#00ff8c"),
    # ---- Stage 2 ---------------------------------------------------------
    # transparency: Roblox Part.Transparency / Blender alpha. emission: Blender strength.
    "M_Steel_Galvanized":  dict(roblox="Metal", rgb=(132, 137, 143), roughness=0.45, metallic=0.8, plan="#848990"),
    "M_Steel_Plate":       dict(roblox="DiamondPlate", rgb=(74, 77, 82), roughness=0.5, metallic=0.7, plan="#4a4d52"),
    "M_Roof_Metal":        dict(roblox="CorrugatedSteel", rgb=(50, 53, 58), roughness=0.55, metallic=0.6, plan="#32353a"),
    "M_Glass":             dict(roblox="Glass", rgb=(165, 200, 222), roughness=0.05, metallic=0.0, plan="#9ad0ff",
                                transparency=0.65),
    "M_Light_Emissive":    dict(roblox="Neon", rgb=(236, 244, 255), roughness=0.3, metallic=0.0, plan="#eef4ff",
                                emission=12.0),
    "M_Paint_White":       dict(roblox="SmoothPlastic", rgb=(224, 224, 224), roughness=0.5, metallic=0.0, plan="#e0e0e0"),
    "M_Paint_Yellow":      dict(roblox="SmoothPlastic", rgb=(242, 201, 76), roughness=0.5, metallic=0.0, plan="#f2c94c"),
    "M_Paint_Black":       dict(roblox="SmoothPlastic", rgb=(20, 20, 22), roughness=0.5, metallic=0.0, plan="#141416"),
    "M_Paint_Blue":        dict(roblox="SmoothPlastic", rgb=(47, 128, 237), roughness=0.5, metallic=0.0, plan="#2f80ed"),
    "M_Paint_Purple":      dict(roblox="SmoothPlastic", rgb=(155, 81, 224), roughness=0.5, metallic=0.0, plan="#9b51e0"),
    "M_Paint_Green":       dict(roblox="SmoothPlastic", rgb=(39, 174, 96), roughness=0.5, metallic=0.0, plan="#27ae60"),
    "M_Paint_Red":         dict(roblox="SmoothPlastic", rgb=(235, 87, 87), roughness=0.5, metallic=0.0, plan="#eb5757"),
    # ---- Stage 3 (props) -------------------------------------------------
    # Roblox enum names "Rubber", "Leather", "Cardboard" are newer materials:
    # GarageBlockout falls back to SmoothPlastic if the enum is missing.
    "M_Paint_Orange":      dict(roblox="SmoothPlastic", rgb=(242, 140, 40), roughness=0.5, metallic=0.0, plan="#f28c28"),
    "M_Paint_Teal":        dict(roblox="SmoothPlastic", rgb=(32, 186, 176), roughness=0.5, metallic=0.0, plan="#20bab0"),
    "M_Paint_Pink":        dict(roblox="SmoothPlastic", rgb=(235, 87, 170), roughness=0.5, metallic=0.0, plan="#eb57aa"),
    "M_Steel_Red":         dict(roblox="Metal", rgb=(176, 32, 36), roughness=0.4, metallic=0.6, plan="#b02024"),
    "M_Steel_Blue":        dict(roblox="Metal", rgb=(32, 86, 168), roughness=0.4, metallic=0.6, plan="#2056a8"),
    "M_Chrome":            dict(roblox="Metal", rgb=(206, 210, 216), roughness=0.15, metallic=1.0, plan="#ced2d8"),
    "M_Metal_Bronze":      dict(roblox="Metal", rgb=(150, 112, 62), roughness=0.3, metallic=0.9, plan="#96703e"),
    "M_Metal_Titanium":    dict(roblox="Metal", rgb=(96, 92, 168), roughness=0.25, metallic=0.9, plan="#605ca8"),
    "M_Aluminium_Cast":    dict(roblox="Metal", rgb=(150, 153, 158), roughness=0.5, metallic=0.8, plan="#96999e"),
    "M_Rubber_Tire":       dict(roblox="Rubber", rgb=(30, 30, 32), roughness=0.85, metallic=0.0, plan="#1e1e20"),
    "M_Carbon":            dict(roblox="Fabric", rgb=(34, 35, 38), roughness=0.3, metallic=0.2, plan="#222326"),
    "M_Plastic_Dark":      dict(roblox="SmoothPlastic", rgb=(28, 29, 32), roughness=0.5, metallic=0.0, plan="#1c1d20"),
    "M_Plastic_White":     dict(roblox="SmoothPlastic", rgb=(226, 228, 231), roughness=0.5, metallic=0.0, plan="#e2e4e7"),
    "M_Pegboard":          dict(roblox="SmoothPlastic", rgb=(64, 66, 71), roughness=0.6, metallic=0.1, plan="#404247"),
    "M_Wood_Top":          dict(roblox="Wood", rgb=(134, 98, 64), roughness=0.6, metallic=0.0, plan="#866240"),
    "M_Wood_Pallet":       dict(roblox="WoodPlanks", rgb=(168, 132, 88), roughness=0.8, metallic=0.0, plan="#a88458"),
    "M_Fabric_Seat":       dict(roblox="Fabric", rgb=(24, 24, 27), roughness=0.9, metallic=0.0, plan="#18181b"),
    "M_Fabric_Sofa":       dict(roblox="Fabric", rgb=(72, 76, 84), roughness=0.9, metallic=0.0, plan="#484c54"),
    "M_Stone_Counter":     dict(roblox="Marble", rgb=(46, 47, 52), roughness=0.25, metallic=0.0, plan="#2e2f34"),
    "M_Cardboard":         dict(roblox="Cardboard", rgb=(176, 136, 90), roughness=0.9, metallic=0.0, plan="#b0885a"),
    "M_Filter_White":      dict(roblox="Fabric", rgb=(236, 238, 240), roughness=0.9, metallic=0.0, plan="#eceef0"),
    "M_Grate":             dict(roblox="DiamondPlate", rgb=(86, 90, 96), roughness=0.5, metallic=0.8, plan="#565a60"),
    "M_Screen_Emissive":   dict(roblox="Neon", rgb=(86, 170, 255), roughness=0.3, metallic=0.0, plan="#56aaff",
                                emission=4.0),
    "M_Light_Red":         dict(roblox="Neon", rgb=(255, 40, 48), roughness=0.3, metallic=0.0, plan="#ff2830",
                                emission=6.0),
    # ---- Stage 4 (signage, tint station, fence, hero cars, collision) -----
    # Sign face panels carry a SurfaceGui (GarageSigns.luau); LED edges are Neon in the wing's lane colour.
    "M_Sign_Face":         dict(roblox="SmoothPlastic", rgb=(17, 18, 21), roughness=0.6, metallic=0.0, plan="#111215"),
    "M_Neon_White":        dict(roblox="Neon", rgb=(232, 242, 255), roughness=0.3, metallic=0.0, plan="#e8f2ff",
                                emission=8.0),
    "M_Neon_Blue":         dict(roblox="Neon", rgb=(64, 150, 255), roughness=0.3, metallic=0.0, plan="#4096ff",
                                emission=8.0),
    "M_Neon_Yellow":       dict(roblox="Neon", rgb=(255, 206, 70), roughness=0.3, metallic=0.0, plan="#ffce46",
                                emission=8.0),
    "M_Neon_Purple":       dict(roblox="Neon", rgb=(176, 96, 255), roughness=0.3, metallic=0.0, plan="#b060ff",
                                emission=8.0),
    "M_Neon_Green":        dict(roblox="Neon", rgb=(50, 220, 120), roughness=0.3, metallic=0.0, plan="#32dc78",
                                emission=8.0),
    "M_Neon_Red":          dict(roblox="Neon", rgb=(255, 80, 80), roughness=0.3, metallic=0.0, plan="#ff5050",
                                emission=8.0),
    "M_Neon_Teal":         dict(roblox="Neon", rgb=(40, 230, 210), roughness=0.3, metallic=0.0, plan="#28e6d2",
                                emission=8.0),
    # window-tint test panes (VLT 50 / 35 / 20 / 5 %)
    "M_Tint_50":           dict(roblox="Glass", rgb=(120, 140, 150), roughness=0.05, metallic=0.0, plan="#788c96",
                                transparency=0.5),
    "M_Tint_35":           dict(roblox="Glass", rgb=(80, 92, 100), roughness=0.05, metallic=0.0, plan="#505c64",
                                transparency=0.35),
    "M_Tint_20":           dict(roblox="Glass", rgb=(48, 54, 60), roughness=0.05, metallic=0.0, plan="#30363c",
                                transparency=0.2),
    "M_Tint_5":            dict(roblox="Glass", rgb=(22, 24, 27), roughness=0.05, metallic=0.0, plan="#16181b",
                                transparency=0.08),
    "M_Film_Roll":         dict(roblox="SmoothPlastic", rgb=(40, 44, 50), roughness=0.3, metallic=0.2, plan="#282c32"),
    "M_Fence_Mesh":        dict(roblox="DiamondPlate", rgb=(70, 74, 80), roughness=0.5, metallic=0.7, plan="#464a50",
                                transparency=0.45),
    "M_Steel_Tube":        dict(roblox="Metal", rgb=(28, 29, 32), roughness=0.35, metallic=0.85, plan="#1c1d20"),
    # hero car paints (metallic) + car glass
    "M_CarPaint_Red":      dict(roblox="SmoothPlastic", rgb=(196, 24, 30), roughness=0.2, metallic=0.6, plan="#c4181e"),
    "M_CarPaint_Blue":     dict(roblox="SmoothPlastic", rgb=(28, 92, 210), roughness=0.2, metallic=0.6, plan="#1c5cd2"),
    "M_CarPaint_Orange":   dict(roblox="SmoothPlastic", rgb=(240, 120, 20), roughness=0.2, metallic=0.6, plan="#f07814"),
    "M_CarPaint_Purple":   dict(roblox="SmoothPlastic", rgb=(120, 52, 200), roughness=0.2, metallic=0.6, plan="#7834c8"),
    "M_CarPaint_Silver":   dict(roblox="SmoothPlastic", rgb=(176, 180, 188), roughness=0.2, metallic=0.8, plan="#b0b4bc"),
    "M_CarPaint_Lime":     dict(roblox="SmoothPlastic", rgb=(130, 220, 40), roughness=0.2, metallic=0.6, plan="#82dc28"),
    "M_Glass_Car":         dict(roblox="Glass", rgb=(30, 36, 44), roughness=0.05, metallic=0.0, plan="#1e242c",
                                transparency=0.3),
    # invisible collision proxies (COL_* meshes / Parts): never rendered
    "M_Collision":         dict(roblox="SmoothPlastic", rgb=(255, 0, 255), roughness=1.0, metallic=0.0, plan="#ff00ff",
                                transparency=1.0),
}

# Lane colour -> Neon material for sign LED edges (Stage 4), keyed by room id.
SIGN_ACCENTS: dict[str, str] = {
    "Wheels": "M_Neon_Blue",
    "Paint": "M_Neon_Yellow",
    "Engine": "M_Neon_Purple",
    "Aero": "M_Neon_Green",
    "Exhaust": "M_Neon_Red",
}

# Colour cycle for wrap rolls, swatch chips, coilover springs (Stage 3).
PAINT_PALETTE = ["M_Paint_Red", "M_Paint_Orange", "M_Paint_Yellow", "M_Paint_Green", "M_Paint_Teal",
                 "M_Paint_Blue", "M_Paint_Purple", "M_Paint_Pink", "M_Paint_White", "M_Paint_Black"]

# Colour-coded guide lanes (used by Stage 2 floor markings; listed now so the
# plan, docs and later stages agree). Keyed by room id.
LANE_COLORS: dict[str, str] = {
    "Wheels":    "#2f80ed",  # blue
    "Paint":     "#f2c94c",  # yellow
    "Engine":    "#9b51e0",  # purple
    "Aero":      "#27ae60",  # green
    "Exhaust":   "#eb5757",  # red
    "Concourse": "#e0e0e0",  # white
    "TrackLink": "#ffc400",  # amber
}

# Floor-paint material per lane (Stage 2 LNE_* objects). Colours match LANE_COLORS.
LANE_MATERIALS: dict[str, str] = {
    "Wheels": "M_Paint_Blue",
    "Paint": "M_Paint_Yellow",
    "Engine": "M_Paint_Purple",
    "Aero": "M_Paint_Green",
    "Exhaust": "M_Paint_Red",
    "Concourse": "M_Paint_White",
    "TrackLink": "M_Marker_Track",
}

# --------------------------------------------------------------------------
# Collections / groups. Every generated object belongs to exactly one.
# Stage prefix keeps later stages from colliding (S2_Glass, S3_Props_...).
# --------------------------------------------------------------------------
GROUPS = {
    "root":      "S1_Root",
    "floors":    "S1_Floors",
    "walls":     "S1_Walls",
    "structure": "S1_Structure",
    "track":     "S1_TrackLink",
    "markers":   "S1_Markers",   # empties only — never exported as meshes
}
GROUPS_S2 = {
    "roof":      "S2_Roof",          # lobby pitched roof + skylights + wing flat roofs (hide for top-down shots)
    "structure": "S2_Structure",     # steel trusses + purlins (replace S1 TRS_BearingLine placeholders)
    "lights":    "S2_Lights",        # hex + linear fixtures: *_Frame (steel) / *_Diffuser (Neon)
    "glazing":   "S2_Glazing",       # window/storefront/entry frames + glass, paint booth shell
    "doors":     "S2_Doors",         # roll-up door guides + coil housings
    "curtains":  "S2_DoorCurtains",  # roll-up door curtains (separate so they can be scripted)
    "mezz":      "S2_Mezzanine",     # deck, catwalk, stairs, railings
    "floor":     "S2_FloorMarkings", # lanes, hazard stripes, slot outlines, arrows (decals, no collision)
    "markers":   "S2_Markers",       # empties only (e.g. RES_PaintBooth for Stage 3)
}
GROUPS_S3 = {                        # Stage 3 props, one folder per area (PRP_* instances)
    "Lobby":     "S3_Lobby",          # lifts on SLOT_*, tool chests / carts, concierge island
    "Paint":     "S3_Paint",          # booth fit-out, wrap racks, swatch walls, light displays
    "Wheels":    "S3_Wheels",         # rim + tire racks, brake boards, tire machines, alignment rack
    "Engine":    "S3_Engine",         # engines, coilover / steering boards, seats, workbenches
    "Aero":      "S3_Aero",           # pallet shelving with body parts, fender wall, bumper stand
    "Exhaust":   "S3_Exhaust",        # dyno bay + console + fan, exhaust / turbo boards
    "PartsShop": "S3_Concourse",      # counters, checkout, shelving
    "Concourse": "S3_Concourse",      # welcome desk, info kiosks
    "Lounge":    "S3_Concourse",      # cafe bar, back counter, vending, tables
    "markers":   "S3_Markers",        # CLR_* clearance zones (empties only)
}
GROUPS_S4 = {                        # Stage 4
    "signs":     "S4_Signage",        # SGN_* wall / door / section / facade signs + hanging arrow boards
    "floor":     "S4_FloorMarkings",  # MRK_CarSpawn_* pad brackets (floor paint, no collision)
    "Paint":     "S4_Paint",          # window-tint station
    "Engine":    "S4_Engine",         # roll-cage display + jig
    "Exhaust":   "S4_Exhaust",        # dyno safety fence
    "Lobby":     "S4_HeroCars",       # hero display cars (lobby lifts, alignment rack, dyno)
    "Wheels":    "S4_HeroCars",
    "markers":   "S4_Markers",        # ANC_CarSpawn_* (empties only)
    "text":      "S4_SignTextPreview",  # Blender-only text objects for previews (never exported)
}
# Groups that exist in Blender for previews only (not exported to .glb/.fbx).
PREVIEW_ONLY_GROUPS = {GROUPS_S4["text"]}

# Circulation that Stage 3 props must leave open (checked by the validator).
# A prop part that starts below `head` studs must not cover a CLR_* zone or come
# within `lane` studs (each side) of a coloured LNE_* floor lane.
CLEARANCE = {
    "head": 8.0,
    "lane": 1.5,
    "door_margin": 1.0,              # zone extends past each door jamb
    "door_depth": {"walk_door": 6.0, "entry": 8.0, "showroom": 10.0, "track_exit": 14.0, "bay_door": 12.0},
    "spawn": 8.0,                    # square around ANC_PlayerSpawn
    "aisle_edge": 24.0,              # |x| of the lobby drive-aisle edge: slot drive-out paths reach it
    # Stage 4
    "vehicle": 22.0,                 # hanging signs: bottom at least this high (track exit 20 + 2)
    "car": (7.0, 16.0, 5.0),         # player car envelope (w, l, h) kept free above a spawn pad's deck
    "car_ground": 0.35,              # ... starting this high (ride height: drive-over plates / ramps fit under)
}

EXPORT_GROUPS_STAGE1 = ["S1_Root", "S1_Floors", "S1_Walls", "S1_Structure", "S1_TrackLink"]


def to_roblox(v):
    """Blender (x, y, z) -> Roblox (x, y, z). Positions AND axis-aligned sizes."""
    x, y, z = v
    return (x, z, -y)


def to_roblox_size(s):
    """Axis-aligned box size: Blender (sx, sy, sz) -> Roblox (sx, sz, sy)."""
    sx, sy, sz = s
    return (sx, sz, sy)
