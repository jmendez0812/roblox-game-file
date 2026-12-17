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

## Limits

- Painter 12.2.1 must be installed on the PC. Set `SUBSTANCE_PAINTER` if it is in another folder. Cloud
  sessions can build and check models, but not texture them.
- After a bake, this version refuses every color set by script. The plugin therefore adds all colors first,
  then bakes, then adds the shading.
- Designer and Sampler are not installed, so the floor and walls use Painter's own concrete. The pattern
  repeats visibly if you look along a whole wall.
