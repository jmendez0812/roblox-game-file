# Vehicle asset specification

What a vehicle model must be before it enters the game. The pipeline checks the items marked
**checked**; a person checks the rest before approving. The model's structure in Roblox is in the
[model contract](VEHICLE_ARCHITECTURE.md#model-contract).

Tested in Studio with the Hoshi RS. No generated model has been through it yet.

## Size and placement

| Item | Rule | Checked |
| --- | --- | --- |
| Unit | 1 Blender unit is 1 stud | |
| Length | Scaled to `dimensions.length` in `VehicleConfig` | Yes |
| Width and height | Within 10% of `VehicleConfig` | Warns |
| Nose | +Y in Blender, which becomes -Z in Roblox | No: look at the renders |
| Ground | The lowest point, the tires, is at 0 | Yes |
| Centre | Centred left to right | Yes |
| Ground clearance | Nothing below 0.36 studs except the wheels, so the car can be Slammed | No |
| Wheels | Centred on the wheel attachments in `VehicleRigs` | No |

For scale, the Hoshi RS is 14.8 studs long and its wheels are 2.2 high.

## Geometry

| Item | Rule | Checked |
| --- | --- | --- |
| One mesh | 20,000 triangles or fewer, which is Roblox's limit | Yes |
| Complete car | 20,000 triangles and 25 parts or fewer. Provisional until profiled | Warns |
| Surfaces | No holes or overlapping faces | Warns |
| Replaceable areas | Separate objects for the wheels and for each slot with a factory part | Wheels only |
| Collision | None on the model. Each car has one box from `VehicleRigs` | |

## Materials

Every surface uses a material from `art/kit.py`: Paint, Glass, Trim, Carbon, Chrome, Alloy, AlloyDark,
Bronze, Rubber, Brake, Headlight, Taillight or Indicator. **Checked.** Body panels must use Paint, since
only Paint changes color. Textures are not supported yet.

## Names

- A vehicle id, such as `sports_coupe_01`, matches `VehicleConfig` and is permanent. **Checked.**
- Objects are named `<asset or slot>__<material>`. The pipeline does this.

## Manifest

Each vehicle has `art/vehicles/<id>/vehicle.json`. It records only how the model was made. Name,
size, slots, price and performance stay in `VehicleConfig`, attachments in `VehicleRigs` and Roblox ids
in `art/mesh-ids.json`, so nothing is stated twice.

| Field | Meaning |
| --- | --- |
| `id` | Same as the folder and `VehicleConfig` |
| `state` | See the [states](ASSET_PIPELINE.md#states) |
| `assetVersion` | Raise it when a published model is replaced |
| `provider` | `blender-script`, `manual`, `meshy`, `tripo` or `other` |
| `license` | Where the design came from and the right to use it. Needed for approval |
| `references` | Names of the reference images |
| `source` | `{ "kind": "mesh", "file" }`, or `{ "kind": "script", "module", "files" }` |
| `import.noseAxis` | Which way the source's nose points in Blender: `+Y`, `-Y`, `+X` or `-X` |
| `import.targetTriangles` | Reduce to about this many, or `null` |
| `import.materials` | Source material name to a material above |
| `components` | Source object name to a slot. Anything not listed is `Body` |
| `history` | Every state change, with date and note |
| `approvedFingerprint` | Written on approval, so later changes are noticed |
