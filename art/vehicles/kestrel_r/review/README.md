# Kestrel R review

[Registered build in Studio](Studio-Registered.jpg) shows the [approved Roblox kit](https://www.roblox.com/library/125541800167115) installed through the importer. Studio fetched 35 stock MeshParts and 36 with track upgrades without failures. The game uses the existing HyperionZero_CarbonAero texture pack on the Kestrel's carbon surfaces because Roblox rate-limited the new pack. All 24 unique mesh IDs are new.

## Earlier preview

These are local Roblox Studio Play captures of the imported car. Studio rendered the prepared GLB geometry through the private review tool. The shots show the game’s material styles, including metallic teal and red pearl. They do not verify hosted mesh IDs or delivery of the optional carbon maps.

| View | Inspection |
| --- | --- |
| [Workshop](Studio-Bay.jpg) | Factory paint, split LED strips, badge, canopy, work lights and lowered lift |
| [Rear](Studio-Track.jpg) | Lowered suspension, pearl paint, quad outlets, track wing and diffuser |
| [Wheel](Studio-Wheel.jpg) | Split spokes, fitted rotor, caliper, valve and center cap |

The Blender review covered both sides, both ends, both three-quarter angles, top, wheel and cockpit. The review led to an open headliner, closer hood shut lines and a corrected stock exhaust bore. Recreate the renders with the [production checklist](../../../../docs/VEHICLE_PRODUCTION.md).

## Geometry and functional checks

- The three real Blender import formats measured the same wheelbase (10.25 studs), diameter (2.51) and half tracks (3.03027). Tire rotation was checked numerically around the local axle. The game remains stationary.
- The prepared GLB contains 24 meshes. The 16,085-triangle shell takes four instances of a 4,292-triangle wheel, 712 triangles for the twin exhaust and 66 for the ducktail. The quad and track alternatives use 1,424 and 114 triangles respectively. Both carbon meshes retain UV coordinates and the GLB carries the normal, color and combined metallic/roughness images.
- Six-car Studio workshop and lift tests passed 145 checks. The multiplayer lift and installation suite passed 63, including tool targets, interrupted service and disconnection. The three-round two-player competition passed 108 checks, including Kestrel selection and a shared result. An earlier run encountered a Roblox TexturePack HTTP 429. It was retried after the reset without filtering the error.
- A local visual load sample used one spawned Kestrel and eleven client clones on separate bay pads. All 396 additional MeshParts had geometry. One proximity detail set was active in this view. The sample averaged approximately 61 FPS over 60 frames. This does not simulate twelve network clients or measure mobile performance.
- The private six-car Rojo target passed 164 Luau tests. Python passed 154 tests including GLB, FBX and OBJ import.

## Rebuild

See the [checklist](../../../../docs/VEHICLE_PRODUCTION.md) for the registered rebuild commands. Keep the offline review copy local.
