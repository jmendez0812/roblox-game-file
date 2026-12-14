"""Wheels: tire, rim, spokes, brake disc and caliper. The outer face points toward +X.

The caliper sits at the top of the disc because left wheels are the same model turned around:
anywhere else it would be ahead of the axle on one side of the car and behind it on the other.
"""

import math

import bmesh
import bpy
import kit
from mathutils import Matrix, Vector

RIM_RADIUS = 0.79  # The spoked face ends here, buried in the rim barrel.
LUG_CIRCLE = 0.17
INNER = 0.06  # Where the spoked face ends, hidden under the centre cap.
HUB_RADIUS = 0.235  # The face is flat inside this radius.


def _polar(x, radius, angle):
    """A point at `angle` radians from straight up, turning toward +Y."""
    return (x, radius * math.sin(angle), radius * math.cos(angle))


def _mix(a, b, t):
    return a + (b - a) * t


def _spin(name, profile, mat, sides, angle):
    """A shaded kit.revolve without the loose edge it leaves when a profile closes on the axis."""
    obj = kit.revolve(name, profile, mat, sides)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bm.to_mesh(obj.data)
    bm.free()
    return kit.shade(obj, angle)


def _tire(name, sides):
    groove = [(0.028, 1.1), (0, 1.068), (-0.028, 1.1)]
    profile = [(0.3, 0.8), (0.352, 0.85), (0.386, 0.92), (0.388, 0.99), (0.358, 1.05),
               (0.295, 1.09)]
    profile += [(x + 0.13, r) for x, r in groove] + [(x - 0.13, r) for x, r in groove]
    profile += [(-0.295, 1.09), (-0.38, 1.0), (-0.3, 0.8)]
    return _spin(f"{name}_tire", profile, "Rubber", sides, 40)


def _rim(name, sides, lip_mat, barrel_mat, face_x):
    """The outer lip, and behind the spokes a barrel closed by a back wall."""
    lip = [(face_x - 0.05, 0.762), (0.318, 0.782), (0.348, 0.8), (0.342, 0.834),
           (face_x - 0.05, 0.81)]
    barrel = [(face_x - 0.03, 0.766), (-0.13, 0.735), (-0.13, 0), (-0.31, 0), (-0.33, 0.81)]
    return [
        _spin(f"{name}_lip", lip, lip_mat, sides, 40),
        _spin(f"{name}_barrel", barrel, barrel_mat, sides, 40),
    ]


def _brake(name, disc_mat):
    disc = [(-0.14, 0.61), (-0.045, 0.61), (-0.045, 0.3), (0, 0.2), (0, 0), (-0.14, 0)]
    sections = []
    for degrees, grow in [(-25, -0.025), (-22, 0), (-10, 0.012), (10, 0.012), (22, 0),
                          (25, -0.025)]:
        front = 0.035 + grow
        outline = [(-0.1, 0.43), (front - 0.02, 0.43), (front, 0.46), (front, 0.62),
                   (front - 0.035, 0.665), (-0.1, 0.665)]
        sections.append([_polar(x, r, math.radians(degrees)) for x, r in outline])
    return [
        _spin(f"{name}_disc", disc, disc_mat, 24, 40),
        kit.shade(kit.loft(f"{name}_caliper", sections, "Brake"), 30),
    ]


def _hub(name, x, nuts, mat):
    """Centre cap and lug nuts standing on a flat face at `x`."""
    cap = [(x - 0.03, 0), (x - 0.03, 0.098), (x + 0.02, 0.094), (x + 0.036, 0.072), (x + 0.04, 0)]
    objs = [_spin(f"{name}_cap", cap, mat, 14, 35)]
    for index in range(nuts):
        nut = [(x - 0.02, 0), (x - 0.02, 0.031), (x + 0.035, 0.025), (x + 0.035, 0)]
        obj = _spin(f"{name}_nut", nut, mat, 6, 25)
        angle = 2 * math.pi * (index + 0.5) / nuts
        obj.data.transform(Matrix.Translation(_polar(0, LUG_CIRCLE, angle)))
        objs.append(obj)
    return objs


