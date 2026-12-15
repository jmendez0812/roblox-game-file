"""Scene / collection housekeeping."""

from __future__ import annotations

import bpy

ROOT_COLLECTION = "GarageKit"


def reset(factory: bool) -> None:
    """factory=True (background builds): start from an empty factory scene.
    factory=False (GUI): only remove a previous GarageKit build, keep the rest."""
    if factory:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    else:
        root = bpy.data.collections.get(ROOT_COLLECTION)
        if root:
            for coll in [root, *root.children_recursive]:
                for obj in list(coll.objects):
                    data = obj.data
                    bpy.data.objects.remove(obj, do_unlink=True)
                    if data is not None and data.users == 0 and isinstance(data, bpy.types.Mesh):
                        bpy.data.meshes.remove(data)
            for coll in list(root.children_recursive):
                bpy.data.collections.remove(coll)
            bpy.data.collections.remove(root)

    scene = bpy.context.scene
    # 1 Blender unit == 1 stud. Unit system NONE so Blender shows plain numbers.
    scene.unit_settings.system = "NONE"
    scene.unit_settings.scale_length = 1.0


def collection(name: str) -> bpy.types.Collection:
    """Get/create a child collection under the GarageKit root."""
    scene = bpy.context.scene
    root = bpy.data.collections.get(ROOT_COLLECTION)
    if root is None:
        root = bpy.data.collections.new(ROOT_COLLECTION)
        scene.collection.children.link(root)
    coll = bpy.data.collections.get(name)
    if coll is None:
        coll = bpy.data.collections.new(name)
        root.children.link(coll)
    return coll
