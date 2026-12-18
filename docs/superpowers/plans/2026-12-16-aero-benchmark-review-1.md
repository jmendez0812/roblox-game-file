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
| `art/garage/sheet.py`, `parts.py` | Trim sheet strips, and UVs that map boxes and tubes onto them |
| `art/garage/sheet_model.py` | Detailed surfaces for the normal maps of the trim sheet, floor, walls and roof |
| `art/garage/structure.py` | Rack, board, stand, bench, cabinet, cart, truss, duct, hexagon light, tape |
| `art/garage/body.py` | Body parts: reused from `art/models`, plus new fenders and splitter |
| `art/garage/aero_bay.py` | Which meshes make each prop, and where the extra scenery goes |
| `art/garage/build.py` | Runs in Blender: build, measure, export, render |
| `tools/asset_pipeline/garage_checks.py` | Rules on the measured report. No Blender |
| `tools/asset_pipeline/garage_pipeline.py` | Command line |
| `tools/asset_pipeline/painter/` | The Painter plugin and the material recipes |
| `tests/test_garage_assets.py` | Tests of the checks, the trim sheet and the placements |

## Interfaces

- `structure.ASSETS`: functions that return (textured objects, glowing objects). `body.build()` returns
  `{name: (texture set, simple objects, detailed objects)}`.
- `aero_bay.SKINS: dict[prop name, list[Place]]`, `aero_bay.scenery() -> list[Place]`, where
  `Place(asset, at, yaw, tilt, tint, scale)` is in the prop's own space (front toward -Y, floor at Z 0).
- `garage_checks.check_asset`, `check_skin`, `check_scenery` and `check_wing` return problems in plain words.

## Review focus

1. A mesh that leaves its prop's box blocks a doorway or pokes through a wall: `check_skin` rejects it.
2. A UV outside 0 to 1 smears in game: `check_asset` rejects it.
3. Scenery in a `CLR_` walkway: `check_scenery` rejects it.
4. Painter closes or fails partway: the pipeline reports it and never uses old maps as new ones.
5. A DirectX normal map looks inverted: the map check tests the green channel on a known slope.

## Tasks

- [x] 1. Tag `backup/before-garage-upgrade`; `pytest` in `build/py`; baseline recorded (3 tests already failed).
- [x] 2. Checks and their tests; trim sheet; rack; `build` and `validate`.
- [x] 3. The other structure assets.
- [x] 4. Body parts.
- [x] 5. Painter driver and recipes; map checks.
- [x] 6. Bay render beside the "before" image and the reference; at least two rounds of improvement.
- [x] 7. Docs, checks, commit, push.

## Results

The owner approved these renders on 2026-12-17.

![Before, with the same camera and the same total light power](../../previews/benchmark/aero_before_bay.jpg)
![The Aero benchmark](../../previews/benchmark/aero_bay.jpg)

More views: [racks](../../previews/benchmark/aero_racks.jpg), [bench](../../previews/benchmark/aero_bench.jpg),
[stand](../../previews/benchmark/aero_stand.jpg), [ceiling](../../previews/benchmark/aero_ceiling.jpg).

26 models, 17,927 unique triangles, 109,547 drawn, 168 mesh parts and 7 texture sets. All checks pass. These are
Blender renders with stand-in lights. Roblox will look different, and nothing has been tested there.

What changed between renders:

1. The room itself was missing, because building the body parts deleted it. The floor and walls textures were nearly
   black, because the bake saw the back of the detailed surfaces. Steel looked
   black because it was fully metallic. The fenders were plain rings and the back of the bench was empty.
2. The "before" and "after" views used different light. Both now use the same power. All walls got concrete.
3. The walls became cooler, the roof brighter, and the splitter went on the bench.

Against [the reference](../../reference/04_aero_bay_interior.jpg):

| Close | Still different |
| --- | --- |
| Racks with punched posts, bracing and LED bars | Trusses are lighter, and there are fewer beams and ducts |
| Hexagon lights, lit fender boards, hazard tape | The floor is less glossy and has fewer stains |
| Bumpers, hoods, fenders and wings with real shapes | Less clutter: no boxes, exhaust boards, hoist or people |
| Cabinet, carts and bumper stand | The bench stands in the room with its back to the door, as in the current layout |

Different from the plan: there is no separate `selftest`, `export` or `report` command. Tests do the first job, and
`build` does the other two. Sign frames and cable trays were not remade.

## In Studio (step 8, partly)

Tested on 2026-12-17 in a playtest of `build/place.rbxl`, built from this branch:

- 18 props show their models: 13 racks, 2 fender walls, 2 bumper stands and the bench, plus 47 other models. Each
  sits within 0.11 studs of its prop's center. Screenshots: [bay](../../previews/benchmark/aero_studio_bay.jpg),
  [bench](../../previews/benchmark/aero_studio_bench.jpg).
- All 168 meshes and 143 surface appearances loaded, with no asset errors from their ids.
- `GarageSetup` changed none of the new models at run time. The fender walls and bumper stands still block, the
  racks' and bench's collision shapes are unchanged, and the 18 prompts are where they were.
- The wing's 12 light bars became 8 lights under the hexagons, with the same total brightness.
- The floor, roof and 15 wall facings show their tiling textures at run time, untinted, with no flicker against
  the walls. Screenshot: [racks](../../previews/benchmark/aero_studio_racks.jpg).
- `lune run scripts/studio-test garage`: 57 PASS, 2 FAIL, none in the Aero wing. The sports coupe stood tilted
  (8.62 degrees) on the alignment rack in the Wheels wing, and the tuner coupe's paint request was rate limited.

**NOT TESTED:** frame rate and draw calls before and after, a phone, walking each doorway, and the lighting comparison screenshots.
