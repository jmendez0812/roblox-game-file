"""Starts Substance 3D Painter for one job and waits for its answer."""

import json
import os
import pathlib
import subprocess
import tempfile
import time

PLUGIN = pathlib.Path(__file__).with_name("plugin")
DEFAULT = pathlib.Path(
    "C:/Program Files/Adobe/Adobe Substance 3D Painter/Adobe Substance 3D Painter.exe")
TIMEOUT = 240
CLOSING_SECONDS = 20


class PainterError(Exception):
    """Painter could not texture a mesh. The message says why."""


def find_painter():
    path = pathlib.Path(os.environ.get("SUBSTANCE_PAINTER") or DEFAULT)
    if not path.is_file():
        raise PainterError(f"Substance 3D Painter was not found at {path}. Set SUBSTANCE_PAINTER")
    return path


def run(job):
    """Runs `job` (see plugin/startup/garage_texturing.py) and returns the paths of the new maps."""
    out = pathlib.Path(job["out"])
    out.mkdir(parents=True, exist_ok=True)
    # Old maps must never pass for new ones if Painter fails.
    for old in out.glob("*Map.png"):
        old.unlink()
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        request, answer = pathlib.Path(folder) / "job.json", pathlib.Path(folder) / "answer.json"
        request.write_text(json.dumps(job | {"answer": str(answer)}), "utf-8")
        environment = os.environ | {
            "SUBSTANCE_PAINTER_PLUGINS_PATH": str(PLUGIN), "GARAGE_PAINTER_JOB": str(request)}
        with open(pathlib.Path(folder) / "painter.log", "w", encoding="utf-8") as log:
            process = subprocess.Popen([str(find_painter())], env=environment, stdout=log,
                                       stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)
            try:
                end = time.time() + TIMEOUT
                while not answer.is_file() and process.poll() is None and time.time() < end:
                    time.sleep(0.5)
                time.sleep(0.5)
                if not answer.is_file():
                    raise PainterError("Painter closed or timed out before it finished")
                result = json.loads(answer.read_text("utf-8"))
            finally:
                # Only the copy started here. A Painter the person has open is another process.
                try:
                    process.wait(CLOSING_SECONDS)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
    if not result["ok"]:
        raise PainterError("\n".join(result["log"]))
    return [pathlib.Path(path) for path in result["maps"]]
