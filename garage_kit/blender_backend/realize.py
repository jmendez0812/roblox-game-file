"""Plan -> Blender objects."""

from __future__ import annotations

import math

import bpy

from ..plan import Box, Marker, Plan
from ..validate import SKIP_BOTTOM_KINDS
from ..walls import box_quads
from . import materials, scene
from .meshes import make_object, mesh_from_quads


def _box_origin(b: Box):
    cx, cy, cz = b.center
    if b.origin == "base":
        return (cx, cy, b.min[2])
    if b.origin == "top":
        return (cx, cy, b.max[2])
    return (cx, cy, cz)


def _props(stage: int, kind: str, material: str, collide: bool) -> dict:
    return {
        "gk_stage": stage,
        "gk_kind": kind,
        "gk_material": material,
        # Roblox hint: CollisionFidelity Box for blockout solids, none for markers.
        "gk_collision": "Box" if collide else "None",
    }


def _empty_for(m: Marker, coll) -> bpy.types.Object:
    e = bpy.data.objects.new(m.name, None)
    fx, fy, _ = m.forward
    yaw = math.atan2(fy, fx)
    if m.kind == "zone" or m.kind == "reserve":
        e.empty_display_type = "CUBE"
        e.empty_display_size = 1.0
        e.scale = (m.size[0] / 2, m.size[1] / 2, max(m.size[2], 0.01) / 2)
    elif m.kind == "slot":
        e.empty_display_type = "CUBE"
        e.empty_display_size = 1.0
        e.scale = (m.size[0] / 2, m.size[1] / 2, 0.05)
    elif m.kind == "anchor":
        e.empty_display_type = "SINGLE_ARROW"
        e.empty_display_size = 8.0
        # SINGLE_ARROW points along local +Z: tip it over onto +Y, then yaw.
        e.rotation_euler = (-math.pi / 2, 0.0, yaw - math.pi / 2)
    else:  # opening
        e.empty_display_type = "ARROWS"
        e.empty_display_size = 2.0
        e.rotation_euler = (0.0, 0.0, yaw - math.pi / 2)
    e.location = m.position
    e["gk_kind"] = m.kind
    e["gk_forward"] = list(m.forward)
    e["gk_size"] = list(m.size)
    for k, v in m.props:
        e[f"gk_{k}"] = v
    coll.objects.link(e)
    return e


def realize_plan(plan: Plan, factory_reset: bool = True) -> dict[str, list[bpy.types.Object]]:
    """Build every plan element. Returns {collection_name: [objects]}."""
    scene.reset(factory_reset)
    made: dict[str, list[bpy.types.Object]] = {}

    def add(group, obj):
        made.setdefault(group, []).append(obj)

    for b in plan.boxes:
        coll = scene.collection(b.group)
        origin = _box_origin(b)
        quads = box_quads(b.min, b.max, skip_bottom=b.kind in SKIP_BOTTOM_KINDS)
        me = mesh_from_quads(b.name, quads, origin)
        obj = make_object(b.name, me, origin, coll, materials.get(b.material),
                          _props(plan.stage, b.kind, b.material, b.collide))
        add(b.group, obj)

    for w in plan.walls:
        coll = scene.collection(w.spec.group)
        origin = w.origin()
        me = mesh_from_quads(w.name, w.quads(), origin)
        obj = make_object(w.name, me, origin, coll, materials.get(w.spec.material),
                          _props(plan.stage, "wall", w.spec.material, True))
        obj["gk_height"] = w.h
        obj["gk_thickness"] = w.t
        add(w.spec.group, obj)

    for a in plan.assemblies:
        coll = scene.collection(a.group)
        origin = a.origin_point()
        faces = [f for part in a.parts for f in part.faces(skip_bottom=a.skip_bottom)]
        me = mesh_from_quads(a.name, faces, origin)
        props = _props(a.stage, a.kind, a.material, a.collide)
        props["gk_collision"] = a.collision_hint()
        obj = make_object(a.name, me, origin, coll, materials.get(a.material), props)
        for k, v in a.props:
            obj[f"gk_{k}"] = v
        add(a.group, obj)

    for m in plan.markers:
        coll = scene.collection(m.group)
        add(m.group, _empty_for(m, coll))

    return made
