# Garage rooms: shared surfaces in four wings, then the Engine wing — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the Paint, Wheels, Engine and Exhaust wings Aero's surfaces and ceiling, measure what it
costs, then build the Engine wing's prop models up to the owner's Review 1.

**Architecture:** The single-room Aero data becomes a list of rooms (`art/garage/rooms.py`). Each room
writes one entry of `placements.json`; `GarageSkins.apply` applies them all. Shared-surface rooms are
generated from each wing's layout rectangle. The Engine wing's props are new Blender modules in the Aero
style, textured with the existing trim sheet plus new baked sets.

**Tech Stack:** Python 3.13 (+ bpy 5.3 for `art/`), Substance 3D Painter (via `garage_pipeline.py texture`),
Luau with Lune for the lobby build, Roblox Studio MCP for the playtest.

**Spec:** [`docs/superpowers/specs/2026-12-17-garage-rooms-design.md`](../specs/2026-12-17-garage-rooms-design.md),
which builds on [`2026-12-16-garage-visual-upgrade-design.md`](../specs/2026-12-16-garage-visual-upgrade-design.md).

## Global Constraints

- Layout, prop places, prompts, `COL_` collision, clearances, doors and lanes are unchanged.
- Parts stay the fallback for every prop and every room; `build-blockouts --no-skins` restores the old look.
- Aero's placements are the approved ones: no Aero model may move.
- No upload, `insert_asset`, `generate_*` or other use of the owner's Roblox account by Claude. Nothing is
  uploaded before the owner approves the Engine renders (Review 1).
- Props cars drive onto (`ScissorLift`, `DynoBay`, `AlignmentRack`) are not skinned.
- No real manufacturer names, logos or recognisable designs.
- Engine wing limits: ≤ 180 prop instances drawn, ≤ 45,000 unique triangles, ≤ 110,000 drawn.
- Checks before every commit: `lune run scripts/check`; after `tools` or `art` changes also
  `py tools/asset_pipeline/vehicle_pipeline.py selftest`, `py tools/asset_pipeline/garage_pipeline.py validate`
  and `pytest tests/test_garage_assets.py`. Commit and push to `claude/eloquent-mccarthy-ca7211` after each task.

## Review Focus

1. A wall between two upgraded wings (`WAL_Engine_Aero`, `WAL_Aero_Exhaust`): a facing on each side, never
   two on one side. Test in Task 2.
2. Light brightness when several rooms replace fixtures: each room's total stays as before, not a garage
   average. Test in Task 3.
3. A wing whose ceiling models would hit something tall: the paint booth, door coil housings, the dyno
   extraction drop. Test in Task 4 (overlap check against all solids, per room).
4. A room with missing ids (Engine before its upload): Engine props keep Parts while the shared surfaces
   and Aero still apply. Test in Task 2.
5. `placements.json` from an old single-room build: the lobby build must fail loudly, not skin nothing
   silently. Test in Task 2.

---

### Task 1: Rooms instead of one wing (Python)

**Files:**
- Create: `art/garage/rooms.py`
- Modify: `art/garage/aero_bay.py`, `tools/asset_pipeline/garage_checks.py`, `tools/asset_pipeline/garage_pipeline.py`, `art/garage/build.py`
- Test: `tests/test_garage_assets.py`

**Interfaces:**
- Produces: `rooms.ROOMS: list[module]`, in order; every room module has `ROOM: str`, `SKINS: dict[str, list[Place]]`,
  `scenery() -> list[Place]`, `REPLACED_ASSEMBLIES: tuple[str, ...]`, `SURFACES: dict[str, str]`,
  `WALL_TILE: str`, `WALLS: tuple[str, ...]`, `INSIDE: ((x, y, z), (x, y, z))`, `placements(report) -> dict`.
- Produces: `rooms.placements(report) -> {"rooms": [room.placements(report) for room in ROOMS]}`.
- `garage_checks.check_all(plan, report)` and `wing_parts(plan)` loop over `rooms.ROOMS` and name the room in
  each problem.
- `build.py` takes `--room NAME` (default: every room) for `render`; `meshes` builds every asset once.

- [ ] **Step 1: Write the failing tests**

