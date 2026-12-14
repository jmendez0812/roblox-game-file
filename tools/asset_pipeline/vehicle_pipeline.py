"""Takes a vehicle from a generated or modelled source to an approved, exportable model.

  py tools/asset_pipeline/vehicle_pipeline.py COMMAND [VEHICLE] [options]

  list                       every vehicle and its state
  new VEHICLE --provider P   start a vehicle; --file copies in a .glb, .fbx or .obj
  process VEHICLE            clean, orient, scale and check the source in Blender
  validate VEHICLE|all       check the manifest and the last processed result
  thumbnail VEHICLE          render the front, side and rear
  report VEHICLE             print the report and save it as Markdown
  state VEHICLE STATE        move to the next state, or back to an earlier one
  export VEHICLE             write a .glb for Studio and read it back; needs approval
  selftest                   run the whole path on a made-up car in a temporary folder

--dry-run shows what would happen. --force replaces finished work. Needs only Python 3.10 or
later, Blender and Lune. See docs/ASSET_PIPELINE.md.
"""

import argparse
import json
import logging
import pathlib
import shutil
import sys

import checks
from common import (
    FORMATS, LOG, PROVIDERS, ROOT, STATES, PipelineError, read_definitions, run_blender)
from vehicle import Vehicle


def list_vehicles(folder, definitions):
    for vehicle_id, definition in sorted(definitions.items()):
        vehicle = Vehicle(folder, vehicle_id, definitions)
        state = vehicle.load().state if vehicle.path.is_file() else "not started"
        LOG.info("%-20s %-16s %s", vehicle_id, definition["displayName"], state)


def new(vehicle, options):
    if vehicle.path.exists():
        raise PipelineError(f"{vehicle.path} already exists")
    if options.provider == "blender-script":
        raise PipelineError("write the manifest by hand for a scripted car, like tuner_coupe_01")
    source = options.file
    if source and not source.is_file():
        raise PipelineError(f"{source} does not exist")
    if source and source.suffix.lower() not in FORMATS:
        raise PipelineError(f"{source.name} must end in {', '.join(sorted(FORMATS))}")
    stored = f"source/{vehicle.id}{source.suffix.lower()}" if source else None
    if options.dry_run:
        LOG.info("would create %s%s", vehicle.path, f" and copy in {source}" if source else "")
        return
    vehicle.folder.mkdir(parents=True, exist_ok=True)
    if source:
        (vehicle.folder / "source").mkdir(exist_ok=True)
        shutil.copyfile(source, vehicle.folder / stored)
    vehicle.manifest = {
        "id": vehicle.id, "state": "CONCEPT", "assetVersion": 1, "provider": options.provider,
        "license": "", "references": [], "source": {"kind": "mesh", "file": stored},
        "import": {"noseAxis": "+Y", "targetTriangles": None, "materials": {}},
        "components": {}, "history": []}
    vehicle.set_state("GENERATED" if source else "CONCEPT", "created")
    vehicle.save()
    LOG.info("created %s", vehicle.path)


def process(vehicle, options):
    if not vehicle.source_files():
        raise PipelineError("there is no source file yet")
    fingerprint = vehicle.fingerprint()
    approved = vehicle.manifest.get("approvedFingerprint")
    reopens = vehicle.is_at_least("APPROVED") and approved != fingerprint
    if reopens and not options.force:
        raise PipelineError(f"{vehicle.id} is {vehicle.state}, and its source has changed since it "
                            "was approved. --force processes it and returns it to REVIEW")
    if vehicle.processed() and not options.force:
        LOG.info("%s is up to date; --force processes it again", vehicle.id)
        return
    if options.dry_run:
        LOG.info("would process %s into %s%s", vehicle.source_files()[0].name, vehicle.blend,
                 " and return it to REVIEW" if reopens else "")
        return

    vehicle.work.mkdir(parents=True, exist_ok=True)
    vehicle.result.unlink(missing_ok=True)
    source = vehicle.manifest["source"]
    is_script = source["kind"] == "script"
    result = run_blender({
        "action": "process", "kind": source["kind"], "blend": str(vehicle.blend),
        "source": source["module"] if is_script else str(vehicle.source_files()[0]),
        "import": vehicle.manifest["import"], "components": vehicle.manifest["components"],
        "length": vehicle.definition["dimensions"]["length"],
        "slots": vehicle.definition["slots"]})
    result["fingerprint"] = fingerprint
    vehicle.result.write_text(json.dumps(result, indent=2), "utf-8")

    errors = print_checks(vehicle, result)
    if reopens or not vehicle.is_at_least("APPROVED"):
        vehicle.manifest.pop("approvedFingerprint", None)
        state = "PROCESSING" if errors else "REVIEW"
        if vehicle.state != state:
            vehicle.set_state(state, f"{len(errors)} errors" if errors else "ready to look at")
        vehicle.save()
    if errors:
        raise PipelineError(f"{len(errors)} errors to fix in the source or {vehicle.path.name}")


