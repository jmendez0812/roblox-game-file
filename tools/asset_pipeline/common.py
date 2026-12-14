"""Shared names, and the programs the pipeline starts: Blender and Lune."""

import json
import logging
import os
import pathlib
import re
import shutil
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
WORKER = pathlib.Path(__file__).with_name("blender_worker.py")
LOG = logging.getLogger("pipeline")

STATES = ["CONCEPT", "GENERATED", "PROCESSING", "REVIEW", "APPROVED", "PUBLISHED", "INTEGRATED"]
PROVIDERS = ["blender-script", "manual", "meshy", "tripo", "other"]
# No .gltf: it keeps its geometry and textures in other files, which would be left behind.
FORMATS = {".glb", ".fbx", ".obj"}


class PipelineError(Exception):
    """A problem the person running the command can fix."""


def find_blender():
    named = os.environ.get("BLENDER")
    if named:
        if not pathlib.Path(named).is_file():
            raise PipelineError(f"BLENDER is set to {named}, which does not exist")
        return named
    on_path = shutil.which("blender")
    if on_path:
        return on_path
    installs = pathlib.Path("C:/Program Files/Blender Foundation").glob("Blender */blender.exe")
    found = sorted(installs, key=lambda p: [int(n) for n in re.findall(r"\d+", p.parent.name)])
    if not found:
        raise PipelineError("Blender was not found. Set BLENDER to the full path of blender.exe")
    return str(found[-1])


def run_blender(job):
    """Runs one job in blender_worker.py and returns its answer."""
    with tempfile.TemporaryDirectory() as folder:
        request, answer = pathlib.Path(folder) / "job.json", pathlib.Path(folder) / "answer.json"
        request.write_text(json.dumps(job | {"answer": str(answer)}), "utf-8")
        command = [find_blender(), "--background", "--factory-startup", "--python-exit-code", "1",
                   "--python", str(WORKER), "--", str(request)]
        LOG.debug("running %s", command)
        try:
            done = subprocess.run(command, capture_output=True, text=True, encoding="utf-8",
                                  errors="replace", timeout=1800)
        except subprocess.TimeoutExpired:
            raise PipelineError(f"Blender took over 30 minutes to {job['action']}") from None
        LOG.debug("%s\n%s", done.stdout, done.stderr)
        if done.returncode or not answer.is_file():
            tail = "\n".join((done.stdout + done.stderr).strip().splitlines()[-12:])
            raise PipelineError(f"Blender failed to {job['action']}:\n{tail}")
        return json.loads(answer.read_text("utf-8"))


def read_definitions():
    """Sizes, names and slots from VehicleConfig, which is the only place that states them."""
    installed = str(pathlib.Path.home() / ".rokit" / "bin")
    lune = shutil.which("lune") or shutil.which("lune", path=installed)
    if not lune:
        raise PipelineError("Lune was not found. Run: rokit install")
    done = subprocess.run([lune, "run", "scripts/describe-vehicles"], cwd=ROOT,
                          capture_output=True, text=True, encoding="utf-8")
    if done.returncode:
        raise PipelineError(f"could not read VehicleConfig:\n{done.stderr.strip()}")
    return json.loads(done.stdout)