```python
def test_rooms_start_with_aero_unchanged():
    assert rooms.ROOMS[0] is aero_bay
    saved = json.loads((ROOT / "art" / "garage" / "placements.json").read_text("utf-8"))
    assert saved["rooms"][0] == json.loads(json.dumps(aero_bay.placements(REPORT)))

def test_placements_for_the_game_are_up_to_date():  # replaces the single-room version
    saved = json.loads((ROOT / "art" / "garage" / "placements.json").read_text("utf-8"))
    assert saved == json.loads(json.dumps(rooms.placements(REPORT)))

def test_every_room_is_named_once():
    names = [room.ROOM for room in rooms.ROOMS]
    assert len(names) == len(set(names))
```

- [ ] **Step 2: Run them** — `build/py/Scripts/python -m pytest -q tests/test_garage_assets.py -k "rooms or placements"`. Expected: FAIL, `rooms` not found.
- [ ] **Step 3: Implement** `rooms.py` with `ROOMS = [aero_bay]`, the multi-room `placements`, and `garage_pipeline.py place` writing it. Loop `garage_checks` and `build.py` over `ROOMS`. Aero's entry must equal today's whole file.
- [ ] **Step 4: Run the tests and `garage_pipeline.py validate`.** Expected: PASS, `OK`.
- [ ] **Step 5: Commit** "Let the garage pipeline hold several rooms".

### Task 2: Several rooms in the lobby build (Luau)

**Files:**
- Modify: `scripts/blockouts/GarageSkins.luau`, `scripts/blockouts/GarageLobby.luau`, `scripts/build-blockouts.luau`
- Test: `tests/ScriptTests/GarageSkins.spec.luau`

**Interfaces:**
- Consumes: `placements.json` as `{ rooms: { Placements } }` from Task 1.
- Produces: `GarageSkins.Data.placements: { rooms: { Placements } }`; `GarageSkins.apply(garage, data) -> { [string]: Report }`
  keyed by room; `GarageSkins.materials(data)` covers the tiles of every room. A file without `rooms`
  raises `"placements.json is from an older build: run garage_pipeline.py place"`.
- Skins of each room go in `Skins/<Room>`; light emitters in `SkinLights/<Room>`. `ReplacedFixtures` holds
  every room's prefixes, comma-separated (the format `GarageLighting` already reads).

- [ ] **Step 1: Write the failing tests** in `GarageSkins.spec.luau`:
  - "two rooms skin their own props": an Aero prop and an Engine prop, ids only for Aero → `report.Aero.skinned` has 1, `report.Engine.keptParts` has 1.
  - "a wall between two rooms gets one facing on each side": wall `WAL_A_B` along X at z = 0, rooms on both sides → 2 facings, one with z < 0, one with z > 0.
  - "an old placements file is refused": `{ room = "Aero", ... }` without `rooms` → `apply` errors with the message above.
- [ ] **Step 2: Run** `lune run tests/run`. Expected: the 3 new tests FAIL.
- [ ] **Step 3: Implement** the room loop; the lobby build prints one line per room.
- [ ] **Step 4: Run** `lune run tests/run`, `lune run scripts/build-blockouts`. Expected: all pass; the Aero line reads `18 props, 47 other models, 8 lights, 3 tiled parts, 15 wall facings` as today.
- [ ] **Step 5: Commit** "Let the lobby build skin several rooms".

### Task 3: Light brightness per room

**Files:**
- Modify: `roblox/src/shared/GarageLighting.luau`
- Test: `tests/luau/smoke.luau`

**Interfaces:**
- Consumes: `SkinLights/<Room>` folders from Task 2.
- Brightness scale per room: `clamp(replaced fixtures in that room / emitters in that room, 1, 3)`. The room of a
  `Layout.lights` entry is its assembly's second name part (`LGT_<Room>_...`).

- [ ] **Step 1: Failing test** in `smoke.luau`: replace `LGT_Aero` with 4 emitters and `LGT_Engine` with 1 emitter →
  each Engine emitter's brightness is `#LGT_Engine fixtures` × the base, clamped to 3×; Aero's as before.
- [ ] **Step 2: Run** `build/py/Scripts/python -m pytest -q tests/test_luau_runtime.py`. If the `luau` CLI is missing it
  is skipped: say so in the report, and check the arithmetic in a Lune spec instead.
- [ ] **Step 3: Implement**, keeping the existing single-room test green.
- [ ] **Step 4: Run** the checks. **Step 5: Commit** "Keep each room's light as bright as before".