def require_result(vehicle):
    result = vehicle.processed()
    if not result:
        raise PipelineError(f"{vehicle.id} has no up to date result. Run: process {vehicle.id}")
    return result


def print_checks(vehicle, result):
    """Prints every problem and returns the errors."""
    errors, warnings = checks.check_result(vehicle, result)
    size = result["size"]
    LOG.info("%s: %d parts, %d triangles, %.2f long x %.2f wide x %.2f high", vehicle.id,
             len(result["meshes"]), result["triangles"], size["length"], size["width"],
             size["height"])
    for text in errors:
        LOG.error("ERROR    %s", text)
    for text in warnings:
        LOG.warning("WARNING  %s", text)
    return errors


def validate(vehicle, options):
    if vehicle.state == "CONCEPT":
        LOG.info("%s: manifest is valid; no model yet", vehicle.id)
        return
    if print_checks(vehicle, require_result(vehicle)):
        raise PipelineError(f"{vehicle.id} is not valid")


def thumbnail(vehicle, options):
    require_result(vehicle)
    folder = vehicle.work / "previews"
    if options.dry_run:
        LOG.info("would render front, side and rear into %s", folder)
        return
    folder.mkdir(parents=True, exist_ok=True)
    images = [folder / f"{view}.png" for view in ("front", "side", "rear")]
    for image in images:
        image.unlink(missing_ok=True)
    run_blender({"action": "thumbnail", "blend": str(vehicle.blend), "folder": str(folder)})
    for image in images:
        if not image.is_file() or not image.read_bytes().startswith(b"\x89PNG"):
            raise PipelineError(f"{image} was not rendered")
        LOG.info("rendered %s", image)


def report(vehicle, options):
    result = require_result(vehicle)
    errors, warnings = checks.check_result(vehicle, result)
    data, size = vehicle.manifest, result["size"]
    lines = [f"# {vehicle.definition['displayName']} ({vehicle.id})", "",
             f"- State: {data['state']}, version {data['assetVersion']}",
             f"- Made with: {data['provider']}",
             f"- License: {data['license'] or 'not recorded'}",
             f"- Size: {size['length']:.2f} long, {size['width']:.2f} wide, "
             f"{size['height']:.2f} high",
             f"- {result['triangles']} triangles in {len(result['meshes'])} parts", "",
             "## Checks", ""]
    lines += [f"- ERROR: {e}" for e in errors] + [f"- Warning: {w}" for w in warnings]
    if not errors and not warnings:
        lines.append("- No problems found")
    lines += ["", "## Parts", "", "| Part | Material | Triangles |", "| --- | --- | --- |"]
    lines += [f"| {m['name']} | {m['material']} | {m['triangles']} |"
              for m in sorted(result["meshes"], key=lambda m: -m["triangles"])]
    text = "\n".join(lines) + "\n"
    print(text)
    if not options.dry_run:
        (vehicle.work / "report.md").write_text(text, "utf-8", newline="\n")


def change_state(vehicle, options):
    target, now = STATES.index(options.state), STATES.index(vehicle.state)
    if target == now:
        raise PipelineError(f"{vehicle.id} is already {vehicle.state}")
    if target > now + 1:
        raise PipelineError(f"the next state after {vehicle.state} is {STATES[now + 1]}")
    if options.state in ("GENERATED", "PROCESSING", "REVIEW") and target > now:
        raise PipelineError("new and process set this state by themselves")
    if not options.note:
        raise PipelineError("--note is needed: say who decided, or what was done")
    if target > now:
        check_next_state(vehicle, options.state)
    if options.dry_run:
        LOG.info("would move %s from %s to %s", vehicle.id, vehicle.state, options.state)
        return
    if options.state == "APPROVED" and target > now:
        vehicle.manifest["approvedFingerprint"] = vehicle.fingerprint()
    elif target < STATES.index("APPROVED"):
        vehicle.manifest.pop("approvedFingerprint", None)
    vehicle.set_state(options.state, options.note)
    vehicle.save()
    LOG.info("%s is now %s", vehicle.id, options.state)


