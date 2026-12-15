# roblox-game-file — Motorsport Garage Lobby

A semi-realistic Roblox motorsport garage lobby (hub-and-spoke tuning wings around a
central lobby) that connects to an existing race track. Geometry is generated in stages
by Blender Python scripts and imported into Roblox Studio; a generated Luau manifest lets
you rebuild the blockout from Parts and snap it to your track.

**Current stage: 1 — Shell & Layout.** Roadmap: [`docs/STAGES.md`](docs/STAGES.md).
Working notes for Claude Code sessions: [`CLAUDE.md`](CLAUDE.md).

| Plan (studs, north/track ↑) | Stage 1 blockout |
|---|---|
| ![plan](docs/plans/stage1_plan.svg) | ![iso](docs/previews/stage1_iso.jpg) |

## Quick start

```bash
python tools/validate.py                      # check the layout (no Blender needed)
blender --background --factory-startup --python blender/build.py -- --stage 1 --render iso,top
# -> exports/stage1/garage_stage1.glb  (+ .blend), docs/previews/stage1_*.jpg
```

Then follow [`docs/ROBLOX_IMPORT.md`](docs/ROBLOX_IMPORT.md) to import and align it with
your track.

## Where to change things

- Room sizes, walls, doors, windows, gate width: `garage_kit/layout.py`
- Materials, grid, Roblox limits, lane colours: `garage_kit/config.py`
- After edits: `python tools/export_roblox_layout.py && python tools/plan_svg.py && python -m pytest`