### Task 4: Shared surfaces in Paint, Wheels, Engine and Exhaust

**Files:**
- Create: `art/garage/wing_shell.py`, `art/garage/paint_bay.py`, `art/garage/wheels_bay.py`, `art/garage/engine_bay.py`, `art/garage/exhaust_bay.py`
- Modify: `art/garage/rooms.py`, `tools/asset_pipeline/garage_checks.py`
- Test: `tests/test_garage_assets.py`

**Interfaces:**
- Produces: `wing_shell.scenery(room_id) -> list[Place]`: trusses, ducts and `HexLight` + `HexLightGlow`, spaced from
  `garage_kit.layout.ROOMS` (the room's rect, inset 1 stud for walls), using the Aero spacing (truss pitch 18,
  4 per row, lights 18 apart in two rows) and no hard-coded coordinates.
- Produces: `wing_shell.room(room_id) -> dict` of the room-module fields from Task 1, with `SURFACES =
  {f"FLR_{id}": "AeroFloor", f"ROF_{id}": "AeroCeiling"}`, `WALL_TILE = "AeroWall"`, `WALLS` = the wall names whose
  centreline touches the room rect, `REPLACED_ASSEMBLIES = (f"LGT_{id}",)`, `SKINS = {}`.
- `paint_bay.py`, `wheels_bay.py`, `exhaust_bay.py` are each `wing_shell.room("<Room>")` exposed as module names.
  `engine_bay.py` starts the same and gets `SKINS` in Task 7.
- Floor tape is placed only where `garage_checks` finds it clear of props, `CLR_*` zones and `LNE_*` lanes;
  otherwise it is left out, and the room's test says how many pieces were left out.

- [ ] **Step 1: Failing tests:**

```python
@pytest.mark.parametrize("room_id", ["Paint", "Wheels", "Engine", "Exhaust"])
def test_wing_ceiling_is_clear_and_inside(room_id):
    module = next(r for r in rooms.ROOMS if r.ROOM == room_id)
    assert checks.check_room(PLAN, REPORT, module) == []  # overlaps with every solid, inside the room

def test_wings_reuse_the_uploaded_tiles():
    for module in rooms.ROOMS[1:]:
        assert set(module.SURFACES.values()) | {module.WALL_TILE} <= {"AeroFloor", "AeroCeiling", "AeroWall"}
```

- [ ] **Step 2: Run** `pytest -q tests/test_garage_assets.py -k "wing or tiles"`. Expected: FAIL.
- [ ] **Step 3: Implement** `wing_shell.py` and the four modules; add them to `ROOMS` after Aero. Run
  `garage_pipeline.py place` and `lune run scripts/build-blockouts`.
- [ ] **Step 4: Run** every check in Global Constraints, and Task 1's Aero test. Expected: pass; the lobby build
  prints a line per wing, with no `kept Parts` (these rooms have no prop skins yet).
- [ ] **Step 5: Commit** "Give the other four wings Aero's surfaces, ceiling and lights".

### Task 5: Measure and test in Studio

**Files:**
- Modify: this plan's Results section; `docs/PROJECT_STATUS.md`; `docs/CHANGELOG.md`; `docs/BLENDER_WORKFLOW.md`

**Interfaces:**
- Camera spots: the middle of each wing at eye height (y 7), looking along its long axis; plus the lobby centre
  looking east. Measured values per spot: `Stats.RenderCPUFrameTime`, `Stats.RenderGPUFrameTime`, the count of
  BaseParts and MeshParts in the wing, and the drawn triangles if the render stats offer them. The Luau used
  goes in the Results section so it can be run again.

- [ ] **Step 1:** Build `--no-skins`, `build-place`, playtest, record every spot after 5 s still. This is "before".
- [ ] **Step 2:** Build with skins, the same. This is "after".
- [ ] **Step 3:** Screenshots of each wing; check prompts and `FixtureLights` counts as in the Aero test.
- [ ] **Step 4:** Run `lune run scripts/studio-test garage`, with the Studio window kept in front (about 25 minutes).
  This also confirms the paint test fix of `dfa0206`.
- [ ] **Step 5:** Write the numbers and anything NOT TESTED; commit "Measure the wings with Aero's surfaces".

### Task 6: Engine wing models — structure and the reused pieces

