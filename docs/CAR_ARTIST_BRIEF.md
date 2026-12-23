# Vehicle handoff for Blender, Claude or Meshy

Use the following brief for a single pilot car. Send the artist the [asset spec](VEHICLE_ASSET_SPEC.md) with it.

> Design an original unbranded tuner coupe. Deliver the editable Blender source, a GLB, front three-quarter, side and rear previews, and a list of object names, materials and triangle counts. Include design provenance and rights to use the model. Use one Blender unit per stud, nose along +Y, up +Z, centered laterally, tire contact at Z = 0. Use the Hoshi RS scale as a reference, roughly 14.8 studs long with 2.2-stud wheels. Leave at least 0.36 studs of clearance under non-wheel geometry. Aim for 20,000 triangles and 25 parts total.
>
> Keep the painted shell, glass, trim and wheels separate. Use the project's material names, including Paint, Glass, Trim, Rubber, Alloy, Chrome, Headlight and Taillight. Use solid materials without baked liveries. Supply wheel centers and a reusable wheel mesh. Separate the stock exhaust, spoiler and bumpers if they will be swappable. For the pilot, include one alternate exhaust with the same mount and pivot. Check that glass and body panels have no duplicate faces in the transparent installation view.

## Integration checklist

1. Choose a stable ID and register the dimensions and stock slots in VehicleConfig and attachment positions in VehicleRigs. Record the source and material mapping in the [vehicle manifest](VEHICLE_ASSET_SPEC.md#manifest).
2. Follow the [asset pipeline](ASSET_PIPELINE.md) to process, validate and inspect the GLB. Correct fused objects in Blender before approval.
3. Follow [Roblox import](ROBLOX_IMPORT.md) and the [vehicle model contract](VEHICLE_ARCHITECTURE.md#model-contract). Record approved IDs and rebuild. The current process still requires registration and Roblox asset import.
4. Test the paint, wheel centers and ride height, then change the exhaust. The existing Exhaust slot routes the order to the Exhaust counter automatically. Check cancellation, installation, the reveal and the ballot. Keep the ID stable when revising the model.
