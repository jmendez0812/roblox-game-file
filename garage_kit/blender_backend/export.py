"""Export helpers: .glb (recommended for Roblox), .fbx, .blend."""

from __future__ import annotations

from contextlib import contextmanager
from pathlib import Path

import bpy
from mathutils import Matrix


def _select_only(objs) -> None:
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    if objs:
        bpy.context.view_layer.objects.active = objs[0]


@contextmanager
def _scaled(objs, scale: float):
    """Temporarily scale mesh data + locations about the world origin."""
    if abs(scale - 1.0) < 1e-9:
        yield
        return
    meshes = {o.data for o in objs if o.type == "MESH"}
    m = Matrix.Scale(scale, 4)
    inv = Matrix.Scale(1.0 / scale, 4)
    for me in meshes:
        me.transform(m)
    movers = [o for o in objs if o.parent is None]          # children move with their parent
    for o in movers:
        o.location = o.location * scale
    try:
        yield
    finally:
        for me in meshes:
            me.transform(inv)
        for o in movers:
            o.location = o.location / scale


def _exportable(objs):
    """Meshes + the Empties that parent them (Stage 3 prop instances)."""
    return [o for o in objs if o.type == "MESH" or (o.type == "EMPTY" and o.children)]


def export_glb(objs, path: Path, scale: float = 1.0) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    meshes = _exportable(objs)
    _select_only(meshes)
    with _scaled(meshes, scale):
        bpy.ops.export_scene.gltf(
            filepath=str(path),
            export_format="GLB",
            use_selection=True,
            export_apply=True,
            export_yup=True,          # glTF/Roblox are Y-up; Blender +Y(north) -> -Z
            export_extras=True,       # gk_* custom props -> node extras
            export_materials="EXPORT",
        )
    return path


def export_fbx(objs, path: Path, scale: float = 1.0) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    meshes = _exportable(objs)
    _select_only(meshes)
    bpy.ops.export_scene.fbx(
        filepath=str(path),
        use_selection=True,
        object_types={"MESH", "EMPTY"},
        global_scale=scale,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",   # Blender default; .glb is the recommended path
        axis_forward="-Z",
        axis_up="Y",
        mesh_smooth_type="FACE",
        use_custom_props=True,
        bake_space_transform=True,
    )
    return path


def save_blend(path: Path) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True)
    return path
