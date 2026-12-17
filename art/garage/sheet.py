"""The workshop trim sheet: one texture that covers every rack, bench, truss and cabinet.

The sheet is 8 x 8 studs. Each strip runs along U and has its own material, and a model's face is mapped
onto the strip that suits it. No Blender in this file, so the tests can read it.
"""

SHEET = 8.0  # Studs across the sheet. At 1024 px that is 128 px per stud, as Roblox's own materials.
INSET = 0.03  # Studs left unused at each strip edge, so distant mipmaps do not bleed.

# name: height in studs, from the bottom of the sheet up.
HEIGHTS = {
    "perforated": 0.5,  # rack posts, with slots every half stud
    "beam": 0.5,  # rails with a pressed channel
    "steel": 1.0,  # plain dark painted steel
    "deck": 1.5,  # galvanized tread plate
    "board": 2.0,  # pegboard, holes every quarter stud
    "tape": 0.5,  # yellow and black floor tape
    "wood": 1.0,  # bench top
    "rubber": 0.5,
    "metal": 0.5,  # bright handles, tools and bolts
}


def strips():
    """{name: (bottom, top)} in studs."""
    result, at = {}, 0.0
    for name, height in HEIGHTS.items():
        result[name] = (at, at + height)
        at += height
    return result


STRIPS = strips()
