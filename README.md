# roblox-game-file — Motorsport Garage Lobby

A semi-realistic Roblox motorsport garage lobby (hub-and-spoke tuning wings around a
central lobby) that connects to an existing race track. Geometry is generated in stages
by Blender Python scripts and imported into Roblox Studio; a generated Luau manifest lets
you rebuild the blockout from Parts and snap it to your track.

**Current stage: 3 — Bay architecture & props** (Stages 1 and 2 still build on their
own with `--stage 1` / `--stage 2`). Roadmap: [`docs/STAGES.md`](docs/STAGES.md).
Working notes for Claude Code sessions: [`CLAUDE.md`](CLAUDE.md).

| Stage 3 plan (props + clearance zones) | Stage 3 interior (from the mezzanine) |
|---|---|
| ![plan](docs/plans/stage3_plan.svg) | ![interior](docs/previews/stage3_interior.jpg) |
| ![cutaway](docs/previews/stage3_cutaway.jpg) | ![top](docs/previews/stage3_top.jpg) |

Stage 2: [plan](docs/plans/stage2_plan.svg) · [interior](docs/previews/stage2_interior.jpg) ·
[cutaway](docs/previews/stage2_cutaway.jpg) · [iso](docs/previews/stage2_iso.jpg) —
Stage 1: [plan](docs/plans/stage1_plan.svg) · [iso](docs/previews/stage1_iso.jpg) ·
[top](docs/previews/stage1_top.jpg)

## Quick start

```bash
python tools/validate.py --stage 3             # check the layout (no Blender needed)
blender --background --factory-startup --python blender/build.py -- --stage 3 --render iso,top,cutaway,interior
# -> exports/stage3/garage_stage3.glb  (+ .blend), docs/previews/stage3_*.jpg
# no Blender? scripts/setup_cloud_env.sh installs the bpy wheel into /tmp/bv
```

Then follow [`docs/ROBLOX_IMPORT.md`](docs/ROBLOX_IMPORT.md) to import and align it with
your track.

## Where to change things

- Room sizes, walls, doors, windows, gate width: `garage_kit/layout.py`
- Materials, grid, Roblox limits, lane colours, prop clearances: `garage_kit/config.py`
- Props per area: `garage_kit/stages/s3_<area>.py` (placement rules in `s3_site.py`)
- After edits: `python tools/export_roblox_layout.py && python tools/plan_svg.py && python -m pytest`