**Files:**
- Create: `art/garage/engine_parts.py` (Blender: boards, stands, frames)
- Modify: `art/garage/structure.py` (a sized workbench and tool chest from the existing functions), `art/garage/assets.json` via `garage_pipeline.py build`
- Test: `tests/test_garage_assets.py`

**Interfaces:**
- Produces assets: `Workbench8x3`, `ToolChest` (or the Aero `ToolCabinet` if `check_skin` accepts it inside the
  prop's box), `CoiloverBoard`, `SteeringBoard`, `SeatStand`, `PalletBase`, `EngineStandFrame`, `CageFrame`,
  `CageJig`, each with `set = "Workshop"` (trim sheet).
- `structure.workbench(width=10, depth=4)` and `structure.tool_cabinet(width=3.6, depth=2, height=4.3)` gain size
  arguments; the Aero call sites keep their sizes, and the Aero meshes' `shape` fingerprints do not change.

- [ ] **Step 1: Failing test** `test_aero_meshes_unchanged_by_size_arguments`: every Aero asset's `shape` in
  `assets.json` equals `mesh-ids.json`. Plus `check_skin` for each new board against its prop's box.
- [ ] **Step 2–4:** Build (`garage_pipeline.py build`), validate, run the tests.
- [ ] **Step 5: Commit** "Build the Engine wing's benches, chests, boards and frames".

### Task 7: Engine wing models — engines, coilovers, seats, wheels, cages

**Files:**
- Create: `art/garage/engine_body.py` (Blender: `EngineBlock`, `Coilover`, `Spring`, `BucketSeat`, `SteeringWheel`,
  `RollCage`, `HalfCage`), `tools/asset_pipeline/painter/recipes.py` entries for each new baked set
- Modify: `art/garage/engine_bay.py` (`SKINS` for the 9 Engine props), `art/garage/assets.json`
- Test: `tests/test_garage_assets.py`

**Interfaces:**
- `engine_bay.SKINS` maps `Workbench`, `ToolChest`, `CoiloverBoard`, `SteeringBoard`, `SeatDisplay`, `EnginePallet`,
  `EngineStand`, `RollCageDisplay`, `RollCageJig` to lists of `Place`, in the prop's own space, as Aero does.
- New baked sets: at most 4 at 1024 px (engine, seat, steering wheel, coilover/cage metal); colour variants are tints.

- [ ] **Step 1: Failing tests:** every Engine prop's skin fits its prop box (`check_skin`); the wing's totals are
  within the Engine limits (`check_wing` with the room's numbers); originality: no asset name or text uses a
  real brand (the existing name check).
- [ ] **Step 2–4:** Build, `texture` the new sets in Painter, `validate`, run the tests.
- [ ] **Step 5: Commit** "Build and texture the Engine wing's models".

### Task 8: Engine renders for Review 1

**Files:**
- Create: `docs/previews/benchmark/engine_*.jpg` (< 200 KB each)
- Modify: `docs/BLENDER_WORKFLOW.md`, `docs/PROJECT_STATUS.md`, this plan's Results

- [ ] **Step 1:** `garage_pipeline.py preview` (or `build.py render --room Engine`): before and after views from the
  wing's door and two corners.
- [ ] **Step 2:** Send the renders to the owner with SendUserFile, with the triangle and texture numbers.
- [ ] **Step 3:** Commit "Render the Engine wing for review". **Stop here: Review 1.** Uploads, placing and the
  Engine Studio test follow the owner's approval, as for Aero.

## Results

### Tasks 1–4: several rooms, then the four wings (`41ce599`, `1598da9`)

The lobby build prints one line per room. Aero is unchanged; the four wings have no prop skins yet, and none keeps
Parts.

| Room | Other models | Lights (was bars) | Tiled parts | Wall facings | Left out by the clear-space rule |
| --- | --- | --- | --- | --- | --- |
| Aero | 47 | 8 (12) | 3 | 15 | — (hand placed) |
| Paint | 51 | 10 (12) | 3 | 16 | 2 trusses + 2 lights over the paint booth, 3 tape |
| Wheels | 57 | 12 (20) | 4 | 18 | 2 tape |
| Engine | 39 | 8 (12) | 3 | 13 | none |
| Exhaust | 36 | 7 (16) | 4 | 15 | 1 light at the dyno extraction hood, 3 tape |

### Task 5: measured in Studio (playtest, PC, Studio window in front)

`build/place-before.rbxl` was built with `build-blockouts --no-skins`, `build/place-after.rbxl` with skins. At each
spot the camera stood at eye height 7 in the middle of the room, looking along its long axis (the lobby: east),
5 s still, then 30 frames averaged. Seconds per frame; parts counted inside each room's floor, up to 30 studs.

| Spot | CPU before | CPU after | GPU before | GPU after | Parts before | Parts after (meshes) |
| --- | --- | --- | --- | --- | --- | --- |
| Lobby | 0.0062 | 0.0065 | 0.0003 | 0.0002 | 1966 | 1888 (88) |
| Paint | 0.0068 | 0.0071 | 0.0006 | 0.0004 | 600 | 570 (38) |
| Wheels | 0.0069 | 0.0069 | 0.0008 | 0.0005 | 720 | 730 (43) |
| Engine | 0.0062 | 0.0060 | 0.0006 | 0.0004 | 1303 | 1311 (39) |
| Aero | 0.0063 | 0.0065 | 0.0007 | 0.0008 | 783 | 429 (168) |
| Exhaust | 0.0064 | 0.0061 | 0.0007 | 0.0006 | 411 | 396 (33) |

The difference is within the noise of one PC: 6–7 ms on the CPU and under 1 ms on the GPU, before and after.
Drawn triangles are not offered by `Stats`, so they were not measured. The Luau is in
`build/measure/measure.luau` (not committed; `build/` is ignored), and repeated here:

```lua
-- Run in the Client of a playtest. Returns one line per room.
local Stats = game:GetService("Stats")
local camera = workspace.CurrentCamera
camera.CameraType = Enum.CameraType.Scriptable
local out = {}
for _, room in { "Lobby", "Paint", "Wheels", "Engine", "Aero", "Exhaust" } do
	local floor
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "FLR_" .. room then
			floor = d
		end
	end
	local top = floor.Position + Vector3.new(0, floor.Size.Y / 2, 0)
	local eye = top + Vector3.new(0, 7, 0)
	local dir = if room ~= "Lobby" and floor.Size.Z > floor.Size.X then Vector3.zAxis else Vector3.xAxis
	camera.CFrame = CFrame.lookAt(eye, eye + dir * 10)
	task.wait(5)
	local cpu, gpu = 0, 0
	for _ = 1, 30 do
		cpu += Stats.RenderCPUFrameTime
		gpu += Stats.RenderGPUFrameTime
		task.wait()
	end
	local half = Vector3.new(floor.Size.X / 2, 0, floor.Size.Z / 2)
	local low, high = top - half, top + half + Vector3.new(0, 30, 0)
	local parts, meshes = 0, 0
	for _, d in workspace:GetDescendants() do
		local p = d:IsA("BasePart") and d.Position
		if p and p.X >= low.X and p.X <= high.X and p.Z >= low.Z and p.Z <= high.Z
			and p.Y >= low.Y - 1 and p.Y <= high.Y then
			parts += 1
			meshes += if d:IsA("MeshPart") then 1 else 0
		end
	end
	out[room] = string.format("cpu %.4f, gpu %.4f, %d parts (%d meshes)", cpu / 30, gpu / 30, parts, meshes)
end
camera.CameraType = Enum.CameraType.Custom
return out
```

In the same playtest: 136 prompts (unchanged); 97 `FixtureLights`; `ReplacedFixtures` lists all five wings; each
wing's new lights are as bright in total as its old bars (Paint 1.2×, Wheels 1.67×, Engine and Aero 1.5×,
Exhaust 2.29× the fixture brightness). Screenshots: `docs/previews/benchmark/wings_studio_*.jpg`.

`lune run scripts/studio-test garage` stalled after 4 tests (all passed) because the Studio test window lost
focus: 55 tests are **NOT TESTED**, including the paint test fix of `dfa0206`. The full run moves to the end of
this plan, over everything at once.

**NOT TESTED:** the garage drive test (above), a phone, walking every doorway, and drawn triangles.

### Tasks 6–8: the Engine wing's models, waiting for Review 1

- **Built:** 16 new models.
  - On the workshop trim sheet: the bench and tool chest, resized from Aero's; coilover and steering boards; the seat
    stand; the pallet; the engine stand; the roll cage plinth; the welding jig.
  - With baked textures, in two new 1024 px sets, `EngineParts` and `Interior`: engine block, coilover row, spring,
    bucket seat, steering wheel, roll cage, half cage.
- **Placed:** all 9 Engine prop kinds (30 props) have SKINS in `engine_bay.py`.
- **Limits:** the wing draws 104,568 triangles in 170 parts (limits 110,000 and 180); 47 meshes, 32,591 unique
  triangles in all. Aero's meshes and textures are unchanged (shape guard test).
- **Renders:** `docs/previews/benchmark/engine_*.jpg` (5 views, Cycles on the GPU).
- **Not uploaded.** Until the owner approves and uploads them, the Engine props keep their Parts (`kept Parts ...
  is not uploaded` in `build-blockouts`), so the game is unchanged.
- **Checks:** `garage_pipeline validate` OK; garage asset tests 46 passed; `vehicle_pipeline selftest` passed;
  `lune run scripts/check` passed.
- **Uploaded by the owner:** 8 texture maps and 21 meshes (from `new.glb`, so Aero's were not uploaded again).
  `mesh-ids.json` gained 21 ids; no Aero id changed.
- **Studio playtest** (`build/place.rbxl`): all 170 Engine models loaded (none without its mesh), 142 with textures
  (the 28 glows have none); 30 props dressed; prompts unchanged at 136; the Engine props' own Parts are hidden,
  214 of them still colliding; 8 Engine lights. Each model sits on its prop (offsets equal the props' own center
  offsets). Two unrelated assets failed to load (`rbxassetid://203785492`, `81504106`), not garage ids.
  Screenshot: `docs/previews/benchmark/engine_studio.jpg`.
- **`lune run scripts/studio-test garage`:** 59 PASS, 0 FAIL, 0 NOT TESTED, with the four wings' shared surfaces
  and the Engine models in place. This also confirms the alignment rack (`f808304`) and paint test (`dfa0206`) fixes.
- **NOT TESTED:** frame time with the Engine models, a phone.

### Wheels wing: models, waiting for review

- **Built:** 9 models.
  - On the workshop sheet: the wheel rack, the tire rack and the brake board.
  - In one new baked set, `WheelsParts`: a nine-wheel set (chrome, black and bronze rims), a sixteen-tire set,
    a six-brake set (red, yellow and blue calipers), the tire changer, the wheel balancer and a tire stack.
  - Colors are in the texture, so one model holds several.
- **Dressed:** 34 props of 6 kinds. The alignment rack keeps its Parts (cars drive onto it), and so does the hero
  car on it.
- **Limits:** the wing draws 92,280 triangles in 142 parts (limits 110,000 and 180).
- **Fixed before review:** the recipe matched `*Brake*` against the BrakeSet's own name, which made the rotors
  red. `WheelsParts` layers now match the material after `__`.
- **Renders:** `docs/previews/benchmark/wheels_*.jpg`.
- **Checks:** `validate` OK, garage asset tests pass, `selftest` passed, `lune run scripts/check` passed.
- **Not uploaded**, so the game is unchanged.

### Wheels wing: in the game, and a frame-rate fix

- **Uploaded by the owner:** 11 meshes and 4 maps. `mesh-ids.json` gained 11 ids, and no old id changed.
- **Studio playtest:** 34 props dressed, 142 models loaded, prompts at 136, and the alignment rack keeps its Parts.
- **Drive test:** 57 PASS, 2 FAIL. The hypercar and the muscle coupe overshot the alignment rack.
- **Cause:** with the Wheels skins in, Studio ran at 5 fps when looking at the wheel racks (199 ms CPU a frame),
  against 58 fps in the lobby. Hiding the 7 BrakeSet models, or only their shadows, gave 60 fps and 6 ms. At 5 fps
  the driving test brakes too late.
  - Bisected: no skins passes; no Wheels prop skins passes; all but the changer and balancer fails.
  - Why this mesh's shadow costs so much is not known.
- **Fix:** `Place.shadow`, carried to `placements.json` as `"shadow": false` and to `CastShadow` by
  `GarageSkins`. Only BrakeSet uses it; a test checks it.
- **After the fix:** `car.hypercar_01.rack` PASS. Lune tests 132 passed; garage asset tests pass;
  `lune run scripts/check` passed.
- **Full drive test after the fix** (`lune run scripts/studio-test garage`, run by the owner): 59 PASS, 0 FAIL,
  0 NOT TESTED. All five cars stop on the alignment rack.

