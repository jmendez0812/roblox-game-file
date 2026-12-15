"""Build the garage in Blender, validate, export and (optionally) render.

Run any of these from the repo root:

  # Blender installed (Windows: "C:\\Program Files\\Blender Foundation\\Blender 4.2\\blender.exe")
  blender --background --factory-startup --python blender/build.py -- --stage 1

  # Plain Python with the bpy wheel (Python version must match the wheel)
  python blender/build.py --stage 1

  # Blender GUI: Scripting workspace -> Open blender/build.py -> Run Script
  #   (uses DEFAULTS below; rebuilds only the GarageKit collection, keeps the rest)

Options (after `--` when launched through blender):
  --stage N         build stages 1..N cumulatively (default: latest implemented)
  --export LIST     comma list of glb,fbx,blend,none   (default: glb,blend)
  --split           also write one .glb per collection (S1_Walls.glb, ...)
  --out DIR         output folder (default: exports/stageN)
  --scale F         export scale multiplier (default 1.0 = 1 BU -> 1 stud)
  --render LIST     preview renders: iso,top,cutaway,interior -> docs/previews/stageN_<view>.jpg
  --samples N       Cycles samples for previews (default 24)
  --skip-validate   build even if validation finds errors
"""

from __future__ import annotations

import argparse
import importlib
import sys
from pathlib import Path


def _repo_root() -> Path:
    candidates = []
    try:
        candidates.append(Path(__file__).resolve().parent.parent)
    except NameError:
        pass
    try:  # Blender text editor: the open text's file path
        import bpy
        txt = bpy.context.space_data.text if bpy.context.space_data else None
        if txt and txt.filepath:
            candidates.append(Path(bpy.path.abspath(txt.filepath)).resolve().parent.parent)
    except Exception:
        pass
    candidates.append(Path.cwd())
    for c in candidates:
        if (c / "garage_kit" / "__init__.py").exists():
            return c
    raise SystemExit("Cannot find repo root (folder containing garage_kit/). Run from the repo root.")


ROOT = _repo_root()
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

# Re-running inside one Blender session: drop cached modules so edits apply.
for mod in [m for m in sys.modules if m == "garage_kit" or m.startswith("garage_kit.")]:
    del sys.modules[mod]

import bpy  # noqa: E402

from garage_kit.config import PREVIEW_ONLY_GROUPS, ROBLOX_MAX_TRIS_PER_MESH, STAGE_TRI_BUDGET  # noqa: E402
from garage_kit.stages import LATEST, build_plan  # noqa: E402
from garage_kit.validate import validate  # noqa: E402
from garage_kit.blender_backend import export, render  # noqa: E402
from garage_kit.blender_backend.realize import realize_plan  # noqa: E402

importlib.invalidate_caches()


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1:]       # blender ... --python build.py -- <args>
    elif not bpy.app.background or {"-b", "--background", "-P", "--python"} & set(argv):
        argv = []                                # GUI "Run Script", or blender without `--`: defaults
    else:
        argv = argv[1:]                          # python blender/build.py <args>  (bpy wheel)
    p = argparse.ArgumentParser(description="Build the motorsport garage")
    p.add_argument("--stage", type=int, default=LATEST)
    p.add_argument("--export", default="glb,blend")
    p.add_argument("--split", action="store_true")
    p.add_argument("--out", default=None)
    p.add_argument("--scale", type=float, default=1.0)
    p.add_argument("--render", default="")
    p.add_argument("--samples", type=int, default=24)
    p.add_argument("--skip-validate", action="store_true")
    return p.parse_args(argv)


def tri_count(obj) -> int:
    """Rendered tris of a mesh object (0 for text previews and invisible COL_ proxies)."""
    if obj.type != "MESH" or obj.get("gk_kind") == "collision_proxy":
        return 0
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    gui = not bpy.app.background
    plan = build_plan(args.stage)

    errors, warns = validate(plan)
    for w in warns:
        print(f"[warn] {w}")
    for e in errors:
        print(f"[ERROR] {e}")
    if errors and not args.skip_validate:
        print(f"Validation failed with {len(errors)} error(s). Fix garage_kit/layout.py or pass --skip-validate.")
        return 1

    made = realize_plan(plan, factory_reset=not gui)

    # ---- summary ---------------------------------------------------------
    total = 0
    print(f"\n== Stage {plan.stage} build summary ==")
    for group in sorted(made):
        objs = made[group]
        tris = sum(tri_count(o) for o in objs if o.type == "MESH")
        total += tris
        worst = max((o for o in objs if o.type == "MESH"), key=tri_count, default=None)
        extra = f"  (max {worst.name}: {tri_count(worst)})" if worst else ""
        print(f"  {group:16s} {len(objs):4d} objects {tris:7d} tris{extra}")
        for o in objs:
            raw = sum(len(p.vertices) - 2 for p in o.data.polygons) if o.type == "MESH" else 0
            if raw > ROBLOX_MAX_TRIS_PER_MESH:
                print(f"  [ERROR] {o.name} has {raw} tris > Roblox cap {ROBLOX_MAX_TRIS_PER_MESH}")
    budget = STAGE_TRI_BUDGET.get(plan.stage, 0)
    print(f"  TOTAL {total} tris rendered (stage budget {budget})")
    if plan.props:
        shared = {o.data for objs in made.values() for o in objs if o.type == "MESH" and o.data.name.startswith("PM_")}
        utris = sum(sum(len(p.vertices) - 2 for p in me.polygons) for me in shared)
        n_obj = sum(1 for objs in made.values() for o in objs if o.type == "MESH" and o.data in shared)
        print(f"  props: {len(plan.props)} instances of {len(plan.prop_defs)} defs -> {n_obj} objects "
              f"linking {len(shared)} shared meshes ({utris} unique tris)")
    if plan.collision:
        px = [o for objs in made.values() for o in objs if o.get("gk_kind") == "collision_proxy"]
        ptris = sum(len(p.vertices) - 2 for me in {o.data for o in px} for p in me.polygons)
        print(f"  collision: {len(px)} COL_ proxies sharing {len(plan.collision)} meshes ({ptris} tris, hidden)")
    if plan.signs:
        print(f"  signs: {len(plan.signs)} SurfaceGui texts (+ preview text objects, not exported)")
    print()

    # ---- export ------------------------------------------------------------
    out = Path(args.out) if args.out else ROOT / "exports" / f"stage{plan.stage}"
    kinds = {k.strip() for k in args.export.split(",") if k.strip() and k.strip() != "none"}
    export_groups = [g for g in sorted(made) if not g.endswith("_Markers") and g not in PREVIEW_ONLY_GROUPS]
    export_objs = [o for g in export_groups for o in made[g]]
    base = f"garage_stage{plan.stage}"
    if "glb" in kinds:
        print("wrote", export.export_glb(export_objs, out / f"{base}.glb", args.scale))
        if args.split:
            for g in export_groups:
                print("wrote", export.export_glb(made[g], out / "split" / f"{base}_{g}.glb", args.scale))
    if "fbx" in kinds:
        print("wrote", export.export_fbx(export_objs, out / f"{base}.fbx", args.scale))
    if "blend" in kinds and not gui:
        print("wrote", export.save_blend(out / f"{base}.blend"))

    for view in [v.strip() for v in args.render.split(",") if v.strip()]:
        png = ROOT / "docs" / "previews" / f"stage{plan.stage}_{view}.jpg"
        print("rendered", render.render_preview(png, view=view, samples=args.samples))
    return 0


if __name__ == "__main__":
    code = main(sys.argv)
    if bpy.app.background and code:
        sys.exit(code)
