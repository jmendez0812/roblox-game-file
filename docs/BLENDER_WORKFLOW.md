# Garage models in Blender

Detailed garage models are Blender Python scripts in `art/garage`. There are no `.blend` files to keep:
running the scripts makes the same models again. The plan is the
[garage visual upgrade](superpowers/specs/2026-12-16-garage-visual-upgrade-design.md).

**State:** the Aero wing's 26 models and 25 texture maps are uploaded, and the game's lobby uses them. Review 2,
in Studio, decides whether other rooms follow.

## Who decides what

`garage_kit` decides where every prop stands. A model only replaces how a prop looks, by the prop's name,
such as `AeroShelfA`. Positions, prompts, collision and walkways do not change.

| File | Holds |
| --- | --- |
| `sheet.py`, `parts.py` | The shared trim sheet, and boxes, tubes and casters mapped onto it |
| `structure.py` | Rack, fender board, stand, bench, cabinet, cart, truss, duct, hexagon light, tape |
| `body.py` | Bumpers, hoods, wings and diffuser from the game's own cars, plus new fenders and splitter |
| `sheet_model.py` | The detailed surfaces that Painter bakes into normal maps |
| `aero_bay.py` | Which models replace which prop, and the extra scenery. No Blender code |
| `build.py` | Runs inside Blender: builds, measures, exports, renders |
| `assets.json` | Generated: triangles, size and UV range of each model |

## Commands

Run from the project folder. They need Blender 5.3 and Python with Pillow.

```powershell
py tools/asset_pipeline/garage_pipeline.py build
py tools/asset_pipeline/garage_pipeline.py validate
py tools/asset_pipeline/garage_pipeline.py preview
```

- `build` makes the models and checks them.
- `validate` repeats the checks and also checks the textures.
- `preview` renders five views and a "before" view into `docs/previews/benchmark`. Add a view to render only
  that one: `bay`, `racks`, `bench`, `stand` or `ceiling`. `bay` and "before" share one camera and one total
  light power.

Models and textures go to `exports/garage`, which Git ignores.

## Adding a model

1. Write a function in `structure.py` or `body.py` and add it to the list of assets there. 1 unit is
   1 stud, up is +Z and the front faces -Y, with the origin on the floor at the center.
2. Put it in `SKINS` (it replaces a prop) or `scenery()` (it is extra) in `aero_bay.py`.
3. Run `build`. It fails if the model leaves its prop's box, blocks a walkway, has UVs outside the texture or
   breaks a [limit](PERFORMANCE_STANDARDS.md).
4. Texture it: [Painter workflow](SUBSTANCE_WORKFLOW.md).
5. Run `preview` and look at the result.

A detailed surface for baking must face -Y. Blender cannot tell the outside of an open surface, and the bake
ignores its back, which made the first floor and walls nearly black. `sheet_model._toward_viewer` fixes this.

## Uploading to Roblox

Uploads are permanent: Roblox does not let scripts delete them. Ask the owner first each time, and upload each
thing once. The two parts can be done in either order.

Run `garage_pipeline.py prepare` first. It checks everything, refuses textures painted for an older version of a
mesh, and lists the maps to upload in `art/garage/texture-ids.json`.

**Textures.** Only maps without an id are uploaded: 25 for Aero, then 8 for the Engine wing's two sets. The owner needs an Open Cloud key from the
[Creator Dashboard](https://create.roblox.com/dashboard/credentials) with only the Assets API, read and write. Run
this in your own terminal, with the number from your Roblox profile's address. It asks for the key without
showing it, and never saves it:

```powershell
py tools/upload_textures.py --garage --user-id <your user id>
```

Each id is saved as it arrives, so a run that stops can be started again. Textures that already have an id are
skipped. To replace one, empty its id first.

**Models.** `build` writes `exports/garage/new.glb` with only the meshes not yet uploaded in their current shape
(21 for the Engine wing). Import that file, never `aero.glb`, which holds every mesh and would upload them all
again.

1. `lune run scripts/read-garage-ids new` makes an empty place, `build/garage-import.rbxl`. Open it in Studio.
2. **Import** `exports/garage/new.glb`. Set **Scale Unit** to Stud, and turn **Merge Meshes** and **Upload to
   Roblox** off. The last one would also publish all the models as one combined model. The meshes still go to the
   signed-in account.
3. Save the place with Ctrl+S, then run `lune run scripts/read-garage-ids`. It writes `art/garage/mesh-ids.json`
   only if every new mesh is there once, at the right size. Meshes recorded before keep their ids.

Each import uploads every mesh in the file again, so import once. `mesh-ids.json` also records the `shape` of each
uploaded mesh. If it differs from the one in `assets.json`, the model changed after it was uploaded.

## Putting them in the game

`lune run scripts/build-blockouts` bakes the lobby, `world/GarageLobby.rbxm`, and
`scripts/blockouts/GarageSkins.luau` gives props their models there. It reads `art/garage/placements.json`,
which `garage_pipeline.py place` writes from the rooms listed in `art/garage/rooms.py` (one module per room, such as
`aero_bay.py`), the same data the renders use. Each room's models go in `Skins/<Room>`.

The Paint, Wheels, Engine and Exhaust wings share Aero's floor, wall and roof textures, trusses, ducts and
hexagon lights through `wing_shell.py`, which spaces them from each wing's rectangle in `garage_kit/layout.py`.
`solids.py` lists everything solid near a room. A ceiling model or piece of tape that would stand in any of it
(the paint booth, a door housing, the dyno extraction hood, a prop, a floor lane, or a walkway for tape) is left
out, and `wing_shell.left_out(room)` lists it. A model may rest in a wall up to its middle, as a truss bears on
it, but not pass through.

- A prop keeps its place, prompts and collision. Its visible Parts go. Where they also collide, as on the fender
  wall and the bumper stand, they stay as invisible blockers in a `SkinHitbox` model, which the garage setup does
  not touch at run time.
- A prop keeps its Parts while any of its models or maps has no id, or its `shape` in `mesh-ids.json` differs
  from `assets.json`: the model changed after it was uploaded. The build lists such props.
- The hexagon lights replace a room's light bars. The lobby marks this with its `ReplacedFixtures` attribute
  and a `SkinLights/<Room>` folder, and `GarageLighting` puts each room's light under its hexagons, as bright in
  total as that room's old bars.
- `lune run scripts/build-blockouts --no-skins` builds the old look.

After changing a room module, run `garage_pipeline.py place`, then `build-blockouts`. A `placements.json` from
before the rooms list is refused with a message saying to run `place`. `pytest` fails while
`placements.json` is out of date.

The floor and roof get the tiling textures as `MaterialVariant`s named `GK_<set>`, which `build-blockouts` writes to
`world/GarageMaterials.rbxm` and Rojo puts in `MaterialService`. The walls around the wing are shared with the lobby
and the other wings, so thin facings, 0.02 studs off each wall, cover only their Aero side. A tiled part carries a
`SkinVariant` attribute, and `GarageSetup` then keeps its texture and white color at run time, because a texture is
multiplied by the part's color. While any of a set's maps has no id, the parts keep their plain look.
