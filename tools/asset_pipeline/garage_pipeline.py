"""Builds the garage's new models and textures. Nothing here uploads or changes the game.

  py tools/asset_pipeline/garage_pipeline.py build                  models, then the checks
  py tools/asset_pipeline/garage_pipeline.py texture [set ...]      maps, in Substance 3D Painter
  py tools/asset_pipeline/garage_pipeline.py validate               the checks alone
  py tools/asset_pipeline/garage_pipeline.py preview [view ...]     renders of the Aero wing
  py tools/asset_pipeline/garage_pipeline.py all

Needs Blender, Substance 3D Painter for `texture`, and Pillow. Guide: docs/SUBSTANCE_WORKFLOW.md.
"""

import argparse
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

import garage_checks as checks
import painter
from common import PipelineError, find_blender
from painter import recipes

ROOT = checks.ROOT
OUT = ROOT / "exports" / "garage"
REPORT = ROOT / "art" / "garage" / "assets.json"
PREVIEWS = ROOT / "docs" / "previews" / "benchmark"
PREVIEW_BYTES = 200_000


def blender(*arguments):
    done = subprocess.run(
        [find_blender(), "--background", "--factory-startup", "--python-exit-code", "1",
         "--python", str(ROOT / "art" / "garage" / "build.py"), "--", *arguments],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
        stdin=subprocess.DEVNULL, timeout=1800)
    if done.returncode:
        tail = "\n".join((done.stdout + done.stderr).strip().splitlines()[-12:])
        raise PipelineError(f"Blender failed:\n{tail}")


def build():
    blender("meshes")
    validate(maps=False)


def check_maps(texture_set):
    folder = OUT / "textures"
    size = recipes.SIZES.get(texture_set, 1024)
    problems = [line for name in checks.MAPS
                for line in checks.check_map(folder / f"{texture_set}_{name}.png", size)]
    if texture_set == "Workshop" and not problems:
        from garage.sheet import SHEET, STRIPS

        problems = checks.check_normal_direction(
            folder / "Workshop_NormalMap.png", STRIPS["beam"], SHEET)
    return problems


def texture(sets):
    unknown = set(sets) - set(recipes.RECIPES)
    if unknown:
        raise PipelineError(f"no recipe for {sorted(unknown)}. Sets: {sorted(recipes.RECIPES)}")
    final = OUT / "textures"
    final.mkdir(parents=True, exist_ok=True)
    for name in sets or recipes.RECIPES:
        if not (OUT / "painter" / f"{name}_low.fbx").is_file():
            raise PipelineError("run `build` first: there is nothing to texture")
        # Remove this set's old maps first, so a failure cannot leave them looking new.
        for kind in checks.MAPS:
            (final / f"{name}_{kind}.png").unlink(missing_ok=True)
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
            try:
                made = painter.run(recipes.job(name, OUT / "painter", folder))
            except painter.PainterError as problem:
                raise PipelineError(f"{name}: {problem}") from None
            for path in made:
                shutil.move(path, final / path.name)
        problems = check_maps(name)
        if problems:
            raise PipelineError("\n".join(problems))
        print(f"textured {name}", flush=True)


def validate(maps=True):
    from garage_kit.stages import LATEST, build_plan

    if not REPORT.is_file():
        raise PipelineError("run `build` first: there is no assets.json")
    report, plan = json.loads(REPORT.read_text("utf-8")), build_plan(LATEST)
    problems = checks.check_all(plan, report)
    if maps:
        problems += [line for name in recipes.RECIPES for line in check_maps(name)]
    used = checks.wing_parts(plan)
    print(f"{len(report)} meshes, {sum(e['triangles'] for e in report.values())} unique triangles; "
          f"the wing draws {len(used)} parts and "
          f"{sum(report[n]['triangles'] for n in used if n in report)} triangles")
    if problems:
        raise PipelineError("\n".join(problems))
    print("OK")


def preview(views):
    blender("render", "--out", str(PREVIEWS), *(["--view", ",".join(views)] if views else []))
    if not views or "bay" in views:
        blender("render", "--out", str(PREVIEWS), "--view", "bay", "--before")
    for path in PREVIEWS.glob("aero_*.jpg"):
        shrink(path)


def shrink(path):
    """The repository only takes previews under 200 KB."""
    from PIL import Image

    quality = 85
    while path.stat().st_size > PREVIEW_BYTES and quality > 40:
        quality -= 5
        with Image.open(path) as image:
            pixels = image.convert("RGB")
        pixels.save(path, quality=quality, optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["build", "texture", "validate", "preview", "all"])
    parser.add_argument("names", nargs="*", help="texture sets or views; none means all")
    options = parser.parse_args()
    try:
        if options.action in ("build", "all"):
            build()
        if options.action in ("texture", "all"):
            texture(options.names)
        if options.action == "validate":
            validate()
        if options.action in ("preview", "all"):
            preview(options.names)
    except (PipelineError, painter.PainterError) as problem:
        print(f"FAILED: {problem}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
