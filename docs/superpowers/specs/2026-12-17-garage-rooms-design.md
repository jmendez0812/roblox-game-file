# Garage visual upgrade: the other rooms, starting with the Engine wing

Status: **approved by the owner on 2026-12-17** ("Sounds right, start with the Engine wing"). It continues
the [Aero benchmark](2026-12-16-garage-visual-upgrade-design.md) after its Review 2, and keeps every rule
of that design: layout, driving, prompts, collision and navigation stay as they are; Parts stay the
fallback; nothing is uploaded before the owner approves the renders; uploads are the owner's.

## Intent

The Aero wing now looks like the reference, and it is about a tenth of the garage. The owner wants the
whole garage to read as one place, with Aero as the standard, without slowing the game on phones.

- **Goals:** the four other wings (Paint, Wheels, Engine, Exhaust) look like Aero; the Engine wing's props
  get detailed models; we know what each room costs in frame time before adding the next.
- **Non-goals now:** the main lobby, the three rooms by the entrance (parts shop, concourse, lounge), the
  props cars drive onto (lifts, dyno, alignment rack), the hero cars.
- **Anti-goals:** a room that plays worse than before; a model that moves a prompt or a collision shape; a
  room that cannot fall back to Parts.

## Approaches

| | How | Trade-off |
| --- | --- | --- |
| **A. Shared surfaces first, then one room at a time** (chosen) | All four wings take Aero's textures, trusses, ducts, hexagon lights and floor tape at once; then the Engine wing's props go through review and upload | Consistent garage quickly, with no uploads; the props come at the owner's pace |
| B. One room at a time, surfaces included | Each room gets everything in one go | Simple, but the garage stays mixed for months |
| C. All rooms at once | One big review and upload | One review for ~150 new models, and no frame-time check until the end |

The owner picked A.

## Design

### 1. Rooms instead of one wing

Today `aero_bay.py`, `placements.json`, `GarageSkins.luau` and `build.py` assume one room. They become a
list of rooms:

- `art/garage/rooms.py` lists each room's module. A room module (`aero_bay.py`, `engine_bay.py`, and the
  shared-surface rooms) says its room id, its prop skins, its other models, the light assemblies it
  replaces, its floor and roof tiles, the walls it faces and its inside box.
- `placements.json` becomes `{ "rooms": [ ... ] }`, one entry per room in the same shape as today's file.
- `GarageSkins.apply` applies every room in the list, and the lobby build reports per room.
- `build.py` builds, checks and renders one room at a time (`--room Engine`).

Aero's placements stay exactly as approved: the change must not move one of its models.

### 2. Shared surfaces in the four other wings

- **Textures:** the three uploaded tile sets (`AeroFloor`, `AeroWall`, `AeroCeiling`) are reused under the
  same names, so no new uploads. Floors and roofs take them by name (`FLR_<Room>`, `ROF_<Room>`); the
  walls get facings on each wing's side, as in Aero. A wall between two upgraded wings gets a facing on
  each side.
- **Ceiling:** trusses, ducts and hexagon lights, spaced from each wing's own size by one function, not by
  hand. The wing's old light bars are replaced, with the same total brightness, as in Aero.
- **Floor tape:** only where a check proves it clear of props, lanes, doors and clearance zones.
- **Not added:** tool cabinets and carts. They are props that people walk around, and belong to each
  room's own design.
- Everything is checked for overlaps against the wing's props, doors, glazing and the paint booth.

### 3. Measuring

Before and after each step, in a Studio playtest of `build/place.rbxl`, from the same camera spots in each
wing: frame time (CPU and GPU), draw calls and triangles where Studio reports them, and the number of
parts and meshes in the wing. `build-blockouts --no-skins` gives the "before". A PC in Studio is not a
phone, so the numbers are compared with each other, not with a phone target. The method and numbers go
in the plan's results.

### 4. The Engine wing's props

30 props of 9 kinds.

| Prop | Count | Model |
| --- | --- | --- |
| Workbench (8 x 3) | 6 | The Aero bench's code at a new size: one new mesh, no new texture |
| ToolChest | 4 | The Aero tool cabinet if it fits the prop's box, otherwise a new size from the same code |
| CoiloverBoard | 5 | New: pegboard with coilovers and springs |
| SteeringBoard | 5 | New: wall board with steering wheels |
| SeatDisplay | 3 | New: stand with bucket seats |
| EnginePallet | 4 | New: our own engine design on a pallet |
| EngineStand | 1 | New: engine on a rolling stand |
| RollCageDisplay | 1 | New: a roll cage on a frame |
| RollCageJig | 1 | New: a welding jig with a half-built cage |

Boards, stands and frames use the Aero trim sheet. Engines, coilovers, seats, steering wheels and cages
get baked sets where they need them. All designs are our own, with no real brands or recognisable
shapes. The steps are those of the Aero benchmark: build, validate, texture, renders, **Review 1**, the
owner's uploads, place, Studio test, **Review 2**.

Limits for the Engine wing, starting targets as for Aero: 180 or fewer prop instances drawn, 45,000 or
fewer unique triangles, 110,000 or fewer drawn, no new 1024 px set that an existing set could cover.

## Order after the Engine wing

Wheels, Exhaust (around the dyno, which is not skinned), Paint, the rooms by the entrance, the lobby last.
Each waits for the previous room's measurement.

## What is left to the builder

Spacing of the ceiling models, which props each board shows, how many texture sets the Engine wing needs
within its limits, and the camera spots for measuring.

## What the owner does

- Approves the Engine wing's renders (Review 1) before anything is uploaded.
- Uploads its textures with `tools/upload_textures.py` and imports its models in Studio, as for Aero.
- Decides after Review 2 whether the next room follows.