def _spoked_face(name, mat, spokes, surface, thickness, crown=0.0, chamfer=0.018,
                 stations=(0.33, 0.68), span=(0.34, 0.68)):
    """A cast wheel face: a dished disc with one rounded window between each pair of spokes.

    `spokes` lists, in order around the wheel, (angle, half width at the hub, half width at
    the rim, window). `window` describes the opening after that spoke: (inner radius, outer
    radius, inner corner size, outer corner size, points added
    along the outer edge). `surface(radius)` is the X of the front,
    `crown` raises the middle of each spoke above its edges, and `stations` are where the
    spokes are divided along their length. Keep `span`, the radii where those
    divisions start and stop, close to the ends of the windows' straight sides.
    """
    verts, faces = [], []
    for index, (start, hub_a, rim_a, window) in enumerate(spokes):
        end, hub_b, rim_b, _ = spokes[(index + 1) % len(spokes)]
        if end <= start:
            end += 2 * math.pi
        low, high, low_corner, high_corner, arc_points = window

        def side(radius, at_start):
            """Angle of the window's edge at this radius."""
            hub, rim = (hub_a, rim_a) if at_start else (hub_b, rim_b)
            half = _mix(hub, rim, (radius - HUB_RADIUS) / (RIM_RADIUS - HUB_RADIUS))
            turn = math.asin(half / radius)
            return start + turn if at_start else end - turn

        # Each entry pairs a point on the window's edge with one on the sector's edge.
        pairs = []

        def corner(at_start, radius, size, inward, entering):
            edge_angle = side(radius, at_start)
            room = abs(side(radius, False) - side(radius, True)) / 2 * radius
            size_arc = min(size, room * 0.96)
            along = radius + inward * size
            away = 1 if at_start else -1
            steps = []
            for t in (0, 0.5, 1):
                p0 = (along, side(along, at_start))
                p2 = (radius, edge_angle + away * size_arc / radius)
                p1 = (radius, edge_angle)
                a, b, c = (1 - t) ** 2, 2 * t * (1 - t), t * t
                point = tuple(a * p0[i] + b * p1[i] + c * p2[i] for i in (0, 1))
                limit = INNER if inward > 0 else RIM_RADIUS
                spoke = start if at_start else end
                # Radii on the spoke's middle are fixed so that neighbouring windows meet.
                if t == 0:
                    outer = (span[0] if inward > 0 else span[1], spoke)
                else:
                    outer = (limit, spoke if t < 1 else p2[1])
                steps.append((point, outer))
            pairs.extend(steps if entering else reversed(steps))

        def straight(at_start, upward):
            for t in stations if upward else reversed(stations):
                radius = _mix(low + low_corner, high - high_corner, t)
                pairs.append(((radius, side(radius, at_start)),
                              (_mix(*span, t), start if at_start else end)))

        corner(True, low, low_corner, 1, False)
        straight(True, True)
        corner(True, high, high_corner, -1, True)
        first = pairs[-1][0][1]
        last = start + end - first
        for step in range(arc_points):
            t = (step + 1) / (arc_points + 1)
            pairs.append(((high, _mix(first, last, t)), (RIM_RADIUS, _mix(first, last, t))))
        corner(False, high, high_corner, -1, False)
        straight(False, False)
        corner(False, low, low_corner, 1, True)

        middle = ((low + high) / 2, (start + end) / 2)
        count = len(pairs)
        base = len(verts)

        def raised(radius, angle):
            on_spoke = min(abs(angle - start), abs(angle - end)) < 1e-6
            t = (radius - HUB_RADIUS) / (RIM_RADIUS - HUB_RADIUS)
            return crown * 4 * t * (1 - t) if on_spoke and 0 < t < 1 else 0

        def grown(point, amount):
            """Moves a window point away from the window's middle by `amount` studs."""
            x, y = (point[0] * f(point[1] - middle[1]) for f in (math.cos, math.sin))
            dx, dy = x - middle[0], y
            size = math.hypot(dx, dy)
            x, y = x + dx / size * amount, y + dy / size * amount
            return math.hypot(x, y), middle[1] + math.atan2(y, x)

        rings = [
            [(surface(r) + raised(r, a), r, a) for _, (r, a) in pairs],
            [(surface(r), *grown((r, a), chamfer)) for (r, a), _ in pairs],
            [(surface(r) - chamfer, r, a) for (r, a), _ in pairs],
            [(surface(r) - thickness, r, a) for (r, a), _ in pairs],
            [(surface(r) - thickness, r, a) for _, (r, a) in pairs],
        ]
        for ring in rings:
            verts += [_polar(*point) for point in ring]
        for ring in range(len(rings) - 1):
            for i in range(count):
                j = (i + 1) % count
                faces.append((base + ring * count + i, base + ring * count + j,
                              base + (ring + 1) * count + j, base + (ring + 1) * count + i))
        # Close the outer and inner walls, where the sector's edge runs along a circle.
        last = base + (len(rings) - 1) * count
        for i in range(count):
            j = (i + 1) % count
            if pairs[i][1][0] == pairs[j][1][0] in (INNER, RIM_RADIUS):
                faces.append((base + i, base + j, last + j, last + i))
    obj = kit.mesh(f"{name}_face", verts, faces, mat)

    # The middle of a spoke needs its own row of vertices only where the crown raises it.
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    middles = []
    for edge in bm.edges:
        if not crown or all(f.normal.x < -0.5 for f in edge.link_faces):
            points = [(math.hypot(v.co.y, v.co.z), math.atan2(v.co.y, v.co.z)) for v in edge.verts]
            if (abs(points[0][1] - points[1][1]) < 1e-4
                    and all(INNER + 0.01 < r < RIM_RADIUS + 0.01 for r, _ in points)
                    and any(abs(math.remainder(points[0][1] - s[0], 2 * math.pi)) < 1e-4
                            for s in spokes)):
                middles.append(edge)
    bmesh.ops.dissolve_edges(bm, edges=middles, use_verts=True)
    bm.to_mesh(obj.data)
    bm.free()

    # Front, chamfer, wall and back differ in how far they face along the axle. Edges between
    # them are crisp; edges around a window's corners do not differ and stay smooth.
    kit.shade(obj)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for edge in bm.edges:
        one, other = (face.normal.x for face in edge.link_faces)
        edge.smooth = abs(one - other) < 0.15
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def _dish(hub_x, rim_x, curve):
    """A concave face: flat at the hub, then rising toward the rim."""
    def surface(radius):
        t = max(0, (radius - HUB_RADIUS) / (RIM_RADIUS - HUB_RADIUS))
        return hub_x + (rim_x - hub_x) * t**curve
    return surface


