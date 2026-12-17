"""Runs inside Substance 3D Painter. Textures one mesh from a job file, exports the maps and quits.

tools/asset_pipeline/garage_pipeline.py starts Painter with SUBSTANCE_PAINTER_PLUGINS_PATH set to this
folder and GARAGE_PAINTER_JOB set to the job. Without GARAGE_PAINTER_JOB this file does nothing, so it is
harmless in a normal Painter session.

Job (JSON):
  mesh      .fbx, one material, objects named for the recipe's `meshes` patterns
  high      optional .fbx with the detail to bake into the normal map
  size      512 or 1024
  out       folder for the maps
  layers    bottom to top, each with
              smart      name of a smart material, or
              fill       name of a base material, or neither for plain values
              meshes     patterns of object names it covers; missing means all
              optional   true if it is fine that no object matches
              scale      repeats across the UV square (fills only)
              color, color_blend, roughness, roughness_blend, metallic, opacity
              ao         alone: multiplies the baked shading into the color, with this opacity
  answer    where to write {"ok": bool, "maps": [...], "log": [...]}
"""

import fnmatch
import json
import os
import time
import traceback

JOB_PATH = os.environ.get("GARAGE_PAINTER_JOB")
EXPORT_PRESET = "Roblox (SurfaceAppearance)"
LIBRARY_WAIT_MS = 1500
LIBRARY_TRIES = 60

job = {}
library = {}
answer = {"ok": False, "maps": [], "log": []}
started = time.time()


def note(text):
    answer["log"].append(f"{time.time() - started:.1f} {text}")


def finish():
    import substance_painter as sp
    import substance_painter.application
    import substance_painter.project

    with open(job["answer"], "w", encoding="utf-8") as file:
        json.dump(answer, file, indent=1)
    if sp.project.is_open():
        sp.project.close()
    sp.application.close()


def guarded(step):
    """Painter swallows errors in callbacks, which would leave the pipeline waiting."""
    def run(*_):
        try:
            step()
        except Exception:  # pylint: disable=broad-except
            note(f"{step.__name__} failed:\n{traceback.format_exc()}")
            finish()
    return run


def open_project():
    import substance_painter as sp
    import substance_painter.event
    import substance_painter.project

    sp.event.DISPATCHER.connect_strong(sp.event.ProjectEditionEntered, guarded(paint))
    settings = sp.project.Settings(
        normal_map_format=sp.project.NormalMapFormat.OpenGL,
        default_texture_resolution=job["size"],
        import_cameras=False)
    sp.project.create(job["mesh"], settings=settings)


def bake():
    import substance_painter as sp
    import substance_painter.baking
    import substance_painter.event
    import substance_painter.textureset
    from PySide6 import QtCore

    texture_set = sp.textureset.all_texture_sets()[0]
    parameters = sp.baking.BakingParameters.from_texture_set(texture_set)
    common = parameters.common()
    exponent = job["size"].bit_length() - 1
    values = {common["OutputSize"]: (exponent, exponent)}
    if job.get("high"):
        values[common["HipolyMesh"]] = QtCore.QUrl.fromLocalFile(job["high"]).toString()
    else:
        values[common["LowAsHigh"]] = True
    sp.baking.BakingParameters.set(values)
    sp.event.DISPATCHER.connect_strong(sp.event.BakingProcessEnded, guarded(shade))
    sp.baking.bake_async(texture_set)


def named_resources(usage):
    import substance_painter as sp
    import substance_painter.resource

    found = {}
    for resource in sp.resource.search(""):
        try:
            if usage in resource.usages():
                # Base materials are named "concrete_cast/concrete_cast".
                found[resource.identifier().name.split("/")[-1]] = resource.identifier()
        except ValueError:
            pass  # Painter's own "postfx" resources are not in its Usage list.
    return found


def wait_for_library(tries=[0]):  # noqa: B006  the list keeps the count between calls
    """Painter runs plugins before it has finished reading its material library."""
    import substance_painter as sp
    import substance_painter.resource
    from PySide6 import QtCore

    smart = named_resources(sp.resource.Usage.SMART_MATERIAL)
    base = named_resources(sp.resource.Usage.BASE_MATERIAL)
    missing = [layer.get("smart") or layer.get("fill") for layer in job["layers"]
               if (layer.get("smart") and layer["smart"] not in smart)
               or (layer.get("fill") and layer["fill"] not in base)]
    if missing:
        tries[0] += 1
        if tries[0] > LIBRARY_TRIES:
            raise RuntimeError(f"not in the library: {missing}. Base materials: {sorted(base)}")
        QtCore.QTimer.singleShot(LIBRARY_WAIT_MS, guarded(wait_for_library))
        return
    note("library ready")
    library.update(smart=smart, base=base)
    open_project()


