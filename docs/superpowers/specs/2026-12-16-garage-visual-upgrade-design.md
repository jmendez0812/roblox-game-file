# Garage visual upgrade: audit, architecture and Aero benchmark

Status: **approved on 2026-12-16. Review 1 passed on 2026-12-17. Steps 6 and 7 are done: the wing's
models and textures are uploaded and [in the lobby](../../BLENDER_WORKFLOW.md#putting-them-in-the-game). Step 8 is partly done. Review 2: the owner chose to continue, in [the other rooms](2026-12-17-garage-rooms-design.md).** Written against commit `e2a0066`. The audit and "not verified" list describe that day;
results are in the [build plan](../plans/2026-12-16-aero-benchmark-review-1.md#results).

## Goal

Raise the garage from simple shapes in flat colors to semi-realistic models with PBR textures, using a
repeatable pipeline. Prove it first on one area, the Aero & Body Kits wing. Layout, driving,
customization, prompts and navigation stay as they are.

The brief mentions two reference images, but none were attached. This plan assumes they are
`docs/reference/04_aero_bay_interior.jpg` (realism and asset detail) and
`docs/reference/03_lobby_interior.jpg` (layout, atmosphere, signs).

---

## 1. Audit

### The garage today

![The Aero wing today, rendered in Blender](../../previews/benchmark/aero_before.jpg)

| Finding | Measured |
| --- | --- |
| The game does not use Blender meshes for the garage | It is baked from Parts into `world/GarageLobby.rbxm` |
| Parts in the whole lobby | 8,402, of which 6,362 cast shadows and 884 are Neon |
| Parts in the Aero wing's props | 637, in 18 props of 5 kinds |
| Detail in the Aero wing | 1,172 unique triangles in 26 meshes. One car has about 41,000 |
| Garage textures | None. Every surface is a flat color on a built-in Roblox material |

**The limit is the source models, not the export.** The bumper is a five-point profile pulled into a bar,
and the hoods are stacked boxes. Importing the existing `.glb` would bring in the same boxes.

Compared with the reference, the wing lacks shaped body parts, perforated rack posts and bracing, wall
panels, ceiling trusses and ducts, hexagonal lights, floor wear, hazard tape, tool cabinets and carts.

### What must keep working

| System | Depends on | Consequence |
| --- | --- | --- |
| Prompts: `Browse Body Kits`, `Browse Fenders`, `Inspect Front Bumper` | `GarageLayout.props` positions, not geometry | Safe if prop names and places stay |
| Car pads, the exit route and drive tests | `GarageLayout` markers and collision | Keep collision shapes unchanged |
| Signs | Text on each sign's `_Face` part | Keep the parts; only frames may change |
| Lights | `Layout.lights`, attached to fixture diffusers | Change fixtures in `garage_kit`, not in Studio |

The Aero prompts currently only show "not open yet". They do not open customization. That is existing
behavior, and this work does not change it.

### Tools: what was tested

| Tool | Result | How it will be used |
| --- | --- | --- |
| Blender 5.3, without its window | **Works.** Built the whole garage in 3.7 s and rendered on the GPU in 8.6 s | Main modeling tool |
| Blender MCP | **Not connected.** Its add-on is not running in the open Blender | Not needed. Scripts are repeatable; MCP edits are not |
| Substance 3D Painter 12.2.1 | **Works by script.** Created a project, baked maps, applied a smart material and exported 1024 px Roblox maps, with no clicks | Main texturing tool |
| Substance 3D Designer, Sampler, Modeler | **Not installed** | Not needed for the benchmark. Painter can make the tileable surfaces |
| Substance 3D Stager 3.1.10 | Installed, not tested | Not needed. Blender renders the previews |
| Roblox Studio MCP | **Connected**, used read-only | Screenshots, playtests, measurements |
| Uploading through Studio MCP | **Not available.** The open place is local and not published | Use the existing upload script |
| Texture upload, `tools/upload_textures.py` | Used for the cyber cars. Needs a key that is not set on this PC | Textures |
| `lune run scripts/check`, `tools/validate.py` | **Pass** on the current code | Baseline |
| `pytest` | **Did not run.** It is not installed on this PC | Install in a separate environment in step 0 |

Painter has limits: it opens a window while it works, takes about 10 s to start, and can be slow to
close. One call in its Python interface fails on some built-in resources, and there is a workaround.
Baking in Blender, as the cars do, is the fallback.

### Roblox limits that shape the design

- 20,000 triangles for each mesh. We use 10,000, as the cars do.
- Roblox's texture guidance caps these maps at 1024 px in one place and allows 4096 in another. The
  benchmark uses **1024 at most**, so no 2048 maps yet.
- Copies are cheap only if they share the same mesh id and the same textures. Each unique mesh must be
  uploaded once and placed by code.
- Game scripts cannot set texture maps, so they must be stored in the place file. The car build already
  does this.
- `Lighting` is global. Darker ambient light or less bloom in "only the Aero bay" is impossible: it changes
  the lobby and the track too. Only the fixtures in the wing are local.
- SLIM, Roblox's automatic distant models, needs a published place. It cannot be tested yet.

---

## 2. Approaches

| | A. Mesh skins on existing props | B. Import the whole lobby `.glb` | C. Textures and lights only |
| --- | --- | --- | --- |
| What happens | New models replace one kind of prop at a time, at the same places | `GarageInstall` swaps the whole building | Parts stay; surfaces get PBR materials |
| Result | Closest to the reference | Same boxes as today until every model is remade | Better floor and walls, boxy bumpers |
| Risk | Low. Each prop kind can be switched back | High. Everything changes at once | Lowest |
| Cost of a later layout change | None; code places the copies | Re-import in Studio each time | None |
| Uploads | About 25 meshes for the wing | Several hundred | Textures only, no meshes |

**Recommendation: A, with C's material work for floors, walls and steel.** B changes the whole garage at
once, which the brief rules out.

---

## 3. Proposed architecture

```
garage_kit (layout, unchanged)          art/garage (new: detailed models in Blender Python)
        |                                        |
        |                               Blender: build, UV, check, preview
        |                                        |
        |                               Painter: bake, smart material, Roblox maps
        |                                        |
        |                     owner approves the renders, then one upload per asset
        |                                        |
        |                               mesh and texture ids in JSON
        +------------------+---------------------+
                           |
        build-blockouts: uses the mesh if its ids exist, otherwise the Parts
                           |
                 world/GarageLobby.rbxm -> Rojo -> Studio
```

1. **`garage_kit` still decides where everything is.** A model replaces a prop by name, such as `AeroShelfA`.
   Its position, prompt, clearance and invisible `COL_` collision shape come from the layout, as now.
2. **Parts stay as the fallback.** A prop without uploaded ids, or switched off, is built from Parts. One
   setting restores the old garage, and the project builds at every step.
3. **Shared materials, in three groups:**
   - *Tileable surfaces* for floor, walls and painted steel, stored as `MaterialVariant`s under the existing
     `M_*` names. `GarageSetup` already looks these up.
   - *One trim sheet* for racks, cabinets, benches, trusses and stands.
   - *Baked sets* only for shaped body parts. Color changes use a tint, not another texture.
4. **Code reuse.** The car build already reads ids and makes meshes with `SurfaceAppearance`. The garage
   will share that code in `scripts/models/ModelAssembler.luau`.

### Files

| Path | Purpose |
| --- | --- |
| `art/garage/*.py` | Models, one module for each family |
| `art/garage/assets.json` | For each asset: prop it replaces, size, triangle limit, texture set, collision |
| `art/garage/mesh-ids.json`, `texture-ids.json` | Uploaded ids |
| `tools/asset_pipeline/garage_pipeline.py` | `build`, `validate`, `texture`, `preview`, `export`, `report`, `selftest` |
| `tools/asset_pipeline/painter/` | The script that runs Painter |
| `assets/Materials/` | `MaterialVariant`s, mapped in `default.project.json` |
| `scripts/blockouts/GarageSkins.luau` | Chooses a mesh or Parts for each prop |

`validate` checks names, size against the prop it replaces, triangles, UVs, loose or open edges, texture
size and normal format, and that the model stays within its collision shape.

Textures and `.glb` files are not committed, following the garage rules. Their scripts and ids are.

---

## 4. Replace, upgrade, keep

| | Aero wing items |
| --- | --- |
| **Replace the model** | Rack frames, front bumpers, diffusers, splitters, hoods, fenders, wings, bumper stand, workbench |
| **Upgrade** | Floor, walls and ceiling materials; light bars become hexagon fixtures; sign frames |
| **Add, out of the walkways** | Tool cabinet, tool cart, wall panels, trusses, ducts, cable trays, floor wear and hazard tape |
| **Keep unchanged** | Room size, doors, prop places, prompts, sign text and green accent, collision, color lane, all scripts, all cars |

Not in the benchmark: every other room, the welding station and crane hoist from the reference, and moving
machinery.

All body parts are our own designs, with no real brands or recognizable shapes.

---

## 5. Aero benchmark plan

### Limits for the wing

These are starting targets. Only a test on a real phone can confirm them.

| | Today | Target |
| --- | --- | --- |
| Prop instances to draw | 637 Parts | 180 or fewer, including the added items |
| Unique triangles | 1,172 | 45,000 or fewer |
| Triangles drawn, everything visible | Not measured | 110,000 or fewer |
| Texture sets | 0 | 6 at 1024 px and 2 at 512 px, about 35 MB on the device (estimate) |
| Lights in the wing | 12, no shadows | 12 or fewer; at most 1 with shadows |

### Steps

| Step | Work | Done when |
| --- | --- | --- |
| 0. Backup | Tag `e2a0066`, push the tag, set up `pytest` | The old garage can be restored with one command |
| 1. Pipeline | Asset list, `build`, `validate`, `preview` and `selftest`; test on the rack | A wrong size, name or triangle count is rejected |
| 2. Structure | Rack, bench, cabinet, cart, stand, trusses, ducts, hexagon light | Every item passes `validate` |
| 3. Body parts | 2 bumpers, 2 hoods, 2 fenders, 2 wings, diffuser, splitter | Same, and each passes the originality check |
| 4. Materials | Painter sets, floor, walls, steel, trim sheet | Maps pass; renders match the reference's dark, worn look |
| 5. **Review 1** | Blender renders beside the reference and the "before" image | **The owner approves before anything is uploaded** |
| 6. Upload | About 25 meshes and 32 texture maps to the owner's Roblox account | Ids are recorded and each asset was uploaded once |
| 7. Place | Skins in `build-blockouts`, materials, wing lights | `check`, `validate`, `pytest` and `health-check` pass |
| 8. Studio test | Screenshots, every prompt, walking each doorway, garage drive test, frame rate and draw calls before and after | Results are written down, including anything not tested |
| 9. **Review 2** | Studio screenshots and numbers | **The owner decides whether to continue to other rooms** |

Global lighting: step 8 takes comparison screenshots with lower bloom and darker ambient light, in the
garage and on the track. They are for the owner to choose from. The current preset stays on until then.

### Risks

| Risk | Response |
| --- | --- |
| Roblox does not load a `MaterialVariant` from the project file as expected | Test with one built-in image before making the rest. Fallback: `SurfaceAppearance` on large flat meshes |
| 1024 px looks soft up close | Use more trim sheet area for close items. Test 2048 on one bumper only |
| Too heavy for phones | Remove stock from shelves first. The Parts version remains available |
| Painter cannot be run in a cloud session | Blender models and checks still work there; textures wait for the PC |

### What the owner needs to do

1. Approve this plan, then the renders at review 1.
2. At step 6, create an Open Cloud key with only `asset:read` and `asset:write`, and set it on the PC as
   `ROBLOX_OPEN_CLOUD_KEY`. Never paste it in chat or in a file.
3. At step 6, import one `.glb` in Studio and save the place. This is how the cars' mesh ids were made.
4. Later: a private test place, to measure on a real phone.

### Documentation

Extend `ART_DIRECTION.md`, `ASSET_PIPELINE.md`, `ROBLOX_IMPORT.md` and `CLAUDE.md`. Add
`BLENDER_WORKFLOW.md`, `SUBSTANCE_WORKFLOW.md` and `PERFORMANCE_STANDARDS.md` with the step that makes
them true. The brief's `ROBLOX_IMPORT_GUIDE.md` is not added, because `ROBLOX_IMPORT.md` already has that job.

---

## 6. Not verified

- The wing has not been photographed in Studio. The "before" image is a Blender render of the same layout.
- Frame rate, draw calls and memory have not been measured, on the PC or on a phone.
- Painter was tested on a cube with one smart material, not on a real garage asset.
- No asset has been made, textured, uploaded or imported.