def _even_spokes(count, hub, rim, window):
    """Evenly spaced spokes with a window, not a spoke, at the top in front of the caliper."""
    return [(2 * math.pi * (i + 0.5) / count, hub, rim, window) for i in range(count)]


def factory_six():
    name = "stock"
    spokes = []
    for i in range(6):
        centre = 2 * math.pi * (i + 0.5) / 6
        spokes.append((centre - 0.155, 0.034, 0.038, (0.4, 0.735, 0.05, 0.04, 0)))
        spokes.append((centre + 0.155, 0.034, 0.038, (0.29, 0.74, 0.06, 0.07, 1)))
    surface = _dish(0.15, 0.25, 1.3)
    return [
        _tire(name, 34), *_rim(name, 34, "Alloy", "Rubber", 0.25), *_brake(name, "AlloyDark"),
        _spoked_face(name, "Alloy", spokes, surface, 0.1, 0, 0.013, (0.5,)),
        *_hub(name, 0.15, 5, "AlloyDark"),
    ]


def apex_five():
    name = "apex"
    spokes = _even_spokes(5, 0.1, 0.1, (0.285, 0.745, 0.08, 0.085, 3))
    return [
        _tire(name, 44), *_rim(name, 44, "Chrome", "Rubber", 0.18), *_brake(name, "AlloyDark"),
        _spoked_face(name, "Chrome", spokes, _dish(0.07, 0.18, 1.5), 0.1, 0.022, 0.022,
                     span=(0.365, 0.66)),
        *_hub(name, 0.07, 5, "AlloyDark"),
    ]