def paint():
    """Everything but the shading. After a bake, Painter's API refuses colors, so this comes first."""
    for layer in job["layers"]:
        if "ao" not in layer:
            add_layer(layer, library["smart"], library["base"])
    bake()


def shade():
    import substance_painter as sp
    import substance_painter.project

    for layer in job["layers"]:
        if "ao" in layer:
            add_shading(layer["ao"])
    sp.project.execute_when_not_busy(guarded(export))


def add_shading(opacity):
    import substance_painter as sp
    import substance_painter.layerstack as stack_api
    import substance_painter.textureset

    texture_set = sp.textureset.all_texture_sets()[0]
    color = sp.textureset.ChannelType.BaseColor
    shading = texture_set.get_mesh_map_resource(sp.textureset.MeshMapUsage.AO)
    if shading is None:
        raise RuntimeError("the shading map was not baked")
    node = stack_api.insert_fill(
        stack_api.InsertPosition.from_textureset_stack(texture_set.get_stack()))
    node.active_channels = {color}
    node.set_source(color, shading)
    node.set_blending_mode(stack_api.BlendingMode.Multiply, color)
    node.set_opacity(opacity, color)


def add_layer(layer, smart, base):
    import substance_painter as sp
    import substance_painter.colormanagement
    import substance_painter.layerstack as stack_api
    import substance_painter.textureset

    texture_set = sp.textureset.all_texture_sets()[0]
    position = stack_api.InsertPosition.from_textureset_stack(texture_set.get_stack())
    channels = sp.textureset.ChannelType
    added = []
    if layer.get("smart"):
        added.append(stack_api.insert_smart_material(position, smart[layer["smart"]]))
    elif layer.get("fill"):
        node = stack_api.insert_fill(position)
        node.set_material_source(base[layer["fill"]])
        node.set_projection_mode(stack_api.ProjectionMode.UV)
        parameters = node.get_projection_parameters()
        scale = layer.get("scale", 1)
        parameters.uv_transformation.scale_mode = stack_api.ScaleMode.Factors
        parameters.uv_transformation.scale = [scale, scale]
        node.set_projection_parameters(parameters)
        added.append(node)
    values = {
        channels.BaseColor: layer.get("color"),
        channels.Roughness: layer.get("roughness"),
        channels.Metallic: layer.get("metallic"),
    }
    values = {channel: value for channel, value in values.items() if value is not None}
    if values:
        position = stack_api.InsertPosition.from_textureset_stack(texture_set.get_stack())
        node = stack_api.insert_fill(position)
        node.active_channels = set(values)
        for channel, value in values.items():
            if isinstance(value, str):
                rgb = [int(value[i:i + 2], 16) / 255 for i in (1, 3, 5)]
            else:
                rgb = [value] * 3
            node.set_source(channel, sp.colormanagement.Color(*rgb))
            node.set_opacity(layer.get("opacity", 1.0), channel)
        for channel, key in ((channels.BaseColor, "color"), (channels.Roughness, "roughness")):
            if channel in values and layer.get(f"{key}_blend"):
                node.set_blending_mode(
                    getattr(stack_api.BlendingMode, layer[f"{key}_blend"]), channel)
        added.append(node)
    if layer.get("meshes"):
        names = [n for n in texture_set.all_mesh_names()
                 if any(fnmatch.fnmatch(n, pattern) for pattern in layer["meshes"])]
        if not names:
            if layer.get("optional"):
                for node in added:
                    stack_api.delete_node(node)
                return
            raise RuntimeError(f"no object matches {layer['meshes']}: {texture_set.all_mesh_names()}")
        for node in added:
            node.set_geometry_mask(stack_api.GeometryMaskMeshParams(inclusion_list=True, meshes=names))


def export():
    import substance_painter as sp
    import substance_painter.export
    import substance_painter.resource
    import substance_painter.textureset

    preset = sp.resource.ResourceID(context="starter_assets", name=EXPORT_PRESET)
    result = sp.export.export_project_textures({
        "exportShaderParams": False,
        "exportPath": job["out"],
        "defaultExportPreset": preset.url(),
        "exportList": [{"rootPath": sp.textureset.all_texture_sets()[0].name}],
        "exportParameters": [{"parameters": {
            "fileFormat": "png", "bitDepth": "8", "dithering": True,
            "sizeLog2": job["size"].bit_length() - 1,
            "paddingAlgorithm": "infinite"}}],
    })
    answer["maps"] = [path for paths in result.textures.values() for path in paths]
    answer["ok"] = result.status == sp.export.ExportStatus.Success
    note(f"export {result.status} {result.message}")
    finish()


def start_plugin():
    if not JOB_PATH:
        return
    from PySide6 import QtCore

    with open(JOB_PATH, encoding="utf-8") as file:
        job.update(json.load(file))
    QtCore.QTimer.singleShot(5000, guarded(wait_for_library))


def close_plugin():
    pass
