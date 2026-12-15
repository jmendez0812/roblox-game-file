"""Roblox-friendly PBR material slots (names from config.MATERIALS)."""

from __future__ import annotations

import bpy

from ..config import MATERIALS


def _srgb_to_linear(c: float) -> float:
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def get(name: str) -> bpy.types.Material:
    spec = MATERIALS[name]
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True          # always on (and deprecated) from Blender 5.0
    lin = tuple(_srgb_to_linear(c) for c in spec["rgb"]) + (1.0,)
    mat.diffuse_color = lin           # viewport solid colour
    mat.roughness = spec["roughness"]
    mat.metallic = spec["metallic"]
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = lin
        bsdf.inputs["Roughness"].default_value = spec["roughness"]
        bsdf.inputs["Metallic"].default_value = spec["metallic"]
        if spec["roblox"] == "Neon" and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = lin
            bsdf.inputs["Emission Strength"].default_value = spec.get("emission", 2.0)
        alpha = 1.0 - spec.get("transparency", 0.0)
        if alpha < 1.0 and "Alpha" in bsdf.inputs:
            bsdf.inputs["Alpha"].default_value = alpha
    if spec.get("transparency", 0.0) > 0.0:
        # glTF exports this as alphaMode BLEND; Roblox: set Transparency from the
        # roblox_transparency custom property (or the GarageLayout manifest).
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"
        elif hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
        mat.diffuse_color = lin[:3] + (1.0 - spec["transparency"],)
        mat["roblox_transparency"] = spec["transparency"]
    mat["roblox_material"] = spec["roblox"]
    return mat
