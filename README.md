# roblox-game-file — Motorsport Garage Lobby

A semi-realistic Roblox motorsport garage lobby (hub-and-spoke tuning wings around a
central lobby) that connects to an existing race track. Geometry is generated in stages
by Blender Python scripts and imported into Roblox Studio; a generated Luau manifest lets
you rebuild the blockout from Parts and snap it to your track.

**Current stage: 4 — Signage, hero cars, collision & Studio wiring** (Stages 1–3 still
build on their own with `--stage 1|2|3`). Roadmap: [`docs/STAGES.md`](docs/STAGES.md).
Working notes for Claude Code sessions: [`CLAUDE.md`](CLAUDE.md).

| Stage 4 interior (signs, hanging boards, hero cars) | Stage 4 plan (signs + spawn pads) |
|---|---|
| ![interior](docs/previews/stage4_interior.jpg) | ![plan](docs/plans/stage4_plan.svg) |
| ![cutaway](docs/previews/stage4_cutaway.jpg) | ![top](docs/previews/stage4_top.jpg) |

Stage 3: [plan](docs/plans/stage3_plan.svg) · [interior](docs/previews/stage3_interior.jpg) ·
[cutaway](docs/previews/stage3_cutaway.jpg) · [top](docs/previews/stage3_top.jpg) —

Stage 2: [plan](docs/plans/stage2_plan.svg) · [interior](docs/previews/stage2_interior.jpg) ·
[cutaway](docs/previews/stage2_cutaway.jpg) · [iso](docs/previews/stage2_iso.jpg) —
Stage 1: [plan](docs/plans/stage1_plan.svg) · [iso](docs/previews/stage1_iso.jpg) ·
[top](docs/previews/stage1_top.jpg)

## Quick start

```bash
python tools/validate.py --stage 4             # check the layout (no Blender needed)
blender --background --factory-startup --python blender/build.py -- --stage 4 --render iso,top,cutaway,interior
# -> exports/stage4/garage_stage4.glb  (+ .blend), docs/previews/stage4_*.jpg
# no Blender? scripts/setup_cloud_env.sh installs the bpy wheel (+ the Luau CLI) into /tmp/bv
```

Then follow [`docs/ROBLOX_IMPORT.md`](docs/ROBLOX_IMPORT.md) (section 7 for Stage 4) to
import it, run the one-call Studio setup (materials, glass, neon, collision, signs,
prompts, lighting) and align it with your track.

## Where to change things

- Room sizes, walls, doors, windows, gate width: `garage_kit/layout.py`
- Materials, grid, Roblox limits, lane colours, prop clearances: `garage_kit/config.py`
- Props per area: `garage_kit/stages/s3_<area>.py` (placement rules in `s3_site.py`)
- Signs, hero cars, spawn pads, prompts, collision proxies: `garage_kit/stages/s4_*.py`
- Studio scripts: `roblox/src/shared/Garage*.luau`, server wiring `roblox/src/server/`
- After edits: `python tools/export_roblox_layout.py && python tools/plan_svg.py && python -m pytest`
