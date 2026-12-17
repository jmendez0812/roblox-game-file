# Garage performance limits

Limits for the detailed garage models. `garage_pipeline.py build` and `tests/test_garage_assets.py` enforce the
first five. They are targets: **nothing has been measured in Roblox or on a phone yet.**

| Limit | Value | Aero wing now |
| --- | --- | --- |
| Triangles in one mesh | 10,000. Roblox allows 20,000 | 2,848 for the workbench |
| Unique triangles in a wing | 45,000 | 17,927 |
| Triangles drawn, everything visible | 110,000 | 109,547 |
| Mesh parts in a wing | 180 | 168. The props are 637 Parts today |
| Ceiling lights in a wing | 12 | 8 |
| Texture size | 1024 px, or 512 for walls and roof | 5 sets at 1024, 2 at 512 |

The wing is at its limit for drawn triangles. Before adding a model, simplify or remove another one. The stock on
the 13 racks is the first place to look, because it repeats on each one.

## Rules

- Reuse a model instead of making a similar one. Copies are cheap in Roblox only if they share the same mesh
  and the same textures.
- Use the `Workshop` trim sheet for anything built of steel, wood or rubber. Make a new set only for shaped parts.
- Use a tint for another color, not another texture.
- Models do not collide. The garage's existing invisible shapes do that.
- Car limits are separate: [vehicle architecture](VEHICLE_ARCHITECTURE.md).
