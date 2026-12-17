# Vehicle architecture

Built: types, catalogue, the model contract check, spawning, paint, wheels, spoilers, body kits,
suspension and the finished models of the Hoshi RS. Not built: other vehicles.

## Three layers

| Layer | What it is | Where it lives |
| --- | --- | --- |
| Definition | A type of vehicle and what it supports | `VehicleConfig` |
| Build | One customized car: vehicle id, paint, parts, suspension | Player data, network |
| Instance | The model in the world | Workspace, created by the server |

A car is always `base model + build`. There is never a separate model per combination.

## Definition

See `VehicleDefinition` in `src/shared/Types.luau`. Key fields:

- `id` is permanent, because save data refers to it. `displayName` can change freely.
- `slots` lists what can be customized. Vehicles differ: the pickup has Accessories but no
  Spoiler.
- `stockParts` names the factory part in each slot. A slot can be changed only once it has one;
  until then that area is still part of the body model.
- `fitmentTags` describes what the vehicle accepts, such as `coupe` or `road_wheels`.
- `suspensionPresets` limits stances, so the pickup can be Lifted but not Slammed.
- `dimensions` are in studs and used for spawn clearance, display bays and camera distance.
- `performance` is never changed by cosmetic parts.

## Parts

A part in `PartConfig` has an id, name, slot and `fits`, a list of fitment tags. Competition cost
arrives with budgets in Phase 3 and coin price with the economy in Phase 5. A part is compatible
when both are true:

1. The vehicle has the part's slot.
2. The vehicle has at least one tag in the part's `fits`.

So a wheel that fits `road_wheels` works on every current and future road car, and a body kit
that fits `tuner_coupe_01` works on that car only. Factory parts are ordinary parts that fit one
car. `PartRules` decides what fits and `BuildRules` checks a whole build.

Wheels are modelled for the Hoshi RS's wheel size. Scaling them for other sizes is decided when
a second vehicle is modelled.

## Suspension

A preset in `SuspensionConfig` sets how far the body moves from its factory height and how far the
wheels lean inward. The wheels stay on the ground and `Root` never moves, so the collision box is
the same for every preset.

Slammed is limited by the Hoshi RS's Track skirts, which are 0.36 studs off the ground. Check ground
clearance and wheel arches in Studio after changing a preset or adding a low part or a vehicle.

## Model contract

Every base model must follow this. `ModelContract` checks it in the automated tests and again
when the server starts. A vehicle whose model is missing or wrong cannot be spawned.

```
tuner_coupe_01 (Model, PrimaryPart = Root)
  Root (Part: invisible, simple collision box)
    attachments, named exactly as below
  Body (Folder: MeshParts, each with a Weld to Root, massless, no collision)
```

- The nose points toward -Z. The pivot is at ground level, centred.
- Parts that take body color have the `Paintable` tag. Glass, trim and tires do not.
- Anything in a slot with a factory part is left out of the body.

A part model is simpler: loose parts with the same cosmetic settings and no welds, which are made
when it is fitted.

- Its pivot is its mounting point, so it attaches by matching pivot to attachment.
- A wheel's outer face points toward +X. The left wheel attachments are turned 180 degrees so the
  same model faces outward on both sides.
- A spoiler rests on Y = 0.
- A body kit is modelled in place on its car, and its pivot is the car's attachment for that slot.

| Attachment | Slot |
| --- | --- |
| `FrontBumper`, `RearBumper`, `Hood`, `Spoiler`, `Exhaust`, `SideSkirts`, `Lighting`, `Accessories` | Same name |
| `FrontLeftWheel`, `FrontRightWheel`, `RearLeftWheel`, `RearRightWheel` | `Wheels`, one part on all four |

A model needs only the attachments for the slots its definition lists, plus all four wheels.

## Budgets

Starting targets, to be revised after profiling on a phone.

| Item | Target |
| --- | --- |
| Complete customized car | 20,000 triangles or fewer, 25 parts or fewer |
| One wheel | 1,500 triangles or fewer |
| Textures | 1024 px, shared between vehicles where possible |
| Lights per car | 2 that cast light, no shadows |

The Hoshi RS is over the first two. With its factory parts it has about 34,000 triangles in 38
parts, and each wheel has about 3,400. Roblox lowers the detail of distant meshes by itself, so
profile on a phone before deciding whether to simplify the car or raise the targets.

## Applying a change

