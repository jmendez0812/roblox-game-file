"""Headless preview renders (Cycles CPU, so it works without a GPU/display)."""

from __future__ import annotations

import math
from pathlib import Path

import bpy
from mathutils import Vector


def _look_at(obj, target) -> None:
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def render_preview(path: Path, view: str = "iso", samples: int = 24) -> Path:
    """Writes a JPEG (small enough to commit) of the current scene."""
    scn = bpy.context.scene
    tmp = []

    cam_data = bpy.data.cameras.new("PREVIEW_Cam")
    cam = bpy.data.objects.new("PREVIEW_Cam", cam_data)
    scn.collection.objects.link(cam)
    tmp.append(cam)
    if view == "top":
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = 310
        cam.location = (0, 4, 400)
        cam.rotation_euler = (0, 0, 0)
        res = (1200, 1200)
    else:  # iso-ish from the south-east, like the reference renders
        cam_data.lens = 32
        cam.location = (250, -330, 250)
        _look_at(cam, (0, 6, -10))
        res = (1600, 900)
    cam_data.clip_end = 5000
    scn.camera = cam

    sun_data = bpy.data.lights.new("PREVIEW_Sun", "SUN")
    sun_data.energy = 4.0
    sun_data.angle = math.radians(8)
    sun = bpy.data.objects.new("PREVIEW_Sun", sun_data)
    if view == "top":
        sun.rotation_euler = (math.radians(12), math.radians(8), math.radians(-35))
    else:
        sun.rotation_euler = (math.radians(38), math.radians(12), math.radians(-40))
    scn.collection.objects.link(sun)
    tmp.append(sun)

    world = bpy.data.worlds.new("PREVIEW_World")
    if bpy.app.version < (5, 0, 0):
        world.use_nodes = True
    bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg is not None:
        bg.inputs["Color"].default_value = (0.03, 0.035, 0.04, 1.0)
        bg.inputs["Strength"].default_value = 1.2
    scn.world = world

    scn.render.engine = "CYCLES"
    scn.cycles.device = "CPU"
    scn.cycles.samples = samples
    try:
        scn.cycles.use_denoising = True
    except Exception:  # pragma: no cover
        pass
    scn.view_settings.view_transform = "AgX" if "AgX" in [
        i.identifier for i in scn.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
    scn.render.resolution_x, scn.render.resolution_y = res
    scn.render.resolution_percentage = 100
    scn.render.image_settings.file_format = "JPEG"
    scn.render.image_settings.quality = 85
    scn.render.filepath = str(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.render.render(write_still=True)

    for o in tmp:
        bpy.data.objects.remove(o, do_unlink=True)
    return path
