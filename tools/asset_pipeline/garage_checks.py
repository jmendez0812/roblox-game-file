"""Rules for the garage's models, as plain functions over the measured report. No Blender here.

Each check returns a list of problems in plain words. An empty list means it passed.
"""

import hashlib
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT), str(ROOT / "art")]
from garage import aero_bay, rooms, solids  # noqa: E402
from garage.sheet import HEIGHTS, STRIPS  # noqa: E402

MAX_TRIANGLES = 10000  # For one mesh. Roblox allows 20,000.
WING_UNIQUE = 45000
WING_DRAWN = 110000
WING_INSTANCES = 180
MAX_LIGHTS = 12
OVERHANG = 0.3  # Studs a part on display may stick out of its prop's collision box.
HEAD = 6.5  # Scenery above this height blocks nobody.
MAPS = ("ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap")


def check_asset(name, entry):
    problems = []
    if not 0 < entry["triangles"] <= MAX_TRIANGLES:
        problems.append(f"{name} has {entry['triangles']} triangles; the limit is {MAX_TRIANGLES}")
    if "set" in entry:
        low_u, low_v, high_u, high_v = entry["uv"]
        if min(low_u, low_v) < -0.001 or max(high_u, high_v) > 1.001:
            problems.append(f"{name} has UVs outside the texture: {entry['uv']}")
    return problems


def _bounds(report, asset):
    return report[asset]["low"], report[asset]["high"]


def check_skin(prop, places, box, report):
    """`box` is the (low, high) of the prop that the skin replaces."""
    problems = []
    for place in places:
        if place.asset not in report:
            problems.append(f"{prop} uses {place.asset}, which was not built")
            continue
        bounds = _bounds(report, place.asset)
        low, high = aero_bay.box_of(aero_bay.settled(place, bounds), bounds)
        out = max(*(box[0][i] - low[i] for i in range(3)), *(high[i] - box[1][i] for i in range(3)))
        if out > OVERHANG:
            problems.append(f"{place.asset} sticks {out:.2f} studs out of {prop}")
    return problems


def check_scenery(places, zones, solids, report):
    """`zones` and `solids` map a name to (low, high). Nothing may stand in either."""
    problems = []
    for place in places:
        if place.asset not in report:
            problems.append(f"the scenery uses {place.asset}, which was not built")
            continue
        low, high = aero_bay.box_of(place, _bounds(report, place.asset))
        if high[2] < 0.1:  # Floor paint.
            continue
        for name, (a, b) in (*zones.items(), *solids.items()):
            if name in zones and low[2] >= HEAD:
                continue
            if all(low[i] < b[i] - 0.05 and high[i] > a[i] + 0.05 for i in range(3)):
                problems.append(f"{place.asset} at {place.at} stands in {name}")
    return problems


def check_wing(used, report):
    """`used` is the asset name of every mesh in the wing, repeats included."""
    problems, drawn = [], sum(report[name]["triangles"] for name in used)
    unique = sum(report[name]["triangles"] for name in set(used))
    for label, value, limit in (("unique triangles", unique, WING_UNIQUE),
                                ("drawn triangles", drawn, WING_DRAWN),
                                ("mesh parts", len(used), WING_INSTANCES),
                                ("ceiling lights", used.count("HexLightGlow"), MAX_LIGHTS)):
        if value > limit:
            problems.append(f"the wing has {value} {label}; the limit is {limit}")
    return problems


def wing_parts(plan, room=aero_bay):
    """The asset name of every mesh in one room."""
    used = [place.asset for place in room.scenery()]
    for inst in plan.props:
        if inst.room == room.ROOM:
            used += [place.asset for place in room.SKINS.get(inst.prop, ())]
    return used


