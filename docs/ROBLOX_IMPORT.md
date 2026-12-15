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

## 3B. Import the Blender meshes

1. Build: `blender --background --factory-startup --python blender/build.py -- --stage 2`
   (or download the `garage-exports` artifact from the GitHub Actions run; it has both
   `stage1/` and `stage2/`, plus `split/` with one .glb per collection).
2. Studio → **Import 3D** → `exports/stage2/garage_stage2.glb` (Stage 1:
   `exports/stage1/garage_stage1.glb`).
   Importer option names change between Studio versions; aim for:
   import as a **single Model**, **keep scene positions** (don't merge meshes),
   **Anchored** on, and units/"file dimensions" = **studs**.
3. **Check the scale:** select the imported Model — its size should read about
   **290 × 45 × 281** studs (X × Y × Z) for Stage 1, **290 × 56 × 281** for Stage 2 (roof). If it's ~3.6× too small or too large, change the
   importer unit setting, or rebuild with `--scale` (e.g. `--scale 0.28` if the importer
   treats glTF units as metres).
4. Set the pivot from the buried `ROOT_Pivot` nub, then align:
   ```lua
   local G = game.ReplicatedStorage.Garage
   local garage = workspace.garage_stage2          -- whatever the importer named it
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

## Coordinates cheat sheet

Blender `(x, y, z)` → Roblox `(x, z, −y)`. Roblox −Z (the default "forward") = north = track
side. Origin = lobby centre at floor level. `ANC_TrackLink` = Roblox `(0, 0, −144)` facing −Z.
