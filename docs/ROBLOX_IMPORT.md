# Getting the garage into Roblox Studio

Two ways to test, which can be used together:

| | A. Part blockout (fast) | B. Blender meshes (.glb) |
|---|---|---|
| Needs | Rojo (or copy 3 ModuleScripts) | a Blender build (`exports/stage1/garage_stage1.glb`) |
| Good for | scale, walkability, **track alignment** | the real modular geometry used from Stage 2 on |
| Source | `roblox/src/shared/GarageLayout.luau` | `blender/build.py` output |

Both use the same origin and anchors, so they line up with each other.

---

## 1. Sync the Luau modules

**With Rojo** (from the repo root): `rojo serve`, then connect from the Rojo Studio plugin.
`default.project.json` only manages `ReplicatedStorage.Garage` — the rest of your place
is left alone.

**Without Rojo:** in `ReplicatedStorage` create a Folder `Garage` with three ModuleScripts
named `GarageLayout`, `GarageBlockout`, `GarageAlign`, and paste the matching files from
`roblox/src/shared/`.

## 2. Mark where the garage meets your track

In your track place, insert an **anchored Part named `GarageLink`**:
- put it on the road where the garage exit road should join, centred on the road,
  its **bottom face on the road surface**;
- rotate it so its **front face points the way cars should drive away from the garage**
  (Studio: select it, the front is the face the `LookVector` arrow points at).

The garage's 96-stud gate (`TRACK_LINK_WIDTH` in `garage_kit/layout.py`) is centred on it.

## 3A. Build the Part blockout and align it

Command bar (Edit mode):
```lua
local G = game.ReplicatedStorage.Garage
local model = require(G.GarageBlockout).build()
require(G.GarageAlign).alignToTrack(model, workspace.GarageLink)
```
Options: `build({ openings = true })` adds translucent opening markers;
`build({ markers = false })` skips the anchor parts. Stage 2 detail (trusses, lights,
glass, doors, mezzanine, floor paint) comes from `GarageDetail.luau` as Parts/WedgeParts:
`build({ detail = false })` skips it, `build({ roof = false })` leaves the roof off so you
can look in from above, `build({ skipGroups = { "S2_Lights" } })` drops whole folders.
Mitred/curved shapes are best-fit boxes in the blockout — the .glb has the exact meshes.

Stage 3 props (`GarageLayout.props`, 173 of them) come in three flavours:
```lua
local B = require(G.GarageBlockout)
B.build()                                   -- props = "proxy": one box Part per prop (its AABB)
B.build({ props = "detail" })               -- full Part props from GarageProps.luau (~5k parts)
B.build({ props = "none", clearances = true }) -- no props; see-through green CLR_* zones
```
Each prop is a Model `PRP_<Room>_<Def>_NN` in its `S3_*` folder with attributes `Prop`, `Kind`,
`Room` and, where set, `Prompt` (Stage 4 ProximityPrompt text), `Slot` (lifts) or `Door`
(dyno / alignment rack). Proxy boxes are solid — a lift's proxy fills its slot; use
`"detail"` to drive a car onto a lift or the dyno.

## 3B. Import the Blender meshes