def check_room(plan, report, room):
    """Every rule for one room's skins and other models, each problem named after the room. The other
    models must stay inside the room and clear of every solid near it: door housings, the paint booth,
    props, floor lanes, clearance zones below head height, and walls past their middle."""
    problems = []
    for prop, places in room.SKINS.items():
        problems += check_skin(prop, places, plan.prop_defs[prop].aabb(), report)
    x0, y0, x1, y1 = solids.room_of(plan, room.ROOM).rect
    for place in room.scenery():
        if place.asset not in report:
            problems.append(f"the scenery uses {place.asset}, which was not built")
            continue
        bounds = _bounds(report, place.asset)
        low, high = aero_bay.box_of(aero_bay.settled(place, bounds), bounds)
        if low[0] < x0 - 0.05 or low[1] < y0 - 0.05 or high[0] > x1 + 0.05 or high[1] > y1 + 0.05:
            problems.append(f"{place.asset} at {place.at} is outside the room")
        for name in solids.blocked(plan, room.ROOM, place, report, paint_avoids_zones=False):
            problems.append(f"{place.asset} at {place.at} stands in {name}")
    problems += check_wing(wing_parts(plan, room), report)
    return [f"{room.ROOM}: {line}" for line in problems]


def check_all(plan, report):
    problems = [line for name, entry in report.items() for line in check_asset(name, entry)]
    for room in rooms.ROOMS:
        problems += check_room(plan, report, room)
    return problems


def fingerprint(texture_set, report):
    """What a texture set was painted for. If this changes, its maps no longer fit the meshes."""
    if texture_set == "Workshop":
        made_for = [STRIPS, HEIGHTS]
    else:  # Floor, wall and roof tiles fit any surface, so they have no meshes here.
        made_for = [[n, e["shape"]] for n, e in sorted(report.items()) if e.get("set") == texture_set]
    return hashlib.sha1(json.dumps(made_for).encode()).hexdigest()[:12]


def is_flat(path):
    """A map that is one value everywhere. Roblox's moderation tends to reject such images."""
    from PIL import Image

    with Image.open(path) as image:
        return all(low == high for low, high in image.convert("RGB").getextrema())


def maps_to_upload(folder, sets):
    """(names of the maps to upload, problems). An empty metalness map means not metal, so a black
    one is left out."""
    from PIL import Image

    names, problems = [], []
    for texture_set in sets:
        for kind in MAPS:
            path = folder / f"{texture_set}_{kind}.png"
            if not is_flat(path):
                names.append(path.stem)
                continue
            with Image.open(path) as image:
                black = not any(image.convert("RGB").getpixel((0, 0)))
            if kind != "MetalnessMap" or not black:
                problems.append(f"{path.name} is one flat value, which Roblox may reject")
    return names, problems


def check_map(path, size):
    """A map must exist, have the right size, and not be one flat color by mistake."""
    from PIL import Image

    if not path.is_file():
        return [f"{path.name} is missing"]
    with Image.open(path) as image:
        if image.size != (size, size):
            return [f"{path.name} is {image.size}, not {size} px"]
        bands = image.convert("RGB").getextrema()
        if "ColorMap" in path.name and all(low == high for low, high in bands):
            return [f"{path.name} is a single flat color"]
        if "NormalMap" in path.name:
            blue = image.convert("RGB").resize((1, 1), Image.BOX).getpixel((0, 0))[2]
            if blue < 200:
                return [f"{path.name} does not look like a tangent space normal map"]
    return []


def check_normal_direction(path, strip, sheet):
    """A DirectX map would light every groove from the wrong side. OpenGL is bright in green where a
    slope faces up, and the beam strip has such a slope in a known place.

    `strip` is the beam's (bottom, top) and `sheet` the sheet's size, both in studs.
    """
    from PIL import Image

    with Image.open(path) as image:
        pixels = image.convert("RGB")
        size = pixels.size[1]
        bottom, top = strip
        # The raised rim of the beam ends at 22 to 30 % of its height: a slope that faces up.
        rows = range(int(size * (1 - (bottom + 0.3 * (top - bottom)) / sheet)),
                     int(size * (1 - (bottom + 0.22 * (top - bottom)) / sheet)) + 1)
        green = [pixels.getpixel((size // 2, y))[1] for y in rows]
    if max(green) - 128 < 128 - min(green):
        return [f"{path.name} is a DirectX normal map. Roblox needs OpenGL"]
    return []
