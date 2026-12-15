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
}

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
EXPORT_GROUPS_STAGE1 = ["S1_Root", "S1_Floors", "S1_Walls", "S1_Structure", "S1_TrackLink"]


def to_roblox(v):
    """Blender (x, y, z) -> Roblox (x, y, z). Positions AND axis-aligned sizes."""
    x, y, z = v
    return (x, z, -y)


def to_roblox_size(s):
    """Axis-aligned box size: Blender (sx, sy, sz) -> Roblox (sx, sz, sy)."""
    sx, sy, sz = s
    return (sx, sz, sy)
