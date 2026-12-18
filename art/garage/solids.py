"""Everything solid in and around a garage room, as boxes, and whether a placed model hits any of it.

No Blender here. The wings' ceilings and floor tape are kept only where nothing stands (wing_shell.py), and
garage_checks.check_room uses the same list to check every room's models.
"""

from functools import lru_cache

from garage import aero_bay

TOLERANCE = 0.05  # Studs two boxes may share before they count as touching, as in garage_checks.
HEAD = 6.5  # Clearance zones keep the space free up to here; a ceiling model above them blocks nobody.
FLOOR_PAINT = 0.1  # A model no taller than this is floor paint: only its footprint matters.
MARGIN = 2.0  # Solids this far outside a room still count, for models that reach a wall.


@lru_cache(maxsize=1)
def plan():
    from garage_kit.stages import LATEST, build_plan

    return build_plan(LATEST)


def room_of(the_plan, room_id):
    return next(r for r in the_plan.rooms if r.id == room_id)


def _near(rect, low, high):
    x0, y0, x1, y1 = rect
    return (low[0] < x1 + MARGIN and high[0] > x0 - MARGIN
            and low[1] < y1 + MARGIN and high[1] > y0 - MARGIN)


def _wall_boxes(wall):
    """The solid cells of a wall, openings left out, as a thin slab on the wall's centreline. A model may
    rest in a wall up to its middle, as a truss bears on it; past the middle it would show on the far side."""
    half = TOLERANCE + 0.01
    for i, (u0, u1) in enumerate(zip(wall.u_breaks, wall.u_breaks[1:])):
        for j, (v0, v1) in enumerate(zip(wall.v_breaks, wall.v_breaks[1:])):
            if not wall.solid[i][j]:
                continue
            a, b = wall.lo + u0, wall.lo + u1
            z0, z1 = wall.spec.base_z + v0, wall.spec.base_z + v1
            if wall.axis == "x":
                yield (a, wall.c - half, z0), (b, wall.c + half, z1)
            else:
                yield (wall.c - half, a, z0), (wall.c + half, b, z1)


def _solids(the_plan, room_id):
    """[(name, low, high)] near the room: walls, boxes, assemblies, props. The room's own light
    fixtures are left out: the hexagon lights replace them."""
    from garage_kit.plan import placed_aabb

    rect = room_of(the_plan, room_id).rect
    found = []
    for wall in the_plan.walls:
        found += [(f"WAL_{wall.id}", lo, hi) for lo, hi in _wall_boxes(wall)]
    found += [(box.name, box.min, box.max) for box in the_plan.boxes]
    for assembly in the_plan.assemblies:
        if assembly.name.startswith(f"LGT_{room_id}_") or assembly.name == f"LGT_{room_id}":
            continue
        found += [(assembly.name, *part.aabb()) for part in assembly.parts]
    for inst in the_plan.props:
        found.append((inst.name, *placed_aabb(the_plan.prop_defs[inst.prop], inst)))
    return [s for s in found if _near(rect, s[1], s[2])]


def _zones(the_plan, room_id):
    rect = room_of(the_plan, room_id).rect
    zones = []
    for marker in the_plan.markers:
        if marker.kind == "clearance":
            x, y, z = marker.position
            w, d, h = marker.size
            low, high = (x - w / 2, y - d / 2, z), (x + w / 2, y + d / 2, z + h)
            if _near(rect, low, high):
                zones.append((marker.name, low, high))
    return zones


_CACHE = {}  # id(plan): (plan, {room_id: (solids, zones)}); the plan is kept so its id stays its own.


def _cached(the_plan, room_id):
    held, rooms = _CACHE.setdefault(id(the_plan), (the_plan, {}))
    if room_id not in rooms:
        rooms[room_id] = _solids(the_plan, room_id), _zones(the_plan, room_id)
    return rooms[room_id]


def _overlaps(a_low, a_high, b_low, b_high, axes):
    return all(a_low[i] < b_high[i] - TOLERANCE and a_high[i] > b_low[i] + TOLERANCE for i in axes)


def blocked(the_plan, room_id, place, report, paint_avoids_zones=True):
    """Names of what a placed model would stand in: a solid, or a clearance zone below head height.
    Floor paint is checked by its footprint, against what stands on the floor and other floor paint, and,
    with `paint_avoids_zones`, against clearance zones too: new tape stays off walkways and doorways."""
    solids, zones = _cached(the_plan, room_id)
    bounds = report[place.asset]["low"], report[place.asset]["high"]
    low, high = aero_bay.box_of(aero_bay.settled(place, bounds), bounds)
    hits = []
    if high[2] < FLOOR_PAINT:
        for name, a, b in (*solids, *(zones if paint_avoids_zones else ())):
            if b[2] > 0.001 and a[2] < FLOOR_PAINT and _overlaps(low, high, a, b, (0, 1)):
                hits.append(name)
        return hits
    for name, a, b in solids:
        if _overlaps(low, high, a, b, (0, 1, 2)):
            hits.append(name)
    if low[2] < HEAD:
        hits += [name for name, a, b in zones if _overlaps(low, high, a, b, (0, 1, 2))]
    return hits