def bronze_eight():
    name = "bronze"
    spokes = _even_spokes(8, 0.045, 0.04, (0.28, 0.745, 0.06, 0.07, 1))
    return [
        _tire(name, 40), *_rim(name, 40, "Bronze", "Rubber", 0.25), *_brake(name, "Alloy"),
        _spoked_face(name, "Bronze", spokes, _dish(0.1, 0.25, 1.4), 0.08, 0.008, 0.014),
        *_hub(name, 0.1, 5, "Alloy"),
    ]


def aero_disc():
    name = "aero"

    def surface(radius):
        return 0.27 - 0.07 * (radius / RIM_RADIUS) ** 2

    spokes = _even_spokes(5, 0.15, 0.17, (0.33, 0.735, 0.06, 0.06, 3))
    objs = [
        _tire(name, 38), *_rim(name, 38, "AlloyDark", "Rubber", 0.21), *_brake(name, "Alloy"),
        _spoked_face(name, "Alloy", spokes, surface, 0.08, 0, 0.02),
        _spin(f"{name}_plate", [(0.2, 0), (0.2, 0.262), (0.272, 0.262), (0.285, 0.245),
                                 (0.285, 0)], "AlloyDark", 28, 35),
        *_hub(name, 0.285, 5, "Alloy"),
    ]
    # Turbofan blades in each window, twisted like louvres.
    for index in range(10):
        angle = 2 * math.pi * (index // 2) / 5 + math.radians(7.5 if index % 2 else -7.5)
        sections = []
        for radius, half in ((0.3, 0.018), (0.52, 0.045), (0.78, 0.072)):
            lean = 0.05
            outline = [(-half, lean), (half, -lean), (half, -lean - 0.025), (-half, lean - 0.025)]
            sections.append([(0.13 + x, radius * math.sin(angle) + y * math.cos(angle),
                              radius * math.cos(angle) - y * math.sin(angle))
                             for y, x in outline])
        objs.append(kit.shade(kit.loft(f"{name}_blade", sections, "AlloyDark"), 30))
    return objs


WHEELS = {
    "wheels_hoshi_stock": factory_six,
    "wheels_apex_five": apex_five,
    "wheels_bronze_eight": bronze_eight,
    "wheels_aero_disc": aero_disc,
}


def build():
    return {asset_id: {"pivot": (0, 0, 0), "objects": make()}
            for asset_id, make in WHEELS.items()}


def preview(folder):
    for asset_id, make in WHEELS.items():
        kit.reset()
        # The shared lights are placed for a whole car, so add one near the wheel.
        for index, (place, power) in enumerate([((5, 3, 5), 350), ((4, -4, 2), 120)]):
            data = bpy.data.lights.new(f"wheel_light{index}", "AREA")
            data.size, data.energy = 2.5, power
            light = bpy.data.objects.new(data.name, data)
            light.location = place
            light.rotation_euler = (Vector((0, 0, 1)) - light.location).to_track_quat(
                "-Z", "Y").to_euler()
            bpy.context.scene.collection.objects.link(light)
        for obj in make():
            obj.data.transform(Matrix.Translation((0, 0, 1.1)))
        for view, angle, height in (("face", 90, 0), ("angled", 52, 1.1)):
            kit.render(folder / f"{asset_id}_{view}.png", target=(0, 0, 1.1), angle=angle,
                       height=height, distance=6, lens=75, size=(800, 800))
