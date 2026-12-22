# Garage textures in Substance 3D Painter

Textures are made by Painter with no clicks. Each material is a short list of layers in
`tools/asset_pipeline/painter/recipes.py`.

```powershell
py tools/asset_pipeline/garage_pipeline.py texture
```

Add one or more set names, such as `AeroFloor`, to make only those. Run `build` first. Painter opens a window
for about 30 seconds per set and closes itself. It does not touch a Painter you already have open.

## Texture sets

| Set | Size | Used by |
| --- | --- | --- |
| `Workshop` | 1024 | All racks, benches, cabinets, carts, trusses, ducts and tape: one shared trim sheet |
| `BodyBumpers`, `BodyAero`, `BodyPanels` | 1024 | Shaped body parts. Paint is pale, and each part's color tints it |
| `AeroFloor` | 1024 | Floor. Repeats every 16 studs |
| `AeroWall`, `AeroCeiling` | 512 | Walls and roof. Repeat every 16 studs |

Each set has four maps, in `exports/garage/textures`: `ColorMap`, `NormalMap` (OpenGL), `RoughnessMap` and
`MetalnessMap`. LEDs have no textures: they will be Neon in Roblox. Roblox has no ambient occlusion map, so
the baked shading is multiplied into the color.

## Changing a material

Edit the layers in `recipes.py` and run `texture` for that set. A layer is a smart material, a base material or
plain values, and covers the objects whose names match `meshes`. All fields are listed at the top of
`painter/plugin/startup/garage_texturing.py`.

- Painted steel is not metallic. With high metalness it only mirrors the dark room and looks black.
- A set's old maps are deleted before it is made again, so a failed run never leaves old maps looking new.
- Maps are tied to the mesh version they were painted for. If a mesh changes, `validate` asks for `texture` again.
- A map of one flat value is not uploaded, because Roblox's moderation tends to reject those. An all-black
  `MetalnessMap` is left out, since no map means not metal. Any other flat map is an error: give it variation.
- The pipeline rejects maps that are missing, the wrong size or flat, and normal maps in DirectX format.

## Keep Studio texture packs across builds

Studio combines the individual maps into a texture pack. Rebuilding with only the source map IDs forces Studio to upload again, which can hit HTTP 429 when a server and two clients load together. The generators reuse the IDs in `art/texture-packs.json` when the material class and all four map IDs match. Keep the map IDs immutable. If you replace a map, use its new asset ID.

Local Studio clients can still request packs when surfaces replicate. In Studio play only, the server restores the garage's decorative surfaces by the generated `FinishSet` attribute, starting after four seconds with all connected clients ready (18 second timeout) and spacing the groups 1.2 seconds apart. Geometry and collision remain present throughout. Published servers skip this step. Run `lune run scripts/studio-test multi.round` to check the two-client startup and three competitions.

For new textures, regenerate the affected models and build the place. Open that place in one Studio window, let texture processing finish, and save a local copy as `build/packed.rbxl`. Use a copy from this project and owner. Then run the following from the repo root.

```powershell
lune run scripts/cache-textures build/packed.rbxl
lune run scripts/build-blockouts
lune run scripts/build-models
lune run scripts/build-models art/export/cars_manifest.json
lune run scripts/build-place
lune run scripts/check
```

The cache reader only imports complete numeric pack IDs. Unresolved sets stay uncached for Studio to process on the next save. Commit the cache and regenerated models together. The place test checks every material against the cache after Rojo serialization.

## Limits

- Painter 12.2.1 must be installed on the PC. Set `SUBSTANCE_PAINTER` if it is in another folder. Cloud
  sessions can build and check models, but not texture them.
- After a bake, this version refuses every color set by script. The plugin therefore adds all colors first,
  then bakes, then adds the shading.
- Designer and Sampler are not installed, so the floor and walls use Painter's own concrete. The pattern
  repeats visibly if you look along a whole wall.