1. Build: `blender --background --factory-startup --python blender/build.py -- --stage 3`
   (or download the `garage-exports` artifact from the GitHub Actions run; it has
   `stage1/`, `stage2/` and `stage3/`, plus `split/` with one .glb per collection — e.g.
   `garage_stage3_S3_Wheels.glb` to import one wing's props on their own).
2. Studio → **Import 3D** → `exports/stage3/garage_stage3.glb` (earlier stages:
   `exports/stage1|stage2/garage_stage<N>.glb`).
   Importer option names change between Studio versions; aim for:
   import as a **single Model**, **keep scene positions** (don't merge meshes),
   **Anchored** on, and units/"file dimensions" = **studs**.
3. **Check the scale:** select the imported Model — its size should read about
   **290 × 45 × 281** studs (X × Y × Z) for Stage 1, **290 × 56 × 281** for Stages 2–3 (roof). If it's ~3.6× too small or too large, change the
   importer unit setting, or rebuild with `--scale` (e.g. `--scale 0.28` if the importer
   treats glTF units as metres).
4. Set the pivot from the buried `ROOT_Pivot` nub, then align:
   ```lua
   local G = game.ReplicatedStorage.Garage
   local garage = workspace.garage_stage3          -- whatever the importer named it
   local A = require(G.GarageAlign)
   A.setPivotFromRoot(garage)
   A.alignToTrack(garage, workspace.GarageLink)
   ```
5. Collision: for walls/floors/columns set `CollisionFidelity = Box` (fast, exact for
   these shapes); `TRK_ThresholdLine` / `TRK_GuideLine` → `CanCollide = false`.
6. Materials: each MeshPart carries the material slot name (`M_*`). Pick a Roblox
   material/colour per slot (values in `GarageLayout.materials`); Stage 4 adds
   MaterialVariants named after the slots. Stage 2 specifics:
   - `*_Glass`, `ROF_Lobby_Skylights`, `MEZ_ObservationGlass`, `BTH_PaintBooth_Glass`:
     Material `Glass`, **Transparency 0.65** (`GarageLayout.materials.M_Glass.transparency`).
   - `LGT_*_Diffuser`: Material **Neon**, white, `CanCollide`/`CastShadow` off. For real
     light, add `SurfaceLight`s (Face = Bottom) to a few diffusers per cluster — a
     handful, not every one.
   - `LNE_*`, `MRK_*`: `CanCollide = false`, `CastShadow = false` (floor paint).
7. CollisionFidelity per mesh from its `gk_collision` extra: `Box` → Box, `Hull` → Hull,
   `Precise` → PreciseConvexDecomposition (trusses, railings, stairs), `None` →
   `CanCollide = false` (lights, floor paint).
8. Doors: `require(G.GarageDoors).setAll(garage, "closed", 1.5)` tweens every curtain down;
   `"open"` / `"rest"` or a height in studs work too (`GarageLayout.doors` lists them).
9. Stage 3 props arrive as a Model per prop (`PRP_<Room>_<Def>_NN`, from the Blender Empty)
   holding one MeshPart per material piece (`..._Frame`, `..._Tires`, `..._LED` ...). Every
   copy of a prop uses the **same mesh asset** (the .glb stores 263 meshes for 1,042 prop
   MeshParts), so upload cost stays low. Per MeshPart, `gk_collision` says Box / Hull /
   None (small dressing like rims, bottles, LED strips is `None` → `CanCollide = false`);
   `gk_material` is the slot. Neon slots: `M_Light_Emissive`, `M_Screen_Emissive`,
   `M_Light_Red`. The Empty's extras carry `gk_prop`, `gk_room` and `gk_prompt`.
   The .fbx export logs many "Cannot register a valid material index" lines for shared
   meshes — harmless (verified: every object keeps its material on re-import).

## 4. Stage 1 test checklist (please report back)

- [ ] Model size ≈ 290 × 45 × 281 studs; floors flush at the road height after alignment.
- [ ] Gate sits on the track road; 96-stud gate width suits the road (else change
      `TRACK_LINK_WIDTH`).
- [ ] R15 avatar fits walk doors (8 × 10) comfortably; ceilings feel tall but not empty.
- [ ] A car drives from the lobby through a 28 × 20 track exit and out the gate.
- [ ] Each wing's showroom opening (20 × 16) reads well from the lobby.
- [ ] Anything to resize/move → tell the next session which room/door and the new size.

## 5. Stage 2 test checklist (please report back)

- [ ] Walk up the stair onto the mezzanine (+18): step height feels right, the railing
      (3.5 high) stops you, the observation glass frames the lobby and track exits.
- [ ] Walk the east catwalk to the track wall; nothing to bump your head on (truss bottom chords at ~42,
      24 studs above the deck).
- [ ] Hex clusters read clearly from the floor and from the mezzanine (ref 03/04); not too
      low over the cars (bottom at 33).
- [ ] Drive a car through each track exit with the curtain at rest (70 % open = 14 studs
      clear); try `GarageDoors.setAll(garage, "closed", 1.5)` / `"open"`.
- [ ] Follow each coloured lane from the Entry Concourse to its wing; colours match the
      wing (Wheels blue, Paint yellow, Engine purple, Aero green, Exhaust red).
- [ ] No flicker on floor paint or glass at any camera distance.
- [ ] Glass transparency, Neon brightness and skylight daylight look right with your
      `Lighting` settings (note what you changed).

## 6. Stage 3 test checklist (please report back)

- [ ] Drive a car onto a scissor lift and between the posts of a two-post lift (posts sit
      ≥ 4 studs either side of the slot centreline; arms are stowed along the posts).
- [ ] From every slot, drive straight out to the central aisle and on through a track exit
      — nothing in the way (`CLR_Drive_*` zones).
- [ ] Walk every doorway and the walk-throughs in the wings, parts shop and lounge with an
      R15 avatar; nothing to squeeze past (`build({ props = "none", clearances = true })`
      shows the protected zones).
- [ ] Drive in through the West_Outer bay door onto the alignment rack, and through the
      East_Outer bay door up the dyno ramp onto the rollers (rear wheels drop into the well).
- [ ] Shelf / rack heights read right next to an avatar (aero shelving 12, wheel racks
      ~10, wall boards top at ~10.5, counters 3.6, bar stools 2.85).
- [ ] Paint booth: car fits between the grates; the duct + fan clear the roof trusses.
- [ ] Spawn: the welcome desk and info kiosk are visible from `ANC_PlayerSpawn` but not in
      the way of the entry.
- [ ] Performance: note FPS / memory with the full .glb vs the `split/` imports.

## Coordinates cheat sheet

Blender `(x, y, z)` → Roblox `(x, z, −y)`. Roblox −Z (the default "forward") = north = track
side. Origin = lobby centre at floor level. `ANC_TrackLink` = Roblox `(0, 0, −144)` facing −Z.
