# Garage models in Blender

Detailed garage models are Blender Python scripts in `art/garage`. There are no `.blend` files to keep:
running the scripts makes the same models again. The plan is the
[garage visual upgrade](superpowers/specs/2026-12-16-garage-visual-upgrade-design.md).

**State:** the Aero wing is modelled, textured and rendered. Nothing is uploaded or in the game yet.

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
