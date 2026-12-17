# Aero benchmark, part 1: implementation plan

> **For agentic workers:** use superpowers:executing-plans. The owner approved the spec on 2026-12-16 and asked
> for work to continue to review 1. Stop there: nothing is uploaded and the game does not change.

**Goal:** models, PBR textures and preview renders of the Aero wing, ready for the owner's review.

**Architecture:** `art/garage` holds Blender Python models that replace prop kinds by name. A pipeline builds,
checks, textures (Painter) and renders them. The layout still comes from `garage_kit`.

**Tech stack:** Blender 5.3, Substance Painter 12.2, Python 3.10, pytest.

**Spec:** `docs/superpowers/specs/2026-12-16-garage-visual-upgrade-design.md`

## Global constraints

- 10,000 triangles for each mesh; 45,000 unique and 110,000 drawn in the wing; 180 instances.
- Maps: 1024 px or less, OpenGL normals, names `<Set>_<ColorMap|NormalMap|RoughnessMap|MetalnessMap>.png`.
- UVs stay within 0 to 1. Overlaps are allowed.
- A skin stays inside the size of the prop it replaces, so collision and clearances do not change.
- Textures, `.glb` and Painter files are not committed. Scripts, JSON and previews under 200 KB are.
- Own designs only. No real brands.

## Files

| Path | Purpose |
| --- | --- |
| `art/garage/trim.py` | Trim sheet strips, and UVs that map boxes and tubes onto them |
| `art/garage/structure.py` | Rack, board, stand, bench, cabinet, cart, truss, duct, hexagon light, tape |
| `art/garage/body.py` | Body parts: reused from `art/models`, plus new fenders and splitter |
| `art/garage/aero_bay.py` | Which meshes make each prop, and where the extra scenery goes |
| `art/garage/build.py` | Runs in Blender: build, measure, export, render |
| `tools/asset_pipeline/garage_checks.py` | Rules on the measured report. No Blender |
| `tools/asset_pipeline/garage_pipeline.py` | Command line |
| `tools/asset_pipeline/painter/` | The Painter plugin and the material recipes |
| `tests/test_garage_assets.py` | Tests of the checks, the trim sheet and the placements |

## Interfaces

- `structure.build() -> dict[str, Asset]` and `body.build() -> dict[str, Asset]`, where
  `Asset(objects: list, texture_set: str | None, neon: bool)`.
- `aero_bay.SKINS: dict[prop name, list[Place]]`, `aero_bay.scenery(room) -> list[Place]`, where
  `Place(asset, at, yaw, tint, scale)` is in the prop's own space (front toward -Y, floor at Z 0).
- `garage_checks.check_asset(entry) -> list[str]`, `check_bay(report) -> list[str]`: problems in plain words.

## Review focus

1. A mesh that leaves its prop's box blocks a doorway or pokes through a wall: `check_bay` rejects it.
2. A UV outside 0 to 1 smears in game: `check_asset` rejects it.
3. Scenery in a `CLR_` walkway: `check_bay` rejects it.
4. Painter closes or fails partway: the pipeline reports it and never uses old maps as new ones.
5. A DirectX normal map looks inverted: the map check tests the green channel on a known slope.

## Tasks

- [ ] 1. Tag `backup/before-garage-upgrade`; `pytest` in `.venv`; baseline tests pass.
- [ ] 2. Checks and their tests; trim sheet; rack; `build` and `validate`.
- [ ] 3. The other structure assets.
- [ ] 4. Body parts.
- [ ] 5. Painter driver and recipes; map checks.
- [ ] 6. Bay render beside the "before" image and the reference; at least two rounds of improvement.
- [ ] 7. Docs, checks, commit, push.
