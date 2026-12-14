"""What makes a vehicle manifest or a processed model acceptable."""

import pathlib
import re

from common import FORMATS, PROVIDERS, ROOT, STATES

NOSE_AXES = ["+Y", "-Y", "+X", "-X"]

MESH_TRIANGLES = 20000  # Roblox's limit for one mesh.
# Targets for a complete car, from docs/VEHICLE_ARCHITECTURE.md.
CAR_TRIANGLES = 20000
CAR_PARTS = 25
SIZE_TOLERANCE = 0.1
POSITION_TOLERANCE = 0.05  # studs

FIELDS = {"id": str, "state": str, "assetVersion": int, "provider": str, "license": str,
          "references": list, "source": dict, "import": dict, "components": dict, "history": list}
OPTIONAL_FIELDS = {"approvedFingerprint"}


def check_manifest(vehicle):
    data = vehicle.manifest
    problems = [f"{key} is missing or is not a {kind.__name__}"
                for key, kind in FIELDS.items() if not isinstance(data.get(key), kind)]
    problems += [f"{key} is not a known field"
                 for key in data.keys() - FIELDS.keys() - OPTIONAL_FIELDS]
    if problems:
        return problems

    if data["id"] != vehicle.id:
        problems.append(f"id is {data['id']}, but the folder is {vehicle.id}")
    if data["state"] not in STATES:
        return problems + [f"state must be one of {', '.join(STATES)}"]
    if data["provider"] not in PROVIDERS:
        problems.append(f"provider must be one of {', '.join(PROVIDERS)}")

    kind = data["source"].get("kind")
    if kind == "script":
        problems += check_script_source(data["source"])
    elif kind == "mesh":
        problems += check_mesh_source(vehicle)
    else:
        problems.append("source.kind must be script or mesh")

    slots = {"Body", *vehicle.definition["slots"]}
    problems += [f"component {name} uses {slot}, which is not a slot of this vehicle"
                 for name, slot in data["components"].items() if slot not in slots]
    if vehicle.is_at_least("APPROVED") and not data["license"].strip():
        problems.append("license must say where the design came from and that it may be used")
    return problems


def check_script_source(source):
    problems = []
    if not re.fullmatch(r"[a-z_]+", str(source.get("module"))):
        problems.append("source.module must name a module in art/models")
    files = source.get("files")
    if not files:
        problems.append("source.files must list the scripts that shape the car")
    return problems + [f"source file {f} does not exist"
                       for f in files or [] if not (ROOT / f).is_file()]


def check_mesh_source(vehicle):
    data, problems = vehicle.manifest, []
    name = data["source"].get("file")
    if name is None:
        if data["state"] != "CONCEPT":
            problems.append("source.file is needed after the CONCEPT state")
    elif pathlib.PurePosixPath(name).suffix.lower() not in FORMATS:
        problems.append(f"source.file must end in {', '.join(sorted(FORMATS))}")
    elif vehicle.folder.resolve() not in (vehicle.folder / name).resolve().parents:
        problems.append("source.file must be inside the vehicle's folder")
    elif not (vehicle.folder / name).is_file():
        problems.append(f"source file {name} does not exist")

    settings = data["import"]
    if settings.get("noseAxis") not in NOSE_AXES:
        problems.append(f"import.noseAxis must be one of {', '.join(NOSE_AXES)}")
    if not isinstance(settings.get("materials"), dict):
        problems.append("import.materials must map source materials to materials in art/kit.py")
    target = settings.get("targetTriangles")
    if target is not None and (type(target) is not int or target < 1):
        problems.append("import.targetTriangles must be a whole number, or null to keep all")
    return problems


def check_result(vehicle, result):
    """Returns (errors, warnings) for a processed model."""
    errors, warnings = [], []
    for name in result["unmappedMaterials"]:
        errors.append(f"material {name!r} is not in import.materials")
    for name in result["missingComponents"]:
        errors.append(f"component {name!r} is not in the source file")
    if not any(m["material"] == "Paint" for m in result["meshes"]):
        errors.append("nothing uses the Paint material, so the car could not change color")

    for axis in ("length", "width", "height"):
        actual, wanted = result["size"][axis], vehicle.definition["dimensions"][axis]
        if abs(actual - wanted) > wanted * SIZE_TOLERANCE:
            warnings.append(f"{axis} is {actual:.2f} studs, but VehicleConfig says {wanted}")
    if abs(result["lowest"]) > POSITION_TOLERANCE:
        errors.append(f"lowest point is at {result['lowest']:.2f}; tires must touch 0")
    if abs(result["sideOffset"]) > POSITION_TOLERANCE:
        errors.append(f"the car is {result['sideOffset']:.2f} studs off centre")

    for mesh in result["meshes"]:
        if mesh["triangles"] > MESH_TRIANGLES:
            errors.append(f"{mesh['name']} has {mesh['triangles']} triangles; "
                          f"Roblox allows {MESH_TRIANGLES}")
    if result["triangles"] > CAR_TRIANGLES:
        warnings.append(f"{result['triangles']} triangles; the target is {CAR_TRIANGLES}")
    if len(result["meshes"]) > CAR_PARTS:
        warnings.append(f"{len(result['meshes'])} parts; the target is {CAR_PARTS}")
    if "Wheels" not in result["slots"]:
        warnings.append("no component is assigned to Wheels, so wheels could not be swapped")
    # Scripted cars are open on purpose: each material is its own piece.
    if result["openEdges"] and vehicle.manifest["source"]["kind"] == "mesh":
        warnings.append(f"{result['openEdges']} open or overlapping edges; look for holes")
    return errors, warnings
