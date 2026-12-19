# Vehicle workshop

A Three.js tool for designing and checking cars before they become game assets. It builds the
**Arcfire GT** (`arcfire_gt_01`), an original widebody track car, entirely in code: there is no mesh
file to edit. You can turn it on a turntable, change its paint and parts, and export it as a GLB.

This is a development tool, not game code. Nothing here is synced by Rojo or included in the place,
and the game still builds its cars from `art/` through `scripts/build-models`.

## Launch

Needs Node 20 or newer.

```powershell
cd tools/vehicle-workshop
npm install
npm run dev
```

Open <http://localhost:5178>. Other commands:

| Command | What it does |
| --- | --- |
| `npm run verify` | Builds every option at both detail levels and checks names, materials, NaNs, ground contact, centring, the 20,000-triangle mesh limit and the 20,000-triangle car budget |
| `npm run build` | Static build in `dist/`. Export then downloads files instead of saving them |

## Using it

| Control | Action |
| --- | --- |
| Left drag | Orbit |
| Scroll | Zoom |
| Right drag | Pan |
| Front, Rear, Left, Right, Top, Reset (keys `1` to `5`, `0`) | Camera presets, in the car's own frame, so they work while the turntable is turned |
| Turntable / Pause (`Space`) | Rotates the car and its platform |
| Re-centre | Turns the platform back to zero |
| Click a part | Shows its mesh name, slot and triangle count |
| References | Shows the images in `reference/` (see that folder's README) |

The panel on the right sets body colour and finish, wheel design and colour, caliper colour, window
tint, front bumper, hood, fenders, side skirts, rear bumper, spoiler, exhaust, headlight colour and
brightness, and underglow. *Mesh detail* switches between **Showroom** (about 50,000 triangles) and
**Roblox budget** (under 20,000). *Factory spec* restores the defaults.

## Export

**Export GLB** writes two files to `tools/vehicle-workshop/exports/` (ignored by Git):

- `arcfire_gt_01_<layout>_<detail>.glb`
- `arcfire_gt_01_<layout>_<detail>.summary.json`: mesh count, triangles, largest mesh, materials, size
  in studs and metres, file size, and the result of re-loading the file

The panel shows the same summary. After every export the workshop loads the GLB back and checks that
the mesh and triangle counts match.

| Layout | Contents |
| --- | --- |
| Roblox: merged by slot | One mesh for each slot and material, such as `FrontBumper__Carbon`. Each corner is a group, `Wheel_FL` or `Brake_FL`, whose origin is the hub, so a script can spin a wheel without moving its brake |
| Full part hierarchy | Every part as its own mesh, such as `Body/Doors__Paint`, grouped by slot as in the viewer |

Model conventions:

- Units are studs. Y is up, the nose points along −Z (Roblox's forward), the car's right side is +X,
  the tyres touch y = 0, and the origin is in the middle of the wheelbase. Size: about
  7.1 × 5.3 × 17.5 studs (W × H × L, wing included).
- Slot groups use the game's slot names from `SlotConfig.luau` (`FrontBumper`, `RearBumper`,
  `SideSkirts`, `Hood`, `Spoiler`, `Exhaust`, `Lighting`, `Wheels`), plus `Body`, `Fenders`, `Brakes`
  and `Chassis`.
- Mesh names are `<part>__<material>`. The materials are the game's kit materials (`Paint`, `Glass`,
  `Trim`, `Carbon`, `Chrome`, `Alloy`, `AlloyDark`, `Bronze`, `Rubber`, `Brake`, `Headlight`,
  `Taillight`, `Indicator`), plus `Underglow`, which the game does not have yet.
- The only texture is the carbon weave, a 256 × 256 PNG made in the browser.

## Importing into Roblox Studio

> **Not validated in Studio yet.** These exports have been checked only in the browser and as files.
> Treat them as candidates until someone imports one and goes through the checks below.

Importing uploads meshes to the Roblox account you are signed in with. Use a test place, not the game's
`build/place.rbxl` while Rojo is connected.

1. Export with **Mesh detail: Roblox budget** and **Roblox: merged by slot**.
2. In Studio, **Import 3D** and pick `arcfire_gt_01_roblox_roblox.glb`. Option names change between
   Studio versions; aim for: import as **one Model**, keep the hierarchy and positions (do not merge
   meshes), and set the units or "file dimensions" to **studs**.
3. Check the size: select the model. It should read about **7.1 × 5.3 × 17.5** studs. If it is about
   3.6 times too small or too large, the importer treated the file as metres: change the unit setting.
4. Check the orientation: the headlights should face −Z, and the wheels should sit on the ground.
5. Check that every MeshPart kept its `<part>__<material>` name, and that the four `Wheel_XX` models
   turn about their own centres.
6. The glTF colours come in as each MeshPart's colour. Glass should come in transparent. Headlights,
   taillights and underglow are emissive in the workshop; in Roblox, set those parts to `Neon` or give them
   lights.

Known gaps before it could become a game car:

- **Part count.** The Roblox layout has 74 meshes. `docs/VEHICLE_ASSET_SPEC.md` asks for 25 parts or
  fewer for the whole car (a warning, provisional until profiled). Merging further means fewer
  materials per wheel or fewer separate slots.
- It has no collision proxy, wheel attachments or manifest entry, so it cannot enter the catalogue.
  That is the job of `art/` and `scripts/build-models` (see "Making models" in
  `docs/VEHICLE_ARCHITECTURE.md`).

## Code

| File | Role |
| --- | --- |
| `src/main.js` | Wires the scene, car, camera, panel, export and part inspector together |
| `src/scene/SceneManager.js` | Renderer, softbox reflection environment, key, fill and rim lights, soft shadows, turntable, ambient occlusion and bloom |
| `src/controls/CameraControls.js` | OrbitControls, eased camera presets in the car's frame, turntable |
| `src/ui/CustomizationUI.js` | The panel, built from `VehicleConfig` |
| `src/export/GLBExporter.js` | Both export layouts, summary, re-load check, save or download |
| `src/vehicle/VehicleConfig.js` | Dimensions, body and cabin keyframes, options, presets, defaults |
| `src/vehicle/BodySurface.js` | The parametric body and greenhouse surfaces that every panel is cut from |
| `src/vehicle/VehicleModel.js` | Builds the slots, rebuilds geometry only when a part changes, stats |
| `src/vehicle/VehicleMaterials.js` | PBR materials and how colour, tint and lights change them |
| `src/vehicle/geometry/SurfaceBuilder.js` | Patches, strips, extrusions, mirroring, merging |
| `src/vehicle/components/*.js` | Body, front end, hood, fenders, aero, rear end, lighting, wheels, chassis |
| `scripts/verify-model.mjs` | Headless checks (`npm run verify`) |
| `vite.config.js` | Dev server on port 5178, plus the `/api/export` endpoint that writes into `exports/` |

To add a part option: add it to `OPTIONS` in `VehicleConfig.js`, build it in the slot's component, then
run `npm run verify`. The panel picks it up by itself.
