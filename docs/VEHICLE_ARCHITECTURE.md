# Vehicle architecture

Built: types, catalogue, the model contract check, spawning, paint, wheels, spoilers, and
blockouts of the Hoshi RS and its parts. Not built: other vehicles, body kits and suspension.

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

## Model contract

Every base model must follow this. `ModelContract` checks it in the automated tests and again
when the server starts. A vehicle whose model is missing or wrong cannot be spawned.

```
tuner_coupe_01 (Model, PrimaryPart = Root)
  Root (Part: invisible, simple collision box)
    attachments, named exactly as below
  Body (Folder: MeshParts, welded to Root, massless, no collision)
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

## Applying a change

1. The client offers only parts that fit, using the shared rules, and previews locally at once.
2. The client sends only ids and a hex color.
3. The server checks vehicle ownership, slot, fitment, finish, budget and phase.
4. The server applies the change to the real car, which replicates to everyone.
5. If refused, the client reverts to the last confirmed build and explains why.

This works today for paint, wheels and spoilers, without ownership of parts, budget or phase.

`VehicleAppearance` does both the real change and the preview, so they always match:

- The server welds copies of the part into `Fitted/<slot>` inside the car.
- A preview builds the same thing under `Preview/<slot>` on that client only, and hides the real
  one locally. It is removed on confirm, reset, refusal or close.
- The confirmed build is recorded on the car as the attributes `PaintColor`, `PaintFinish` and
  `Part_<Slot>`.

Finishes are a lookup from name to material, reflectance and surface settings. Chrome and
pearlescent need more than a color change and come after the MVP.

## Physics

Handling is separate from appearance. Cosmetic parts are massless with no collision, so no
build drives better than another. Suspension presets move visuals only. A drivable chassis is
first needed for the car meet in Phase 6.

## Adding a vehicle

1. Model it to the contract and export it to `assets/Vehicles/<baseModelName>.rbxm`.
2. Add an entry to `VehicleConfig`.
3. Run `lune run scripts/check`, then spawn it in Studio.

## Adding a part

1. Model it to the part rules above and export it to `assets/Parts/<part id>.rbxm`.
2. Add an entry to `PartConfig`. For a factory part, also add it to the vehicle's `stockParts`.
3. Run `lune run scripts/check`, then fit it in Studio on every vehicle it claims to fit.

Designs must be original. Do not trace, rename or lightly modify a real car.
