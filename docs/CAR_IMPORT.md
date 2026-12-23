# Import a road car from Blender or Meshy

The direct importer uses the same car assembler as the five original vehicles. It adds a stationary Tuner with a starter unlock, Apex Five wheels, road-wheel fitment, three ride heights and the full paint menu. New cars appear in the garage and the scrollable competition selector. For factory wheels, removable exhausts, spoilers and an offline Studio review, follow the [Kestrel R production checklist](VEHICLE_PRODUCTION.md). Driving remains disabled.

## Prepare the source

- Use a model you have permission to publish. Keep the original in your art files.
- Export GLB from Blender or Meshy. FBX and OBJ also work. For OBJ keep the MTL next to it. Apply transforms, remove the ground and cameras, and point the nose along Blender +Y.
- Use exactly four round, matching tires touching the ground. Separate the wheels, rims and brakes from the body. Name the four assemblies `Wheel.FL`, `Wheel.FR`, `Wheel.RL` and `Wheel.RR`. Names beginning with Wheel, Tire, Tyre, Rim or Brake followed by a dot, space, hyphen or underscore are treated as wheel guides. Add `--wheel "Front Left"` for other mesh names. The game replaces the guide geometry with customizable wheels.
- If Meshy produces a single merged mesh, separate the wheel geometry and assign panel materials in Blender first. A single texture atlas cannot identify which surfaces should recolor.
- Use `Paint` on the body. Use `Window` on cabin glazing, `Glass` on lamp covers, `Headlight` on the paired front lights, `Taillight`, `Indicator`, `Leather`, `Trim`, `Carbon`, `Chrome`, `Alloy`, `AlloyDark`, `Bronze`, `Brake` or `Rubber` elsewhere. Source texture maps do not become Roblox PBR maps automatically. The importer uses named game materials.
- Target at most 20,000 triangles after removing the guides. Length must be 12–18 studs, width 4–8, height 2.5–6.6, wheelbase 6–12, tire diameter 1.8–3.2 and body clearance at least 0.30. The importer scales the whole model to your requested length.

## 1. Make a Studio-ready package

From the project folder with Python 3.10+, Blender and the project's Rokit tools installed, run

```powershell
py tools/asset_pipeline/import_car.py prepare comet_gt_01 "C:\Cars\Comet.glb" --name "Comet GT" --length 16
```

Use `--nose=-Y`, `--nose=+X` or `--nose=-X` for other orientations. Repeat `--material` for each source name, for example `--material "Bodywork=Paint" --material "Tint=Window"`. Inspect the measurements and exported GLB under `build/car-imports/comet_gt_01/`. The exported shell has no wheels by design. Preparing again refreshes the local package. No upload occurs.

## 2. Import into Studio

In an empty Studio place, use Import 3D on **the prepared GLB**. Keep mesh names and individual meshes. Choose the correct creator, upload the meshes with permission and verify the imported size against the package's `manifest.json`. Use a scale of one stud per exported unit. Save the place locally as an RBXL. The importer checks names, sizes and published IDs and accepts standalone MeshParts or Model wrappers.

## 3. Register and test

```powershell
py tools/asset_pipeline/import_car.py install comet_gt_01 "C:\Cars\Comet-import.rbxl"
lune run scripts/build-place
lune run scripts/studio-test parked
```

Review `src/shared/Config/ImportedCars.luau`, `art/export/comet_gt_01.json`, `art/mesh-ids.json` and `assets/Vehicles/comet_gt_01.rbxm` together. The installer stages assembly in a temporary directory and refuses existing IDs. Use a stable ID for player saves. Rebuild from the saved manifest with `lune run scripts/build-models art/export/comet_gt_01.json`.

In Studio, check the nose, wheel arches at each ride height, light direction, window tint, paint, lift pads and vote close-ups. Imported headlight placement is estimated from the Headlight mesh. Custom cockpit and precise projector positions can be added to the vehicle profiles in `src/client/Controllers/VehicleDetail.luau`. Keep the package and saved import place local.
