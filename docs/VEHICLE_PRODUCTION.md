# Vehicle production checklist • Kestrel R

Use [the standard importer](CAR_IMPORT.md) for a simple road car. Use the optional kit path below for replaceable factory equipment. The stable ID is `kestrel_r`. Source art, including the four wheels, lives in [art/vehicles/kestrel_r/source](../art/vehicles/kestrel_r/source). Run `git lfs pull` after cloning.

![Local Studio garage preview](../art/vehicles/kestrel_r/review/Studio-Bay.jpg)

## Registered vehicle

The [Kestrel R GT Workshop Kit](https://www.roblox.com/library/125541800167115) is owned by jmend0812. The 24 mesh IDs in art/mesh-ids.json are registered. For a normal rebuild run `lune run scripts/build-models art/export/kestrel_r.json` followed by `lune run scripts/build-place`. Use the preparation and install steps below only for a new vehicle. The installer refuses existing IDs.

Studio repeatedly rate-limited creation of the KestrelCarbon texture pack. Both carbon surfaces use the cached HyperionZero_CarbonAero material. The original four KestrelCarbon texture IDs remain in art/texture-ids.json. To switch, cache the new pack in Studio first, then update both kit.json and the export manifest and rebuild.

## 1. Author and review

- [ ] Design an original silhouette, lamp signature and badge. Work in studs, +Y forward, +Z up. Put the ground at zero. Bake rotation and scale. Remove stage props before export.
- [ ] Cut open wheel arches, cabin and light wells. Check both sides, top, front, rear, both three-quarter views, wheel faces and cockpit. Check panel seams, glazing, flipped normals, exhaust bores, wheel travel and underside clearance.
- [ ] Separate Wheel.FL, Wheel.FR, Wheel.RL and Wheel.RR with local origins on the spin axes. Face the right wheel toward +X. Mirror left assemblies around Z. For a kit, the importer extracts Wheel.FR once, normalizes to diameter 2.2 and mounts four instances. Keep the drill and valve close-up overlays outside that mesh. Check rotor centers, caliper location and tire runout. Driving remains disabled.
- [ ] Use Paint only on recolorable surfaces, Window for the cabin, Glass for smaller lenses and the other material names from CAR_IMPORT. Keep the paint free of opaque color maps. Inspect gloss, metallic, matte and pearlescent at grazing angles.
- [ ] Attach the carbon weave to UVs. Kestrel uses four 256² maps, with roughness and metallic packed together in GLB. FBX embeds media. Keep the OBJ, MTL and textures directory together. The assembler needs all four map IDs for a named surface.
- [ ] Keep body geometry below 20,000 triangles and each Roblox mesh below 20,000. Aim for one mesh per material per slot. Use the existing two-nearest-car detail controller for fine brake and projector geometry.

Kestrel uses an original swept shoulder and six paired spokes. Rebuild the source and review renders with Blender 5.3 from the repository root. This replaces the generated art files, so preserve any manual Blender edits first.

```powershell
blender --background --factory-startup --python-exit-code 1 --python art/models/kestrel.py -- --release --review
```

## 2. Prepare the kit

- [ ] Define an optional [kit.json](../art/vehicles/kestrel_r/kit.json) alongside source. Map object prefixes to part IDs and Roblox mount coordinates. Keep the upgrades GLB in the original car coordinate system. Prefixes are case sensitive and end before the first dot. Stock parts live in the complete car export. Alternatives live in Upgrades.glb.
- [ ] Match part IDs, slots and fitment in PartConfig, defaults in VehicleConfig, mounts in VehicleRigs and optical centers and hub depths in VehicleDetail. Guard these entries on registration. Other cars use their existing definitions.
- [ ] Run the production importer. For the equivalent FBX or OBJ use the same ID, authored length and +Y nose. Use GLB for the final package.

```powershell
py tools/asset_pipeline/import_car.py prepare kestrel_r art/vehicles/kestrel_r/source/KestrelR.glb --name "Kestrel R" --length 16.434845
py -m pytest tests/test_kestrel.py
py tools/asset_pipeline/studio_preview.py kestrel_r
```

- [ ] Check build/car-imports/kestrel_r/car.json and manifest.json. Expected length 16.43484, width 7.52, height 4.55725, diameter 2.51, half tracks 3.03027, front Z −5.08258, rear Z 5.16742. The GLB shell has 16,085 triangles. Expect 24 unique meshes, including five material groups for the wheel and two options each for exhaust and spoiler.
- [ ] Open the temporary review directory's build/place.rbxl in Studio and press Play. This creates local EditableMeshes from the actual package in a copy of the game. Check Output for 24 loaded meshes and inspect the 35 mounted stock MeshParts. Use the terminal from that temporary directory to run the Studio suites below. Never publish the review place or use it to collect IDs. It has no uploaded Kestrel references and does not exercise asset delivery or Roblox texture packs for the new materials.

## 3. Upload and register

- [ ] In an empty local Studio place, use **Import 3D** on **build/car-imports/kestrel_r/kestrel_r.glb**. The source GLB is for authoring. The prepared GLB has the required split model names including both variants, which overlap intentionally. Keep the 24 named meshes separate. Use one stud per exported unit, choose creator **jmend0812** for this vehicle and enable mesh upload. Do not publish the place.
- [ ] Wait for processing. Check MeshId values and sizes against the manifest. Save the import place locally as build/car-imports/kestrel_r/import.rbxl. Stop on missing IDs or incorrect sizes. Never use another car's IDs.
- [ ] If using the optional carbon finish, upload the four textures to the same creator and record KestrelCarbon_ColorMap, KestrelCarbon_NormalMap, KestrelCarbon_RoughnessMap and KestrelCarbon_MetalnessMap in art/texture-ids.json. Cache generated Studio pack IDs per SUBSTANCE_WORKFLOW before starting simultaneous clients.
- [ ] From the repository root run the installer once. It stages the actual assembler and checks sizes and pivots before writing ImportedCars, art/export/kestrel_r.json, art/mesh-ids.json and the six RBXM files together.

```powershell
py tools/asset_pipeline/import_car.py install kestrel_r build/car-imports/kestrel_r/import.rbxl
lune run scripts/build-place
lune run scripts/check
py -m pytest
```

## 4. Studio release gates

The parked suite includes parts and paint tests for registered imports. Run these separately in a signed-in Studio environment, first on the private review copy and again from the repository root after registration.

```powershell
lune run scripts/studio-test parked
lune run scripts/studio-test multi.lifts
lune run scripts/studio-test multi.round
```

- [ ] Review build/studio-test/report.md after each suite. Confirm all six vehicles, locked driving, 12 lifts, three ride heights, wheel swaps, paint retention, pearl response, independent bay ownership, work orders, mechanic targets and release on disconnect.
- [ ] Verify selection in round two, actual fitted parts, both reveals, local skip, score totals, winner and shared podium. Confirm stock parts disappear when replaced.
- [ ] Fill the garage, limit proximity details to two, and profile representative devices. A local Studio frame sample is not a mobile or multiplayer performance guarantee.
- [ ] Keep release assets and the catalog change in the same commit. Confirm LFS objects and recorded IDs are accessible before sharing a test build.

![Studio track package](../art/vehicles/kestrel_r/review/Studio-Track.jpg)
![Studio brake and forged wheel](../art/vehicles/kestrel_r/review/Studio-Wheel.jpg)
