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
EXPORT_GROUPS_STAGE1 = ["S1_Root", "S1_Floors", "S1_Walls", "S1_Structure", "S1_TrackLink"]


def to_roblox(v):
    """Blender (x, y, z) -> Roblox (x, y, z). Positions AND axis-aligned sizes."""
    x, y, z = v
    return (x, z, -y)


def to_roblox_size(s):
    """Axis-aligned box size: Blender (sx, sy, sz) -> Roblox (sx, sz, sy)."""
    sx, sy, sz = s
    return (sx, sz, sy)