def check_next_state(vehicle, state):
    if print_checks(vehicle, require_result(vehicle)):
        raise PipelineError("a model with errors cannot move on")
    if state == "APPROVED" and not vehicle.manifest["license"].strip():
        raise PipelineError(f"fill in license in {vehicle.path.name} first")
    if state == "PUBLISHED":
        ids = json.loads((ROOT / "art/mesh-ids.json").read_text("utf-8"))
        if not any(name.startswith(f"{vehicle.id}__") for name in ids):
            raise PipelineError(f"art/mesh-ids.json has no ids for {vehicle.id}")
    if state == "INTEGRATED":
        model = ROOT / f"assets/Vehicles/{vehicle.id}.rbxm"
        if not model.is_file():
            raise PipelineError(f"{model} does not exist. Run: lune run scripts/build-models")


def export(vehicle, options):
    result = require_result(vehicle)
    if not vehicle.is_at_least("APPROVED"):
        raise PipelineError(f"{vehicle.id} is {vehicle.state}. A person must approve it first")
    if vehicle.manifest.get("approvedFingerprint") != result["fingerprint"]:
        raise PipelineError(f"{vehicle.id} has changed since it was approved")
    if vehicle.output.exists() and not options.force:
        raise PipelineError(f"{vehicle.output} exists. --force replaces it")
    if options.dry_run:
        LOG.info("would export %s", vehicle.output)
        return
    vehicle.output.parent.mkdir(parents=True, exist_ok=True)
    unchecked = vehicle.output.with_name("unchecked.glb")
    answer = run_blender({"action": "export", "blend": str(vehicle.blend),
                          "output": str(unchecked)})
    same_size = all(abs(answer["size"][axis] - value) < 0.01
                    for axis, value in result["size"].items())
    if answer["triangles"] != result["triangles"] or not same_size:
        raise PipelineError(f"{unchecked} does not match the processed model: "
                            f"{answer['triangles']} triangles, size {answer['size']}")
    unchecked.replace(vehicle.output)
    LOG.info("exported %s and read it back: %d triangles", vehicle.output, answer["triangles"])


COMMANDS = {"new": new, "process": process, "validate": validate, "thumbnail": thumbnail,
            "report": report, "state": change_state, "export": export}


def read_arguments():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True, metavar="COMMAND")
    for name in ("list", "selftest", *COMMANDS):
        command = commands.add_parser(name)
        command.add_argument("--verbose", action="store_true", help="show Blender's output")
        if name not in COMMANDS:
            continue
        command.add_argument("vehicle")
        command.add_argument("--dry-run", action="store_true")
        command.add_argument("--force", action="store_true")
        if name == "new":
            command.add_argument("--provider", choices=PROVIDERS, required=True)
            command.add_argument("--file", type=pathlib.Path)
        if name == "state":
            command.add_argument("state", choices=STATES)
            command.add_argument("--note")
    return parser.parse_args()


def set_up_log(verbose):
    LOG.setLevel(logging.DEBUG)
    screen = logging.StreamHandler(sys.stdout)
    screen.setLevel(logging.DEBUG if verbose else logging.INFO)
    screen.setFormatter(logging.Formatter("%(message)s"))
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    file = logging.FileHandler(build / "asset-pipeline.log", encoding="utf-8")
    file.setFormatter(logging.Formatter("%(asctime)s %(levelname)s %(message)s"))
    LOG.addHandler(screen)
    LOG.addHandler(file)
    LOG.debug("--- %s", sys.argv[1:])


def main():
    options = read_arguments()
    set_up_log(options.verbose)
    folder = ROOT / "art" / "vehicles"
    try:
        definitions = read_definitions()
        if options.command == "list":
            list_vehicles(folder, definitions)
        elif options.command == "selftest":
            import selftest

            selftest.run(definitions)
        elif options.command == "validate" and options.vehicle == "all":
            for vehicle_id in sorted(definitions):
                if (folder / vehicle_id / "vehicle.json").is_file():
                    validate(Vehicle(folder, vehicle_id, definitions).load(), options)
        else:
            vehicle = Vehicle(folder, options.vehicle, definitions)
            if options.command != "new":
                vehicle.load()
            COMMANDS[options.command](vehicle, options)
    except PipelineError as problem:
        LOG.error("%s", problem)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
