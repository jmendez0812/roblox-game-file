"""Mesh construction from world-space quads, with world-space box UVs.

Every object gets:
  * transforms applied (rotation 0, scale 1) — location == its origin
  * verts expressed relative to that origin
  * UVs = world coordinates / UV_TILE on the face's dominant plane, so all
    pieces share one texel density and tiling textures line up across seams
"""

from __future__ import annotations

import bmesh
import bpy
from mathutils import Vector

from ..config import UV_TILE


def _uv(p: Vector, n: Vector) -> tuple[float, float]:
    ax = max(range(3), key=lambda i: abs(n[i]))
    if ax == 0:       # X-facing: (y, z)
        u, v = (p.y if n.x > 0 else -p.y), p.z
    elif ax == 1:     # Y-facing: (x, z)
        u, v = (-p.x if n.y > 0 else p.x), p.z
    else:             # Z-facing: (x, y)
        u, v = p.x, (p.y if n.z > 0 else -p.y)
    return (u / UV_TILE, v / UV_TILE)


def mesh_from_quads(name: str, quads, origin, merge: bool = True) -> bpy.types.Mesh:
    """quads: [( [4 world corners], outward normal )]. Returns a new mesh whose
    vertices are relative to `origin` (world)."""
    org = Vector(origin)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    cache: dict[tuple, bmesh.types.BMVert] = {}

    def vert(p):
        key = tuple(round(c, 5) for c in p)
        v = cache.get(key) if merge else None
        if v is None:
            v = bm.verts.new(Vector(p) - org)
            if merge:
                cache[key] = v
        return v

    for corners, normal in quads:
        n = Vector(normal)
        pts = [Vector(c) for c in corners]
        if (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(n) < 0:
            pts.reverse()
        verts = [vert(tuple(p)) for p in pts]
        try:
            face = bm.faces.new(verts)
        except ValueError:      # duplicate face — skip
            continue
        for loop, p in zip(face.loops, pts):
            loop[uv_layer].uv = _uv(p, n)

    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    if me.uv_layers:
        me.uv_layers[0].name = "UVMap"
    return me


def make_object(name: str, mesh: bpy.types.Mesh, origin, coll: bpy.types.Collection,
                material: bpy.types.Material, props: dict) -> bpy.types.Object:
    obj = bpy.data.objects.new(name, mesh)
    obj.location = origin
    mesh.materials.append(material)
    for k, v in props.items():
        obj[k] = v
    coll.objects.link(obj)
    return obj
