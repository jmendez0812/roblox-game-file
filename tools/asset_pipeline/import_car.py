"""Prepare an external road car in Blender and register a Studio import in the game."""
import argparse
import json
import math
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

from common import FORMATS, ROOT, PipelineError, read_definitions, run_blender

REGISTRY = Path("src/shared/Config/ImportedCars.luau")
FIELDS = ("length", "width", "height", "front", "rear", "diameter", "frontTrack", "rearTrack")


def check_id(key):
    if not re.fullmatch(r"[a-z][a-z0-9_]{1,37}", key) or "__" in key:
        raise PipelineError("Use a lower-case id such as midnight_gt_01 with single underscores.")
    if key in read_definitions() or (ROOT / f"assets/Parts/{key}.rbxm").exists():
        raise PipelineError(f"{key} already exists. Choose a new id.")


def dimensions(result, length):
    guides = result["guides"]
    diameter = sum(p[3] for p in guides) / 4
    if any(abs(p[2] - diameter / 2) > .08 or abs(p[3] - diameter) > .1
           or abs(p[4] - diameter) > .14 for p in guides):
        raise PipelineError("Wheel guides must be circular, equal-sized and on the ground.")
    data = dict(length=length, width=result["width"], height=result["height"], diameter=diameter)
    for axle, left, right in (("front", guides[1], guides[3]), ("rear", guides[0], guides[2])):
        if abs(left[0] + right[0]) > .12 or abs(left[1] - right[1]) > .12:
            raise PipelineError(f"Asymmetric {axle} wheel positions. Check nose direction.")
        data[axle] = -(left[1] + right[1]) / 2
        data[axle + "Track"] = (right[0] - left[0]) / 2
    if any(not 1.5 <= data[axle + "Track"] <= data["width"] / 2 + .1
           or abs(data[axle]) + diameter / 2 > length / 2 + .05 for axle in ("front", "rear")):
        raise PipelineError("Wheel guides extend outside the body or sit too close to the centre.")
    if result["clearance"] < .3:
        raise PipelineError("Body below 0.30 studs. Separate all wheel geometry or raise the chassis.")
    if not (12 <= length <= 18 and 4 <= data["width"] <= 8 and 2.5 <= data["height"] <= 6.6
            and 1.8 <= diameter <= 3.2 and 6 <= data["rear"] - data["front"] <= 12):
        raise PipelineError(f"Outside the road-car bay envelope. Check --length and --nose. {data}")
    if any(m["triangles"] > 20000 for m in result["meshes"]) or result["triangles"] > 20000:
        raise PipelineError("Reduce the body to 20,000 triangles before importing.")
    return {k: round(v, 5) for k, v in data.items()}


def kit_for(key):
    path = ROOT / "art/vehicles" / key / "kit.json"
    if not path.exists():
        return {}
    spec = json.loads(path.read_text("utf-8"))
    names = [spec["wheel"], *spec["parts"]]
    if (len(set(names + [key])) != len(names) + 1
            or any(not re.fullmatch(r"[a-z][a-z0-9_]{1,37}", name) or "__" in name for name in names)
            or not re.fullmatch(r"[A-Za-z0-9_-]+\.glb", spec["source"])):
        raise PipelineError("Invalid kit part ID or upgrades filename.")
    spec["source"] = str(path.parent / "source" / spec["source"])
    return spec


def pivots(key, kit):
    result = {key: [0, 0, 0]}
    if kit:
        result[kit["wheel"]] = [0, 0, 0]
        result.update({k: pivot for k, (_, pivot) in kit["parts"].items()})
    return result


def prepare(args, folder):
    if not 12 <= args.length <= 18:
        raise PipelineError("Choose a road-car length between 12 and 18 studs.")
    source = args.file.resolve()
    if source.suffix.lower() not in FORMATS or not source.is_file():
        raise PipelineError("Choose a GLB, FBX or OBJ file.")
    materials = {}
    for pair in args.material:
        original, sep, target = pair.partition("=")
        if not sep or not original or not target:
            raise PipelineError("Use --material Bodywork=Paint")
        materials[original] = target
    folder.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=folder) as temp:
        output = Path(temp) / f"{args.id}.glb"
        job = {"action": "package", "source": str(source), "id": args.id,
               "output": str(output), "length": args.length,
               "components": {name: "Wheels" for name in args.wheel},
               "import": {"materials": materials, "noseAxis": args.nose}}
        kit = kit_for(args.id)
        if kit:
            if args.length != kit["length"] or args.nose != "+Y":
                raise PipelineError("Use the kit's authored length and +Y nose for its mounting points.")
            job["kit"] = kit
        result = run_blender(job)
        spec = dimensions(result, args.length)
        spec["name"] = args.name or args.id.replace("_", " ").title()
        registry_entry(args.id, spec)
        manifest = {}
        for key, pivot in pivots(args.id, kit).items():
            group = [m for m in result["meshes"] if m["mesh"].startswith(key + "__")]
            if not group:
                raise PipelineError(f"Missing meshes for {key}")
            manifest[key] = {"pivot": pivot, "meshes": group}
        output.replace(folder / output.name)
        for name, value in (("manifest", manifest), ("car", spec)):
            (folder / f"{name}.json").write_text(json.dumps(value, indent=2), "utf-8")
    print(f"Ready for Studio: {folder / output.name} ({result['triangles']} triangles)")
    print(json.dumps(spec, indent=2))