1. The client offers only parts that fit, using the shared rules, and previews locally at once.
2. The client sends only ids and a hex color.
3. The server checks vehicle ownership, slot, fitment, finish, budget and phase.
4. The server applies the change to the real car, which replicates to everyone.
5. If refused, the client reverts to the last confirmed build and explains why.

This works today for paint, every part and suspension, without ownership of parts, budget or phase.

`VehicleAppearance` does both the real change and the preview, so they always match:

- The server welds copies of the part into `Fitted/<slot>` inside the car.
- A preview builds the same thing under `Preview/<slot>` on that client only, and hides the real
  one locally. It is removed on confirm, reset, refusal or close.
- The confirmed build is recorded on the car as the attributes `PaintColor`, `PaintFinish`,
  `Suspension` and `Part_<Slot>`.

Finishes are a lookup from name to material, reflectance and surface settings. Chrome and
pearlescent need more than a color change and come after the MVP.

## Physics

Handling is separate from appearance. Cosmetic parts are massless with no collision, so no
build drives better than another. Suspension presets move visuals only. A drivable chassis is
the [next milestone](DEVELOPMENT_ROADMAP.md#next-milestone-drive-the-hoshi-rs).

## Making models

These steps are for cars written as scripts. Cars from a generator go through the
[asset pipeline](ASSET_PIPELINE.md), which also records every vehicle's state.

Cars and parts are Blender scripts in `art/models`, so shapes can be reviewed and rebuilt. A body
and its kits are cut from one shape, which is why the panels line up.

1. Edit the model, then look at it. This needs Blender 5.3:

   ```powershell
   & "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python art/build.py -- --preview build/preview
   ```

2. Run the same command without `-- --preview build/preview`. It writes `art/export/models.glb` and
   `manifest.json`.
3. In Studio, use **Import** on `models.glb`. Turn off **Upload to Roblox**, which would also publish
   the models combined. Keep **Scale Unit** on Stud and **Merge Meshes** off. The meshes are added to
   the signed-in Roblox account.
4. Save the place as a file, then record the ids and build the models:

   ```powershell
   lune run scripts/read-mesh-ids <saved place.rbxl>
   ```

   ```powershell
   lune run scripts/build-models
   ```

Each import uploads every mesh in the file again. `read-mesh-ids` replaces `mesh-ids.json` with only
the meshes in the current manifest, so after importing some of the models, merge the old ids back.

Materials are set in `scripts/models/MaterialStyles.luau` and attachments in
`scripts/models/VehicleRigs.luau`, so changing those needs only the last command.

## The Solvane GT and Boulderjack 4x4

Both have models, parts, rigs and handling, but have not been checked in Studio. They are
`Purchase` vehicles, which `PlaytestConfig.unlockAllVehicles` opens to everyone. `VehicleAccess` applies
that rule for both the server and the car picker. With it off, the server answers `NotOwned`.
Wheels are scaled to each car's `wheelDiameter` when fitted.

| Slot | Solvane GT | Boulderjack 4x4 |
| --- | --- | --- |
| Front bumper | stock, sport, track, heritage | stock, winch, prerunner |
| Rear bumper | stock, sport, track | stock, steel, tube |
| Side skirts | stock, sport, track, wide | stock, street, rock |
| Hood | stock, vented, dome, carbon | stock, scoop, extractor |
| Exhaust | quad, oval, titan, box | stock, dual, stacks |
| Spoiler or accessory | stock, arc, twin | stock, sport, cage, expedition |
| Wheels | stock and four more road wheels | stock and three more off-road wheels |

Their meshes were uploaded on 2026-12-15 and the ids are in `art/mesh-ids.json`. Do not import them again.

## The cyber cars

Hyperion Zero (`hypercar_01`, a mid-engine hypercar) and Valkyrie GT (`muscle_coupe_01`, a front-engine
widebody coupe) are original designs from the owner's two reference images, modelled in code in
`art/cars`. Their meshes were imported on 2026-12-17 and both are in the catalogue as `Purchase` vehicles, so
`unlockAllVehicles` opens them for playtests. Their 56 texture maps were uploaded the same day and
are applied as SurfaceAppearances; the painted parts take normal, roughness and metalness maps only, so
player paint still shows.

| | Hyperion Zero | Valkyrie GT |
| --- | --- | --- |
| Length, width, height | 16.8, 7.3, 4.2 | 17.2, 7.4, 4.5 |
| Wheelbase, wheel diameter | 9.9, 2.5 | 10.2, 2.5 |
| Lowest body point | 0.42 (splitter) | 0.45 (splitter) |
| Layout | Mid-engine, rear drive, 42% front | Front-engine, rear drive, 55% front |
| Top speed, first-gear pull | 300, 58 | 270, 54 |
| Factory parts | `front_hyperion_stock`, `spoiler_hyperion_stock`, `wheels_hyperion_stock` | `front_valkyrie_stock`, `spoiler_valkyrie_stock`, `wheels_valkyrie_stock` |

What is ready:

- `tests/VehicleTests/CyberCars.spec` checks them against their rigs in `VehicleRigs` and assembles
  the exported models with stand-in ids.
- `art/export/cars_manifest.json` lists every game mesh, each under 10,000 triangles.
- `art/texture-ids.json` lists every baked map the game uses, with an empty id until uploaded.
- Previews: `docs/previews/cars/`.

### Building them

```bash
scripts/setup_cloud_env.sh        # cloud only: headless Blender in /tmp/bv
/tmp/bv/bin/python art/build_cars.py            # or: blender --background --python art/build_cars.py --
```

Options: `--only HyperionZero`, `--samples 24` (default; adaptive), `--views front_3q`, `--no-bake`, `--no-render`, `--size 1024`. It takes
about 10 minutes on a CPU. It writes, for each car, `exports/cars/<Name>/` (not in Git):

| File | Contents |
| --- | --- |
| `<Name>.glb`, `<Name>.fbx` | Review bundle: `Body`, `FrontBumper`, `CarbonAero`, `Spoiler`, `Mechanical`, `EmissiveLights`, `Glass`, `Interior`, `BrakeCalipers`, `Wheel_FL/FR/RL/RR` (+ `Glow`) |
| `<Name>_roblox.glb` | The game's meshes, named `<asset>__<piece>` like `models.glb` |
| `textures/<Name>_<Set>_<Map>.png` | 1024 px `ColorMap`, `NormalMap` (OpenGL), `RoughnessMap`, `MetalnessMap`, `EmissiveMask` |
| `triangles.json` | Triangles per mesh |

Meshes over 9,600 triangles are reduced; the normal map is baked from the uncut mesh, so the shape
comes back as shading. In game, each texture set is split so that paint stays paintable: the painted
part has no `ColorMap` (the player's colour shows through), lights and glass are their own Neon or
glass parts, and everything else uses the full maps. The wheel's brakes stay in the wheel part, as on the
other cars; the review bundle shows them apart as `BrakeCalipers`.

### Putting them in the game

Each step uploads to the owner's Roblox account, so ask first.

1. In Studio, import `exports/cars/<Name>/<Name>_roblox.glb` with the settings in
   [Making models](#making-models), save the place, then run
   `lune run scripts/read-mesh-ids <place> art/export/cars_manifest.json`. With that manifest it adds
   the new ids and keeps every id already in `art/mesh-ids.json`.
2. Upload the PNGs named in `art/texture-ids.json`: `python tools/upload_textures.py --user-id <id>`
   with an Open Cloud key (`asset:read`, `asset:write`) in `ROBLOX_OPEN_CLOUD_KEY`, or saved as a
   network secret for `apis.roblox.com` in a cloud session. It records each id as it goes. Upload from
   the same build as the imported meshes, or the maps will not line up. Without ids the cars still build, with plain
   materials, and `build-models` lists them.
3. `lune run scripts/build-models art/export/cars_manifest.json`.
4. Move the entries from `CyberCars.luau` into `VehicleConfig`, `PartConfig` and `HandlingConfig`, and
   raise the vehicle count in `ConfigValidator.spec` (an MVP content check).
5. `lune run scripts/check`, `lune run scripts/build-place`, then spawn and drive both in Studio. Check
   the wheels sit in the arches, the splitters clear the ground on `Lowered`, the lights glow and
   the paint changes colour.

## Adding a vehicle

1. Model it to the contract as described above, and add its attachments to `VehicleRigs`.
2. Add an entry to `VehicleConfig`.
3. Run `lune run scripts/check`, then spawn it in Studio.

## Adding a part

1. Model it to the part rules above, as described in [Making models](#making-models).
2. Add an entry to `PartConfig`. For a factory part, also add it to the vehicle's `stockParts`.
3. Run `lune run scripts/check`, then fit it in Studio on every vehicle it claims to fit.

Designs must be original. Do not trace, rename or lightly modify a real car.
