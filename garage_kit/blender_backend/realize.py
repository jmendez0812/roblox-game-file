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

    for group, objs in realize_props(plan).items():
        for o in objs:
            add(group, o)

    for m in plan.markers:
        coll = scene.collection(m.group)
        add(m.group, _empty_for(m, coll))

    return made


def prop_meshes(plan: Plan) -> dict[tuple[str, str], bpy.types.Mesh]:
    """One shared mesh per (prop def, piece): PM_<Def>_<Piece>, local frame
    (origin = prop origin on the floor). Every instance links these."""
    out = {}
    for d in plan.prop_defs.values():
        for pc in d.pieces:
            faces = [f for part in pc.parts for f in part.faces(skip_bottom=False)]
            me = mesh_from_quads(f"PM_{d.name}_{pc.suffix}", faces, (0.0, 0.0, 0.0))
            me.materials.append(materials.get(pc.material))
            out[(d.name, pc.suffix)] = me
    return out


def realize_props(plan: Plan) -> dict[str, list[bpy.types.Object]]:
    """Stage 3+ props: an Empty PRP_<Room>_<Def>_NN per instance (location +
    yaw, gk_prop / gk_room / gk_prompt ...) parenting one object per piece
    (PRP_..._<Piece>) that LINKS the shared PM_ mesh (instanced data: the
    .blend and the .glb store each mesh once)."""
    made: dict[str, list[bpy.types.Object]] = {}
    if not plan.props:
        return made
    meshes = prop_meshes(plan)
    for inst in plan.props:
        d = plan.prop_defs[inst.prop]
        coll = scene.collection(inst.group)
        e = bpy.data.objects.new(inst.name, None)
        e.empty_display_type = "PLAIN_AXES"
        e.empty_display_size = 1.0
        e.location = inst.position
        e.rotation_euler = (0.0, 0.0, math.radians(inst.yaw))
        e["gk_stage"] = inst.stage
        e["gk_kind"] = "prop"
        e["gk_prop"] = d.name
        e["gk_prop_kind"] = d.kind
        e["gk_room"] = inst.room
        e["gk_yaw"] = inst.yaw
        for k, v in inst.props:
            e[f"gk_{k}"] = v
        coll.objects.link(e)
        made.setdefault(inst.group, []).append(e)
        for pc in d.pieces:
            o = bpy.data.objects.new(f"{inst.name}_{pc.suffix}", meshes[(d.name, pc.suffix)])
            o.parent = e
            for k, v in _props(inst.stage, d.kind, pc.material, pc.collide).items():
                o[k] = v
            o["gk_collision"] = pc.collision
            o["gk_prop"] = d.name
            o["gk_piece"] = pc.suffix
            coll.objects.link(o)
            made[inst.group].append(o)
    return made