def run(cwd, *command):
    result = subprocess.run(command, cwd=cwd, text=True, capture_output=True)
    if result.returncode:
        raise PipelineError(result.stdout + result.stderr)


def registry_entry(key, spec):
    if not isinstance(spec["name"], str) or not 1 <= len(spec["name"].strip()) <= 32:
        raise PipelineError("Display name must be 1 to 32 characters.")
    if any(ord(c) < 32 for c in spec["name"]):
        raise PipelineError("Control characters in display name.")
    if not all(type(spec[k]) in (int, float) and math.isfinite(spec[k]) for k in FIELDS):
        raise PipelineError("Invalid car dimensions.")
    fields = ", ".join(f"{k} = {spec[k]}" for k in FIELDS)
    return f'cars["{key}"] = {{ name = {json.dumps(spec["name"], ensure_ascii=False)}, {fields} }}\n'


def install(key, folder, place, root=ROOT):
    manifest = folder / "manifest.json"
    spec = json.loads((folder / "car.json").read_text("utf-8"))
    data = json.loads(manifest.read_text("utf-8"))
    meshes = data.get(key, {}).get("meshes", [])
    expected = pivots(key, kit_for(key))
    if (data.keys() != expected.keys() or not any(m["material"] == "Paint" for m in meshes)
            or any(d["pivot"] != expected[name] or not d["meshes"]
                   or any(m["mesh"] != name + "__" + m["material"] for m in d["meshes"])
                   for name, d in data.items())):
        raise PipelineError("Unexpected manifest. Prepare this car again.")
    model = Path(f"assets/Vehicles/{key}.rbxm")
    export = Path(f"art/export/{key}.json")
    mesh_ids = Path("art/mesh-ids.json")
    parts = [Path(f"assets/Parts/{name}.rbxm") for name in expected if name != key]
    if any((root / path).exists() for path in [model, export, *parts]):
        raise PipelineError("Existing car files would be overwritten.")
    # Stage the actual game assemblers in isolation. Do not edit the catalogue on a bad import.
    with tempfile.TemporaryDirectory(dir=folder) as temp:
        stage = Path(temp)
        for config in ("rokit.toml", "stylua.toml"):
            shutil.copy(ROOT / config, stage / config)
        for path in ("src/shared", "scripts"):
            shutil.copytree(root / path, stage / path)
        for name in ("texture-ids.json", "texture-packs.json"):
            if (root / "art" / name).is_file():
                (stage / "art").mkdir(exist_ok=True)
                shutil.copy(root / "art" / name, stage / "art" / name)
        registry = (stage / REGISTRY).read_text("utf-8").rstrip()
        if not registry.endswith("return cars"):
            raise PipelineError("Unrecognized car registry.")
        (stage / REGISTRY).write_text(registry.removesuffix("return cars") +
                                      registry_entry(key, spec) + "return cars\n", "utf-8")
        run(stage, "stylua", str(REGISTRY))
        run(stage, "lune", "run", "scripts/read-mesh-ids", str(place.resolve()), str(manifest.resolve()), "ids.json")
        run(stage, "lune", "run", "scripts/build-models", str(manifest.resolve()), "ids.json")
        ids = json.loads((root / mesh_ids).read_text("utf-8"))
        new_ids = json.loads((stage / "ids.json").read_text("utf-8"))
        if parts and set(ids.values()) & set(new_ids.values()):
            raise PipelineError("The kit references an existing mesh ID. Review the upload.")
        if ids.keys() & new_ids.keys():
            raise PipelineError("Mesh name collision. No changes written.")
        files = {model: (stage / model).read_bytes(), export: manifest.read_bytes(),
                 mesh_ids: (json.dumps(ids | new_ids, indent=2) + "\n").encode(),
                 REGISTRY: (stage / REGISTRY).read_bytes()}
        files.update({path: (stage / path).read_bytes() for path in parts})
        backups = {p: (root / p).read_bytes() if (root / p).exists() else None for p in files}
        try:
            for path, content in files.items():
                (root / path).write_bytes(content)
        except OSError:
            for path, content in backups.items():
                if content is None:
                    (root / path).unlink(missing_ok=True)
                else:
                    (root / path).write_bytes(content)
            raise
    print(f"Installed {key}. Run lune run scripts/build-place to rebuild the game.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    make = sub.add_parser("prepare")
    make.add_argument("id")
    make.add_argument("file", type=Path)
    make.add_argument("--name")
    make.add_argument("--length", type=float, default=15.5)
    make.add_argument("--nose", choices=["+Y", "-Y", "+X", "-X"], default="+Y")
    make.add_argument("--wheel", action="append", default=[], help="Extra wheel object name")
    make.add_argument("--material", action="append", default=[], help="SourceName=Paint etc.")
    add = sub.add_parser("install")
    add.add_argument("id")
    add.add_argument("place", type=Path)
    args = parser.parse_args()
    try:
        check_id(args.id)
        folder = ROOT / "build/car-imports" / args.id
        if args.command == "prepare":
            prepare(args, folder)
        else:
            install(args.id, folder, args.place)
    except (PipelineError, OSError, ValueError, KeyError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
