"""Runs the whole pipeline on a made-up car, and checks that it refuses what it should."""

import argparse
import pathlib
import tempfile

import vehicle_pipeline as pipeline
from common import LOG, PipelineError, run_blender
from vehicle import Vehicle

# Not a real car, whose state and mesh ids would change what the pipeline allows.
VEHICLE_ID = "self_test_car"
SIZED_LIKE = "sports_coupe_01"


def options(**changes):
    defaults = {"dry_run": False, "force": False, "note": "self test", "state": None,
                "provider": "manual", "file": None}
    return argparse.Namespace(**(defaults | changes))


def require(condition, message):
    if not condition:
        raise PipelineError(f"self test failed: {message}")


def expect_refusal(text, command, vehicle, **changes):
    try:
        command(vehicle, options(**changes))
    except PipelineError as problem:
        require(text in str(problem), f"expected a refusal about {text!r}, got: {problem}")
        LOG.info("refused as expected: %s", str(problem).splitlines()[0])
        return
    require(False, f"expected a refusal about {text!r}, but it was allowed")


def run(definitions):
    definitions = definitions | {VEHICLE_ID: definitions[SIZED_LIKE]}
    with tempfile.TemporaryDirectory() as temporary:
        folder = pathlib.Path(temporary)
        sample, blend = folder / "sample.glb", folder / "sample.blend"
        run_blender({"action": "sample", "blend": str(blend),
                     "output": str(sample.with_suffix(""))})
        require(blend.stat().st_size > 0, "Blender did not save the .blend file")
        require(sample.read_bytes()[:4] == b"glTF", "Blender did not export a .glb file")

        vehicle = Vehicle(folder, VEHICLE_ID, definitions)
        check_import(vehicle, sample)
        check_formats(folder, vehicle)
        check_approval(vehicle)
    LOG.info("self test passed")


def check_import(vehicle, sample):
    pipeline.new(vehicle, options(file=sample, dry_run=True))
    require(not vehicle.path.exists(), "--dry-run wrote a file")
    pipeline.new(vehicle, options(file=sample))
    expect_refusal("already exists", pipeline.new, vehicle, file=sample)

    vehicle.load()
    vehicle.manifest["import"]["noseAxis"] = "-X"
    expect_refusal("errors to fix", pipeline.process, vehicle)
    require(vehicle.load().state == "PROCESSING", "a model with errors must stay in PROCESSING")

    vehicle.manifest["import"]["materials"] = {
        "mat_0": "Paint", "mat_1": "Glass", "mat_2": "Rubber"}
    vehicle.manifest["components"] = {"tires": "Wheels"}
    expect_refusal("no up to date result", pipeline.validate, vehicle)
    pipeline.process(vehicle, options())
    pipeline.validate(vehicle.load(), options())

    result = vehicle.processed()
    size, wanted = result["size"], vehicle.definition["dimensions"]
    require(abs(size["length"] - wanted["length"]) < 0.01 and size["width"] < size["length"],
            f"the sample was not turned and scaled correctly: {size}")
    # The sample's cabin sits toward the rear, so this catches a nose turned backwards.
    require(result["glassCenter"] < -0.5, f"the nose points backwards: {result['glassCenter']}")
    require({m["material"] for m in result["meshes"]} == {"Paint", "Glass", "Rubber"},
            "the sample lost a material")
    require("Wheels" in result["slots"], "the tires were not assigned to Wheels")


def check_formats(folder, vehicle):
    """The same car must come out the same from every format."""
    expected = vehicle.processed()
    for suffix in (".fbx", ".obj"):
        result = run_blender({
            "action": "process", "kind": "mesh", "source": str(folder / f"sample{suffix}"),
            "blend": str(folder / "other.blend"), "import": vehicle.manifest["import"],
            "components": vehicle.manifest["components"],
            "length": vehicle.definition["dimensions"]["length"]})
        require(not result["unmappedMaterials"], f"{suffix} lost its material names")
        require(result["slots"] == expected["slots"], f"{suffix} lost its object names")
        require(abs(result["glassCenter"] - expected["glassCenter"]) < 0.02
                and all(abs(result["size"][axis] - value) < 0.02
                        for axis, value in expected["size"].items()),
                f"{suffix} came out differently: {result['size']}")
        LOG.info("%s gives the same car", suffix)


def check_approval(vehicle):
    pipeline.thumbnail(vehicle, options())
    expect_refusal("must approve it first", pipeline.export, vehicle)
    expect_refusal("next state", pipeline.change_state, vehicle, state="PUBLISHED")
    expect_refusal("fill in license", pipeline.change_state, vehicle, state="APPROVED")
    vehicle.manifest["license"] = "Made by the self test"
    pipeline.change_state(vehicle, options(state="APPROVED"))
    pipeline.export(vehicle, options())
    expect_refusal("--force replaces it", pipeline.export, vehicle)
    expect_refusal("has no ids", pipeline.change_state, vehicle, state="PUBLISHED")

    vehicle.manifest["import"]["targetTriangles"] = 400
    expect_refusal("changed since it", pipeline.process, vehicle)
    pipeline.process(vehicle, options(force=True))
    require(vehicle.state == "REVIEW", "a changed model must return to REVIEW")
    require(vehicle.processed()["triangles"] <= 480, "the model was not reduced to its target")
