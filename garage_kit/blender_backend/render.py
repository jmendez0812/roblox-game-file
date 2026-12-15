"""Headless preview renders (Cycles CPU, so it works without a GPU/display)."""

from __future__ import annotations

import math
from pathlib import Path

import bpy
from mathutils import Vector


def _look_at(obj, target) -> None:
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


VIEWS = ("iso", "top", "cutaway", "interior")
# Groups hidden per view so the floor plan reads: cutaway drops the roof
# cladding; top also drops the trusses/purlins.
HIDDEN_GROUPS = {"top": ("S2_Roof", "S2_Structure"), "cutaway": ("S2_Roof",)}


def _hide_groups(groups) -> list:
    changed = []
    for g in groups:
        coll = bpy.data.collections.get(g)
        if coll is None:
            continue
        for o in coll.all_objects:
            if not o.hide_render:
                o.hide_render = True
                changed.append(o)
    return changed


def render_preview(path: Path, view: str = "iso", samples: int = 24) -> Path:
    """Writes a JPEG (small enough to commit) of the current scene.

    Views: iso (exterior from the south-east), top (orthographic plan, roof
    and trusses hidden), cutaway (iso with the roof hidden), interior (from the
    mezzanine looking north toward the track exits)."""
    if view not in VIEWS:
        raise ValueError(f"unknown view {view!r}; choose from {VIEWS}")
    scn = bpy.context.scene
    tmp = []
    unhide = _hide_groups(HIDDEN_GROUPS.get(view, ()))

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
    elif view == "interior":
        cam_data.lens = 18
        cam.location = (-30, -88, 25)
        _look_at(cam, (8, 40, 12))
        res = (1600, 900)
    else:  # iso / cutaway: iso-ish from the south-east, like the reference renders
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
        bg.inputs["Strength"].default_value = 3.0 if view == "interior" else 1.2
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
    for o in unhide:
        o.hide_render = False
    return path
