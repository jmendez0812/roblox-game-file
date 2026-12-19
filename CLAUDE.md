# CLAUDE.md

This repository holds one Roblox game in two parts. Follow the sync protocol in every session, then
the rules of the part you are changing.

| Part | Folders | Rules |
| --- | --- | --- |
| Automotive Showdown, the game | `src/`, `art/`, `assets/`, `world/`, `scripts/`, `tests/*Tests/`, `tools/asset_pipeline/`, `tools/vehicle-workshop/` | [Part 1](#part-1-automotive-showdown) |
| Motorsport garage lobby | `garage_kit/`, `blender/`, `roblox/`, `tests/test_*.py`, `tests/luau/`, `tools/*.py` | [Part 2](#part-2-motorsport-garage-lobby) |

`default.project.json` builds both into one place. Binary rules differ: the game's `.rbxm` models are
committed, and the garage's exports are not.

## Git Auto-Commit & Sync Protocol

Mandatory for every Claude Code session, on the PC, on the web and on mobile. The owner switches between
them, so work that is not on GitHub is missing from the other device. This is the owner's standing
approval to commit and push to the current branch.

1. **Start:** run `git fetch origin` and `git status`. If the branch is behind and has no local changes,
   run `git pull --ff-only`.
2. **Finish:** after completing a task or changing any file:
   1. Run the checks for the part you changed. Game: `lune run scripts/check`, plus the pipeline
      `selftest` after changing `tools` or `art`. Garage: the commands in its golden rule 3. If a tool
      is not available in the session, say which check did not run.
   2. Read `git status`, then stage all intended changes with `git add -A`.
   3. Commit with a message that says what changed and why.
   4. Push at once: `git push -u origin HEAD`.
3. Never end a turn with uncommitted changes or unpushed commits. If a check fails and cannot be fixed
   in the turn, push to a topic branch, not `main`, and say what fails.
4. End the final summary with the exact **branch name** and **commit hash**.
5. If a push is rejected, fetch and merge. Never force-push, and never discard someone else's changes.
6. Never commit secrets. `.gitignore` covers `.env` files and keys.
7. Only one agent edits a checkout at a time. `git add -A` takes every change in the folder, including
   another agent's unfinished work, so parallel work needs its own worktree and branch.

On the PC, a `Stop` hook in `.claude/settings.json` runs `scripts/auto_commit_push.sh` as a safety net. It
saves what a session forgot, but it does not run the checks, so do not rely on it.

## Rojo and Roblox Studio MCP

On the owner's PC, two connections reach Studio. Use both. Steps, examples and troubleshooting:
`docs/DEVELOPMENT_WORKFLOW.md`.

- **Rojo** carries files into Studio, one way. The repository is the source of truth for everything in the
  game: code, configuration, models and the world. Nothing in it is authored only in Studio.
- **Roblox Studio MCP** lets Claude look at and play the open place: DataModel, scripts, properties, console,
  screenshots, input, temporary Luau. It comes from Roblox's official `roblox-studio` plugin, and its tools
  start with `mcp__plugin_roblox-studio_windows__`. Never register a second Studio MCP server, and never
  install a third-party one. Cloud sessions do not have it.

| Place in Studio | Owner | Permanent changes go in |
| --- | --- | --- |
| `ReplicatedStorage.Shared`, `ServerScriptService.Server`, `StarterPlayerScripts.Client` | Rojo | `src/` |
| `ReplicatedStorage.Garage`, `ServerScriptService.GarageServer` | Rojo | `roblox/src/`, or `garage_kit/` if generated |
| `ReplicatedStorage.PartModels`, `ServerStorage.Assets.Vehicles` | Rojo | `art/`, then `build-models` |
| `Workspace.Garage`, `Workspace.TestTrack` | Rojo | `garage_kit/` or `scripts/blockouts`, then `build-blockouts` |
| Properties of `Workspace` and `Lighting` in `default.project.json` | Rojo | `default.project.json` |
| Anything else, for example a new model directly in `Workspace` | Studio, until saved | `scripts/save-from-studio`, then map it |

1. Never edit a script with MCP (`multi_edit`, or setting `Source`). Edit the file and let Rojo sync it.
2. Rojo overwrites its scripts, and deletes anything added inside its folders. After the first connection it
   does this **without asking**. Put Studio work outside those folders.
3. Work outside them survives a sync, but the next `build-place` drops it. Keep it with
   `lune run scripts/save-from-studio`, or tell the owner it is temporary.
4. Luau run through MCP is for diagnosis. Remove what it made. Code worth keeping goes in `src/`.
5. Before changing anything, call `list_roblox_studios` and check that the place and the `rojo serve` folder
   are the checkout you are editing. Pass that `studio_id` in every call.
6. Free to use: reading, searching, console, screenshots, playtests, input, `execute_luau` for diagnosis, and
   `save_place` on `build/place.rbxl`. Ask the owner first for anything that uses their Roblox account or
   sends data out: `generate_*`, `insert_asset`, `upload_image`, `open_cloud_invoke`, `create_skill`,
   `edit_skill`, `submit_feedback`, `request_permission_change`. Never publish the game.
7. Check inserted models for scripts before keeping them.

To check a change: edit the file, read it back with `script_read`, `start_stop_play`, `get_console_output`,
`screen_capture`, stop, fix and repeat. Then run `lune run scripts/check`, and the matching `studio-test`,
which stays the record of what was tested.

---

# Part 1: Automotive Showdown


Roblox game in Luau, synced with Rojo. Server-authoritative. Targets PC, mobile and console
with 10-12 players per match.

## Commands

- `lune run scripts/check`: format, lint, build, type check and tests. Run before every commit.
- `stylua src tests scripts`: fix formatting.
- `lune run scripts/build-place`: build the whole game into `build/place.rbxl` and check that the lobby
  meets the track and every car fits. How to playtest it: `docs/PLAYTEST_GUIDE.md`.
- `lune run scripts/build-blockouts`: regenerate `world/`. Run it after changing `scripts/blockouts`,
  the garage manifests or `GarageBlockout`: the game's lobby is baked from them.
- `lune run scripts/build-models`: rebuild car and part models from `art/`. Changing a mesh also needs
  Blender and an upload to the user's Roblox account, so ask first. See "Making models" in
  `docs/VEHICLE_ARCHITECTURE.md`.
- `npm --prefix tools/vehicle-workshop run verify`: check the Three.js vehicle workshop's procedural car after
  changing `tools/vehicle-workshop`. `npm --prefix tools/vehicle-workshop run dev` opens it on port 5178.
  It is a design tool, outside the game and Rojo. See its README.
- `py tools/asset_pipeline/vehicle_pipeline.py selftest`: check the vehicle asset pipeline. Run it after
  changing `tools` or `art`. Commands and states: `docs/ASSET_PIPELINE.md`.
- `py tools/asset_pipeline/garage_pipeline.py build|texture|validate|preview`: detailed garage models and their
  Painter textures, from `art/garage`. After changing them, run `build` and `pytest tests/test_garage_assets.py`.
  Guides: `docs/BLENDER_WORKFLOW.md`, `docs/SUBSTANCE_WORKFLOW.md`, `docs/PERFORMANCE_STANDARDS.md`.
- `lune run scripts/health-check`: everything `check` does, plus secrets, remotes, the built place and
  the garage. Run it before a pull request.
- `lune run scripts/studio-test [garage|track|toolkit|lobby|multiplayer|switches|<vehicle id>|<test id>]`:
  plays the game in Roblox Studio and writes `build/studio-test/report.md`. Run the matching part after
  changing driving, cars, the garage, the lobby or remotes. It opens Studio on the owner's PC, so it does not work
  in cloud sessions, and `track` takes several minutes for each car.
- `lune run scripts/save-from-studio <path> <file.rbxm>`: keep a model made in Studio.
- `rojo serve`: live sync to Studio. Edits to `Lighting` in `default.project.json` do not sync
  live; rebuild and reopen the place.

If the tools are not found, add `~/.rokit/bin` to PATH.

## Before a major task

Read the relevant document in `docs/`, then the existing code it touches. Current
state: `docs/PROJECT_STATUS.md`. Plan: `docs/DEVELOPMENT_ROADMAP.md`. Decisions and their reasons:
`docs/TECHNICAL_ARCHITECTURE.md`.

## Rules

- The server decides currency, inventory, ownership, budgets, votes, match state, results,
  rewards, purchases and saved data. A client only ever sends a request.
- Every remote is declared in `src/shared/Network/RemoteDefinitions.luau` and bound through
  `RemoteRegistry`. Handlers treat arguments as `unknown` and validate them. Update
  `docs/NETWORKING_SECURITY.md` and `PROTOCOL_VERSION` when a remote changes.
- Tuning values live in `src/shared/Config`, never inline. New rules about configuration go in
  `ConfigValidator` with a test.
- Vehicle, part and theme ids are permanent once released because save data uses them.
- Saved or networked data uses plain strings, numbers and tables. No Color3, CFrame or enums.
- Create a module only when something uses it. Do not add placeholder services.
- No real manufacturer names, logos or recognisable body designs. Reference images often show them:
  see `docs/ART_DIRECTION.md`.
- Developer commands go in `src/server/DevTools/DevCommands.luau` and act only on the caller, their own
  car or the shared world. Permission is checked only by `DevPermissions`, on the server. Never send
  player input to code that runs it, and never put a secret or webhook address in the repository. See
  `docs/DEVELOPER_TOOLKIT.md`.
- Test code stays in `tests/`. It must never be in the built game.
- Monetization is never allowed to affect competition results.

## Code conventions

- Strict mode comes from `.luaurc`, so files do not need `--!strict`.
- Use string requires within one container (`require("../Types")`) so Lune can test the module.
  Use instance requires across containers (`require(ReplicatedStorage.Shared.Types)`).
- Keep rules and calculations in modules that use no Roblox services, so Lune can test them.
- Luau does not report a field missing from an entry in a `{ [string]: T }` table. Check
  required fields in `ConfigValidator`.
- In catalogue types, prefer a required list where empty means "no restriction" over an
  optional list. Literal types do not infer through an optional list.

## Approval needed first

Changes to the core loop, game modes, save data structure, monetization approach or major
frameworks; new external dependencies; removing features; destructive Git operations.

## Reporting

Say what was verified and how. Passing checks do not prove behaviour in Studio, so list what
still needs a Studio playtest. A Studio test that did not run is `NOT TESTED`, never passed. After a major task, update the affected docs and
`docs/CHANGELOG.md`, and keep `docs/PROJECT_STATUS.md` current.

---

# Part 2: Motorsport Garage Lobby

Semi-realistic Roblox motorsport **garage lobby** that connects to the owner's existing
main track. Geometry is generated by modular Blender Python (`bpy`) scripts, exported as
`.glb`, and imported into Roblox Studio. The same layout also drives a Luau manifest so
the blockout can be rebuilt from Parts and aligned to the track inside Studio.

The owner often drives sessions **from a phone** (Claude Code on the web). Keep every
change small, staged, validated, and documented here so the next session needs no guessing.

---

## Golden rules for every session

1. **Build in stages.** Never write one monolithic "whole map" script. Current stage +
   checklist: see [Stage checklist](#stage-checklist) and `docs/STAGES.md`.
2. **One source of truth.** Dimensions live in `garage_kit/layout.py` (Stage 1) and the
   stage modules in `garage_kit/stages/`. Nothing else hard-codes coordinates.
3. **After any layout/stage change, run all of:**
   ```bash
   python tools/validate.py                 # must print OK
   python tools/export_roblox_layout.py     # regenerates GarageLayout/Detail/Props/MeshMap.luau
   python tools/plan_svg.py                 # regenerates docs/plans/stage*_plan.svg
   python -m pytest                          # includes a "Luau manifest is up to date" test
   ```
   and, when bpy is available, a Blender build (below). Commit the regenerated `.luau` + `.svg`.
4. **Never commit binaries** except small preview JPGs in `docs/previews/` (< 200 KB each)
   and the reference images in `docs/reference/`. `.glb/.fbx/.blend/.rbxl` are gitignored;
   CI uploads exports as a workflow artifact instead.
5. **Respect Roblox limits** (checked by the validator): ≤ 20k tris per mesh, ≤ 2048 studs
   per part axis, stage tri budgets in `config.STAGE_TRI_BUDGET`.
6. **No overlapping solids.** The validator rejects any positive-volume overlap (prevents
   z-fighting). Walls auto-join at corners/T-junctions (`garage_kit/walls.py`).
7. Update the **Stage checklist** below and `docs/STAGES.md` when a stage step lands.

---

## Repo map

```
CLAUDE.md                     this file (read first)
README.md                     short human overview + previews
default.project.json          Rojo project: roblox/src/shared -> ReplicatedStorage.Garage,
                              roblox/src/server -> ServerScriptService.GarageServer,
                              Lighting.Technology = Future
pyproject.toml                pytest config; optional deps (pytest, bpy)
blender/build.py              ENTRY POINT: plan -> validate -> Blender objects -> export/render
garage_kit/                   Python package (pure core + Blender backend)
  config.py                   units, grid, Roblox limits, materials, lane colours, collections
  layout.py                   STAGE 1 LAYOUT DATA (rooms, walls, openings, track link) <- edit here
  plan.py                     backend-neutral dataclasses: Room, WallSpec, Opening, Box, Marker,
                              Assembly (one mesh = convex prisms + one material), Plan
  geom.py                     Prism primitive (convex profile extruded along an axis), 2D clipping,
                              exact overlap test (separating axis theorem)
  kit.py                      reusable Stage 2+ builders: glazing grid, railing, filleted floor
                              lanes, arrows, hazard stripes, hex-ring layouts
  propkit.py                  Stage 3+ prop builder `PB` (pieces = one material/mesh each),
                              n-gon cylinders/rings, shelving, wall boards, casters, wheels
  roblox_parts.py             Prism -> Roblox Part / 2 WedgeParts (exact) or best-fit Part (approx)
  walls.py                    wall join resolution, opening cell-grid, quads + box decomposition
  validate.py                 overlap (sweep + SAT) / openings / columns / grid / budget checks
  stages/__init__.py          stage registry, build_plan(n) = cumulative stages 1..n
  stages/stage1_shell.py      Stage 1: floors, walls, columns, truss lines, track link, markers
  stages/stage2_structure.py  Stage 2 entry: calls the s2_* modules below in order
  stages/s2_site.py           read-only view of the Stage 1 plan (openings, columns, truss lines)
  stages/s2_roof.py           lobby gable roof + skylights, open-web trusses, purlins, wing roofs
  stages/s2_lights.py         hex LED clusters, slot lights, wing linear/hex fixtures
  stages/s2_glazing.py        mullion frames + glass in window/storefront/entry; paint booth shell
  stages/s2_doors.py          roll-up guides, coil housings, slatted curtains (open/rest/closed)
  stages/s2_mezzanine.py      mezzanine deck, catwalk, stair, railings + observation glass
  stages/s2_floor.py          colour lanes to each wing, hazard stripes, slot outlines, arrows
  stages/stage3_bays.py       Stage 3 entry: Site3(prev) then the s3_* modules below in order
  stages/s3_site.py           placement engine: CLR_* clearance zones, solid index, fill_wall /
                              place_near / place_in_line (no coordinates typed anywhere)
  stages/s3_common.py         shared props: workbench, tool chest, air/diag carts, parts shelf
  stages/s3_lobby.py          two-post + scissor lifts on SLOT_*, gap carts, concierge island
  stages/s3_paint.py          paint booth fit-out on RES_PaintBooth, gun rack, wrap/swatch/light walls
  stages/s3_wheels.py         wheel/tyre racks, brake boards, changer + balancer, alignment rack
  stages/s3_engine.py         engine pallets/stand, coilover + steering boards, seats, benches
  stages/s3_aero.py           aero pallet shelving (2 stock mixes), fender boards, bumper stand
  stages/s3_exhaust.py        dyno bay + console + fan + extraction, exhaust/turbo pegboards
  stages/s3_south.py          parts shop, welcome desk + info kiosk, lounge & cafe
  stages/stage4_polish.py     Stage 4 entry: Site4(prev), stations -> cars -> signs -> prompts -> proxies
  stages/s4_site.py           Site4(Site3): exact SAT index of earlier solids, place_fine /
                              place_near_fine / settle (lowest free z), box_free, add_assembly
  stages/s4_stations.py       window-tint station, roll-cage display + jig, dyno safety fence
  stages/s4_cars.py           hero car PropDefs (4 styles), placement on lifts / rack / dyno,
                              ANC_CarSpawn_* pads (+ MRK_ brackets, floor labels), car_envelope
  stages/s4_signs.py          sign boards (frame/face/Neon glow/arrows) + SignSpec text: wing,
                              door, section, zone, facade signs, hanging arrow boards
  stages/s4_prompts.py        ProximityPrompt text (prompt / prompt_object) per prop def;
                              Stage 3 props tagged via Plan.prop_updates
  stages/s4_collision.py      COL_* proxies: merged boxes + ramp wedges per complex prop def
  blender_backend/            bpy only: scene, materials, meshes (UVs), realize, export, render
tools/
  validate.py                 print plan summary + validation (no Blender)
  export_roblox_layout.py     plan -> roblox/src/shared/GarageLayout.luau  (--check for CI)
  plan_svg.py                 plan -> docs/plans/stageN_plan.svg for every stage (view on GitHub)
scripts/setup_cloud_env.sh    bootstrap headless bpy + pytest + Luau CLI in a fresh cloud container
roblox/src/shared/
  GarageLayout.luau           GENERATED manifest (do not hand-edit)
  GarageDetail.luau           GENERATED Stage 2+ assemblies as Part/WedgePart lists
  GarageProps.luau            GENERATED Stage 3+ prop defs (local-frame Part lists per piece)
                              + Stage 4 collision proxies (Props.collision)
  GarageMeshMap.luau          GENERATED object name -> material slot + CollisionFidelity
                              (Roblox's importer drops glTF extras)
  GarageBlockout.luau         builds the blockout from Parts in Studio (+ detail, roof toggle,
                              props = "proxy" | "detail" | "none", clearances = true)
  GarageDoors.luau            open / close the roll-up door curtains (blockout or imported mesh)
  GarageAlign.luau            aligns a garage model to the track (TrackLink anchor)
  GarageSetup.luau            Stage 4: imported .glb -> materials, Glass 0.65, Neon, CanCollide,
                              CollisionFidelity (Edit mode), COL_ proxies, MaterialVariants,
                              prop attributes
  GarageSigns.luau            Stage 4: SurfaceGui sign text from Layout.signs
  GaragePrompts.luau          Stage 4: ProximityPrompts + server dispatch / GarageAction remote
  GarageInstall.luau          swaps the game place's Part lobby for an imported .glb (one command)
  GarageLighting.luau         Stage 4: Lighting preset + SurfaceLights on Layout.lights
  GarageVehicles.luau         Stage 4: spawn pads, placeCar, hero car show/hide, exit route
roblox/src/server/
  GarageRuntime.server.luau   server Script: finds the garage, runs setup/signs/prompts/lighting
tests/test_stage1.py          pure-Python tests (joins, watertight walls, validator, manifests)
tests/test_stage2.py          Stage 2 coverage, overlaps, tri caps, SAT + Roblox part exactness
tests/test_stage3.py          Stage 3 coverage per area, clearances, lifts on slots, instancing,
                              Roblox yaw convention, Luau/SVG up to date
tests/test_stage4.py          Stage 4 signs, hero cars + pads, stations/fence, proxies, prompts,
                              exporters, earlier stages untouched
tests/test_luau_runtime.py    luau-compile every .luau + run roblox/src against tests/luau/
                              mock_roblox.luau (skipped without the luau CLI)
docs/STAGES.md                detailed roadmap + per-stage checklists
docs/ROBLOX_IMPORT.md         importing the .glb, aligning to the track, Studio test checklist
docs/plans/                   generated SVG floor plans
docs/previews/                small Cycles preview renders (jpg)
docs/reference/               the owner's visual reference images (01..04)
.github/workflows/garage-build.yml   CI: validate + tests + headless bpy build -> exports artifact
```

---

## Commands

### Pure Python (any machine, no Blender)
```bash
python tools/validate.py
python tools/export_roblox_layout.py
python tools/plan_svg.py
python -m pytest            # pip install pytest
```

### Blender build
```bash
# Installed Blender (4.2 LTS or newer), from the repo root:
blender --background --factory-startup --python blender/build.py -- --stage 1 --export glb,blend --render iso,top

# Or the bpy pip wheel (Python version must match: bpy 5.3.x <-> Python 3.13):
python3.13 -m venv .venv && .venv/bin/pip install bpy==5.3.1 pytest
.venv/bin/python blender/build.py --stage 1 --export glb,fbx,blend --split --render iso,top

# Blender GUI: Scripting tab -> Open blender/build.py -> Run Script
#   (rebuilds only the "GarageKit" collection; exports .glb to exports/stage1/)
```
Flags: `--stage N`, `--export glb,fbx,blend|none`, `--split` (one glb per collection),
`--out DIR`, `--scale F`, `--render iso,top,cutaway,interior` (→ `docs/previews/stageN_<view>.jpg`;
top/cutaway hide the roof),
`--samples N`, `--skip-validate`.

Outputs: `exports/stage1/garage_stage1.glb` (+ `.fbx`, `.blend`, `split/*.glb`). The
"Draco/MeshOptimizer is not available" lines from the pip wheel are harmless.

### Cloud (mobile) sessions
The container starts clean. Bootstrap headless Blender once per container:
```bash
scripts/setup_cloud_env.sh          # idempotent: venv /tmp/bv, bpy 5.3.1 + pytest (~520 MB, ~1 min) + luau CLI
/tmp/bv/bin/python blender/build.py --stage 4 --export glb,fbx,blend --split --render iso,top,cutaway,interior
```
(`GK_VENV` / `GK_BPY_VERSION` override the venv path / wheel version; `GK_LUAU=0` skips Luau.)
The Stage 4 build takes ~10 s; each preview render ~20–60 s on CPU; `pytest` ~25 s. To *view*
results from a phone: open `docs/plans/stage4_plan.svg` and `docs/previews/*.jpg` on GitHub,
or download the `garage-exports` artifact from the Actions run.

---

## Units & axes

| | Blender (authoring) | Roblox |
|---|---|---|
| Unit | **1 BU = 1 stud** | stud (≈ 0.28 m) |
| Up | +Z | +Y |
| North / toward track | +Y | **−Z** (Roblox "forward") |
| East | +X | +X |

Conversion: Blender `(x, y, z)` → Roblox `(x, z, −y)` (`config.to_roblox`). glTF export
does this automatically (`export_yup=True`). Real-world feel: R15 avatar ≈ 5 studs,
car ≈ 6.5 × 5 × 16 studs, door 8 × 10, bay door 28 × 20.

**World origin** (0,0,0) = centre of the Main Garage Lobby at finished floor level (top of
slabs = Z 0). The exported `ROOT_Pivot` nub (0.5 stud cube buried in the lobby slab,
centre Z −0.5) lets Roblox recover that origin after import (`GarageAlign.setPivotFromRoot`).

Grids: footprint `GRID = 4`, openings/heights `FINE_GRID = 2`, lobby column bay `24`,
UV density `UV_TILE = 8` studs per UV unit (world-space box mapping).

---

## Stage 1 layout (studs, Blender coords; see docs/plans/stage1_plan.svg)

| Room id | Name | Rect x0,y0 → x1,y1 | Eaves h | Floor |
|---|---|---|---|---|
| Lobby | Main Garage Lobby | −72,−96 → 72,96 | 44 | M_Concrete_Polished |
| Paint | Paint, Wraps, Lights & Window Tint | −144,−24 → −72,96 | 28 | M_Concrete_Epoxy |
| Wheels | Wheels, Tires & Brakes | −144,−136 → −72,−24 | 28 | M_Concrete_Epoxy |
| Engine | Suspension, Engine & Interiors | 72,24 → 144,96 | 28 | M_Concrete_Epoxy |
| Aero | Aero, Bumpers, Spoilers & Body Kits | 72,−48 → 144,24 | 28 | M_Concrete_Epoxy |
| Exhaust | Exhaust, Induction & Dyno | 72,−136 → 144,−48 | 28 | M_Concrete_Epoxy |
| PartsShop | Parts Shop | −72,−136 → −24,−96 | 24 | M_Concrete_Tile |
| Concourse | Entry Concourse | −24,−136 → 24,−96 | 24 | M_Concrete_Tile |
| Lounge | Lounge & Cafe | 24,−136 → 72,−96 | 24 | M_Concrete_Tile |
| TrackApron | Track Transition / Bay Exit | −72,96 → 72,144 | — | M_Asphalt |

- Footprint ≈ 290 × 281 studs (incl. apron), lobby 44 high.
- Lobby north wall: 3 × track-exit roll-up openings (28 × 20) at x = −48, 0, 48.
- Each wing opens to the lobby with a showroom roll-up (20 × 16), a walk door (8 × 10)
  and viewing windows (16 × 8, sill 4); openings sit between the 24-stud column bays.
- **Track link:** apron to y = 144; gate posts + gantry with **96-stud clear width**
  (`layout.TRACK_LINK_WIDTH`, set it to your road width) and 24 clear height; amber
  `TRK_ThresholdLine` at y = 143; `ANC_TrackLink` anchor at (0, 144, 0) facing +Y.
- Reserved: `RES_Mezzanine` (deck +18) along the lobby's south wall; 14 car display
  `SLOT_Lobby_*` markers (24 × 16) along both sides; central drive aisle to the middle exit.

Wall join rule (automatic): at an L-corner the taller wall wins (tie → east-west wall)
and extends by half the other's thickness; the other trims to its face. A wall ending
inside another (T) stops at that wall's face if the other is at least as tall.

---

## Naming conventions

Object names: `PREFIX_Area_Detail[_NN]` (PascalCase parts, 2-digit counters).

| Prefix | Meaning | Exported mesh? |
|---|---|---|
| `FLR_` | floor slab per room (origin = top-centre, Z 0) | yes |
| `WAL_` | wall with openings cut (origin = bottom-centre on centreline) | yes |
| `WAL_<id>_Pnn` | wall split into box pieces (Roblox Part blockout only) | Luau only |
| `COL_` | structural column (origin = base-centre) | yes |
| `TRS_` | truss / bearing line (Stage 1 placeholders are replaced by Stage 2 trusses + purlins) | yes |
| `TRK_` | track-link geometry (apron gate, gantry, threshold & guide lines) | yes |
| `ROOT_Pivot` | origin nub for alignment | yes (hide in Roblox) |
| `ANC_` | anchor empties (TrackLink, PlayerSpawn, LobbyCenter) | no (Luau manifest) |
| `OPN_<wall>_<kind>_NN` | opening marker (bottom-centre, forward = wall normal) | no (Luau manifest) |
| `ZONE_<room>` | room volume marker | no |
| `SLOT_` | car display slot marker | no (Luau manifest) |
| `RES_` | space reserved for a later stage | no (Luau manifest) |
| `ROF_` | roof deck, skylights, gable infill, wing roofs (Stage 2, group `S2_Roof`) | yes |
| `LGT_` | light fixture: `_Frame` (dark housing) + `_Diffuser` (`M_Light_Emissive`, Neon) | yes |
| `GLZ_<opening tag>` | glazing: `_Frame` mullions + `_Glass` panes | yes |
| `BTH_` | paint booth glass shell (Stage 3 fills it; `RES_PaintBooth`) | yes |
| `DOR_<opening tag>` | roll-up door `_Frame` (guides + coil housing) and `_Curtain` (slats) | yes |
| `MEZ_` / `CAT_` / `STR_` | mezzanine, catwalk, stair (decks, structure, railings, glass) | yes |
| `LNE_<Room>` | colour floor lane from the concourse to that wing (+ arrow head) | yes |
| `MRK_` | floor paint: hazard stripes, slot outlines, aisle arrows | yes |
| `PRP_<Room>_<Def>_NN` | Stage 3 prop instance: Empty (location + yaw) parenting `PRP_..._<Piece>` objects | yes |
| `PM_<Def>_<Piece>` | shared prop mesh datablock (every instance links it; stored once in .glb) | mesh data |
| `CLR_<what>` | clearance zone props must keep free up to head height (doors, `Path_`, `Drive_`, `Walkway_`, `Spawn`, `PaintBooth_*`, `MezzStair`) | no (Luau manifest) |
| `SGN_<Area>_<Detail>` | Stage 4 sign: `_Frame` (dark steel), `_Face` (text panel, `gk_text`), `_Glow` (Neon LED edge), `_Arrow` (Neon arrow plates); text = `Layout.signs` SurfaceGui | yes |
| `COL_<Room>_<Def>_NN` | Stage 4 collision proxy, child of the `PRP_` Empty, linking `PM_<Def>_COL` (`gk_kind = collision_proxy`). Not to be confused with Stage 1 columns `COL_Lobby_W/E_NN` (kind `column`) | yes (invisible in Roblox) |
| `ANC_CarSpawn_<Room>_<Side>_NN` | Stage 4 player car spawn pad (deck height, forward = nose → aisle; `gk_slot`) | no (Luau `carSpawns`) |
| `MRK_CarSpawn_*` | teal spawn-pad corner brackets (floor paint) | yes |
| `TXT_*` | Blender-only sign text preview (FONT, `S4_SignTextPreview`) | **never** |

Opening tag = `<wall>_<KindCamel>_NN`, e.g. `Lobby_N_TrackExit_02` for marker
`OPN_Lobby_N_track_exit_02`.

Collections (Blender) / Folders (Roblox): `S1_Root`, `S1_Floors`, `S1_Walls`,
`S1_Structure`, `S1_TrackLink`, `S1_Markers` (empties, never exported). Stage 2:
`S2_Roof`, `S2_Structure`, `S2_Lights`, `S2_Glazing`, `S2_Doors`, `S2_DoorCurtains`,
`S2_Mezzanine`, `S2_FloorMarkings`, `S2_Markers` (`config.GROUPS_S2`). Stage 3: `S3_Lobby`,
`S3_Paint`, `S3_Wheels`, `S3_Engine`, `S3_Aero`, `S3_Exhaust`, `S3_Concourse` (parts shop,
concourse, lounge), `S3_Markers` (`config.GROUPS_S3`). Stage 4: `S4_Signage`,
`S4_FloorMarkings`, `S4_Paint`, `S4_Engine`, `S4_Exhaust`, `S4_HeroCars`, `S4_Markers`,
`S4_SignTextPreview` (`config.GROUPS_S4`; the text group is in `PREVIEW_ONLY_GROUPS` and never
exported). Collision proxies live in their prop's group, under the prop's Empty.
All live under the `GarageKit` root collection.

Custom properties on every object (exported as glTF extras): `gk_stage`, `gk_kind`,
`gk_material`, `gk_collision` (`Box` | `Hull` | `Precise` | `None` → Roblox
CollisionFidelity Box / Hull / PreciseConvexDecomposition / CanCollide off). Stage 2 objects
add their assembly props (e.g. door curtains: `gk_rest_bottom`, `gk_closed_bottom`,
`gk_open_bottom`; lanes: `gk_room`, `gk_door`). Stage 3 prop Empties carry `gk_prop`,
`gk_prop_kind`, `gk_room`, `gk_yaw` (+ `gk_prompt`, `gk_slot`, `gk_door`, `gk_reserve`);
their piece objects carry `gk_material`, `gk_collision` (per piece), `gk_prop`, `gk_piece`.
Stage 4 adds `gk_prompt_object`, `gk_host`, `gk_hero` on prop Empties and `gk_has_proxy` when a
`COL_` child exists. Roblox's importer drops extras, so Studio code reads the generated
`GarageMeshMap.luau` / `GarageLayout.props` by object name instead (`GarageSetup.apply`).

Materials: `M_<Surface>_<Variant>` — defined once in `config.MATERIALS` with the Roblox
`Enum.Material`, sRGB colour, roughness/metallic and plan colour (+ `transparency` for
glass, `emission` for Neon diffusers). Keep names stable: Roblox
MaterialVariants / SurfaceAppearances will be matched by these names in Stage 4.

Opening kinds: `track_exit`, `bay_door`, `showroom`, `walk_door`, `entry`, `window`,
`storefront`. Lane colours (Stage 2 floor lines): Wheels blue, Paint yellow, Engine purple,
Aero green, Exhaust red, Concourse white, TrackLink amber (`config.LANE_COLORS`).

---

## Modelling conventions (Roblox-friendly)

- Transforms applied: rotation 0, scale 1; object location == its origin; origins snapped.
- Flat-shaded, quads/tris only, no n-gons with holes; walls are a watertight cell grid
  (no T-vertices); faces that can never be seen (slab bottoms, wall bottoms on the floor)
  are not built.
- UVs: one `UVMap`, world-space box projection at 8 studs/UV → seamless tiling across pieces.
- Stage 2+ detail = `Assembly` of convex `Prism`s (no curves: lanes are filleted polylines,
  hex rings are mitred segments). Floor paint sits 0–0.05 above the slab (never coplanar),
  glass panes sit inside their frames/openings with no shared faces; the validator's SAT
  check covers every prism against every other solid.
- One material slot per object (frames and diffusers / glass are separate objects). Keep per-mesh tris well under 20k; split big
  props into modules that snap to the 4-stud grid.
- Collision intent via `gk_collision`; in Studio set `CollisionFidelity = Box` for walls,
  floors, columns (Stage 4 adds dedicated simplified collision meshes).

---

## Stage checklist

- [x] **Stage 1 — Shell & Layout** (this commit): repo + docs, layout data, wall join +
      opening system, floors, walls, lobby column grid + truss bearing lines, entry
      concourse, track link (apron, gate, gantry, threshold), ROOT_Pivot, markers,
      validator, tests, Luau manifest + Part blockout + track alignment, SVG plan,
      preview renders, CI build. **Owner TODO:** import into Studio, align to the track,
      walk it, and report sizes that feel wrong (see docs/ROBLOX_IMPORT.md checklist).
- [x] **Stage 2 — Structure & circulation:** lobby gable roof (ridge 54) + 2 skylight
      strips + wing flat roofs; 9 open-web Pratt trusses on the old `TRS_` lines + purlins;
      hex LED clusters (flower/trio) down the lobby + slot strip lights + wing linear/hex
      fixtures (Neon diffusers); mullioned glazing in all window/storefront/entry openings +
      paint booth glass shell; roll-up guides, coil housings and slatted curtains on 3 track
      exits, 5 showrooms, 2 bay doors; mezzanine deck +18 with observation glass, east
      catwalk, stair, railings + toe boards; colour lanes concourse → each wing, hazard
      stripes, slot outlines, aisle arrows. Prism geometry core + SAT overlap check,
      GarageDetail.luau Part blockout, GarageDoors.luau, cutaway/interior previews,
      `scripts/setup_cloud_env.sh`. ~24k tris total, largest mesh ~1.8k.
      **Owner TODO:** import `garage_stage2.glb` (or the Part blockout), walk it and check
      the Stage 2 list in docs/ROBLOX_IMPORT.md.
- [x] **Stage 3 — Bay architecture & props:** 173 props from 49 instanced defs (263
      shared meshes, ~15k unique / ~73k rendered prop tris, largest mesh ~1.2k): lifts on
      all 14 slots + gap carts + concierge island; paint booth fit-out, wrap/swatch/light
      walls; wheel/tyre racks, brake boards, changer/balancer, alignment rack at the bay
      door; engine pallets/stand, coilover/steering/seat displays, benches; aero pallet
      shelving + fender boards + bumper stand; dyno bay at the East bay door + console, fan,
      extraction, exhaust/turbo boards; parts shop, welcome desk + kiosk, lounge & cafe.
      `CLR_*` clearance zones + validator clearance/lane check, GarageProps.luau, proxy /
      detail props in GarageBlockout. **Owner TODO:** walk it with the Stage 3 checklist in
      docs/ROBLOX_IMPORT.md (lifts, dyno, alignment rack, doorways) and report sizes.
- [x] **Stage 4 — Signage, hero cars, deferred props, collision & Studio wiring:** 75 SurfaceGui
      sign texts on framed boards with Neon edges (wing / showroom / walk-door / wing title /
      30 section / zone / track-exit / facade) + 8 double-sided hanging arrow boards on the
      lobby trusses (bottom +26); 6 hero cars (widebody coupe, GT track car, tuner sedan,
      supercar) on 4 lifts + alignment rack + dyno, 10 `ANC_CarSpawn_*` pads on the open
      slots; window-tint station, roll-cage display + jig, dyno safety fence (drive-in end
      open); 136 prompts; 40 `COL_` proxy defs (126 instances); `GarageSetup` / `GarageSigns` /
      `GaragePrompts` / `GarageLighting` / `GarageVehicles` + `GarageRuntime` server Script;
      validator Stage 4 checks; Luau runtime smoke test. ~110k rendered tris, largest mesh
      1.8k (unchanged). **Owner TODO:** follow docs/ROBLOX_IMPORT.md section 7 (import, one
      command-bar setup, save, playtest checklist) and report back.
- [ ] **Later:** LODs, small detail pass (bollards, cable trays, seams, drains), texture
      maps for the MaterialVariants, customisation UI behind the `GarageAction` remote.

Details and acceptance criteria: `docs/STAGES.md`.

## How to add the next stage (e.g. Stage 5)

Follow the Stage 3/4 pattern (`stage4_polish.py` + `s4_*.py`):
1. Create `garage_kit/stages/stage5_<name>.py` with `build(prev: Plan) -> Plan` and one
   `s5_<topic>.py` module per family. New props: `propkit.PB` → `PropDef`, placed with
   `s4_site.Site4` (exact SAT placement; re-derives every clearance zone from `prev`). Extra
   metadata on earlier props: `Plan.prop_updates`. Read placement from `prev.markers`
   (`ZONE_*`, `SLOT_*`, `OPN_*`, `RES_PaintBooth`, `RES_*`) and `prev.assemblies`
   (e.g. `LNE_*` lanes to keep aisles clear, `DOR_*` door swings) — never re-type coordinates.
   `s2_site.Site(prev)` already gives openings, inner room rects, columns.
2. Fixed architecture = `Assembly`s of `Prism`s (`garage_kit/geom.py`, helpers in `kit.py`);
   repeated/movable things = `PropDef`s (`propkit.PB`, one piece per material, parts must
   only touch, never overlap) placed with `Site3.place / fill_wall / place_near` so they
   stay out of `CLR_*` zones and lane corridors (the validator re-checks both). `S5_*`
   groups; add materials to `config.MATERIALS`. Replace earlier objects with
   `Plan.replaces` (unknown names raise).
3. New primitives need handling in `blender_backend/realize.py` AND
   `tools/export_roblox_layout.py` + `roblox_parts.py` (Assemblies already work in both).
4. Register in `garage_kit/stages/__init__.py` (`STAGES[5] = ...`), add a stage budget.
5. Add `tests/test_stage5.py`, run the full command list from rule 3, render
   `--stage 5 --render iso,top,cutaway,interior`, update this checklist + `docs/STAGES.md`,
   CI (`--stage 5` build + validate). Tests that compare generated Luau files must use
   `build_plan(LATEST)` (the manifests are always generated at the latest stage).
6. Roblox modules: keep them working on BOTH the Part blockout and the imported .glb (look
   things up by name, positions from `GarageLayout`), and extend `tests/luau/smoke.luau`.

## Things to verify in Studio (not provable from code)

- Importer scale: the Stage 1 model must measure ≈ 290 wide × 45 tall × 281 deep studs
  (Stages 2–4 with roof: ≈ 290 × 56 × 281).
- The importer keeps node names (`GarageSetup.apply` reports `unmatched` parts if not) and
  `CollisionFidelity` only changes in Edit mode (command bar), not at run time.
- Sign text orientation / size, prompt heights and fixture light brightness look right
  (Luau tests check the maths against a mock, not the renderer).
  If not, fix the importer's unit setting or rebuild with `--scale`.
- `ROOT_Pivot` → `setPivotFromRoot` → `alignToTrack` puts the gate on the `GarageLink`
  part. Blockout Parts and imported meshes should coincide when both use the same origin.
