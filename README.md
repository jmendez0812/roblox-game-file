# roblox-game-file — Motorsport Garage Lobby

A semi-realistic Roblox motorsport garage lobby (hub-and-spoke tuning wings around a
central lobby) that connects to an existing race track. Geometry is generated in stages
by Blender Python scripts and imported into Roblox Studio; a generated Luau manifest lets
you rebuild the blockout from Parts and snap it to your track.

**Current stage: 2 — Structure, glass, catwalks & lanes** (Stage 1 shell still builds
on its own with `--stage 1`). Roadmap: [`docs/STAGES.md`](docs/STAGES.md).
Working notes for Claude Code sessions: [`CLAUDE.md`](CLAUDE.md).

| Stage 2 plan (studs, north/track ↑) | Stage 2 interior (from the mezzanine) |
|---|---|
| ![plan](docs/plans/stage2_plan.svg) | ![interior](docs/previews/stage2_interior.jpg) |
| ![cutaway](docs/previews/stage2_cutaway.jpg) | ![iso](docs/previews/stage2_iso.jpg) |

Stage 1: [plan](docs/plans/stage1_plan.svg) · [iso](docs/previews/stage1_iso.jpg) ·
[top](docs/previews/stage1_top.jpg)

## Quick start

```bash
python tools/validate.py --stage 2             # check the layout (no Blender needed)
blender --background --factory-startup --python blender/build.py -- --stage 2 --render iso,top,cutaway,interior
# -> exports/stage2/garage_stage2.glb  (+ .blend), docs/previews/stage2_*.jpg
# no Blender? scripts/setup_cloud_env.sh installs the bpy wheel into /tmp/bv
```

Then follow [`docs/ROBLOX_IMPORT.md`](docs/ROBLOX_IMPORT.md) to import and align it with
your track.

## Where to change things

- Room sizes, walls, doors, windows, gate width: `garage_kit/layout.py`
- Materials, grid, Roblox limits, lane colours: `garage_kit/config.py`
- After edits: `python tools/export_roblox_layout.py && python tools/plan_svg.py && python -m pytest`
