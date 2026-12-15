# Getting the garage into Roblox Studio

Two ways to test, which can be used together:

| | A. Part blockout (fast) | B. Blender meshes (.glb) |
|---|---|---|
| Needs | Rojo (or copy the ModuleScripts) | a Blender build (`exports/stage4/garage_stage4.glb`) |
| Good for | scale, walkability, **track alignment** | the real modular geometry used from Stage 2 on |
| Source | `roblox/src/shared/GarageLayout.luau` | `blender/build.py` output |

Both use the same origin and anchors, so they line up with each other.

**Stage 4 in a hurry?** Jump to [7. Stage 4 — step by step](#7-stage-4--step-by-step-import--playtest):
it walks through import → setup → signs → prompts → lighting → alignment → playtest.

---

## 1. Sync the Luau modules

**With Rojo** (from the repo root): `rojo serve`, then connect from the Rojo Studio plugin.
`default.project.json` manages `ReplicatedStorage.Garage` (every module in
`roblox/src/shared/`), `ServerScriptService.GarageServer` (the `GarageRuntime` Script from
`roblox/src/server/`) and sets `Lighting.Technology = Future` — the rest of your place is
left alone.

**Without Rojo:** in `ReplicatedStorage` create a Folder `Garage` and one ModuleScript per
file in `roblox/src/shared/` (same name, without `.luau`), pasting each file's text. For
Stage 4 also add a **Script** in `ServerScriptService` with the text of
`roblox/src/server/GarageRuntime.server.luau`, and set Lighting → Technology → Future by hand.

| Module | What it does |
|---|---|
| `GarageLayout` / `GarageDetail` / `GarageProps` / `GarageMeshMap` | generated data (never edit) |
| `GarageBlockout` | builds the garage from Parts (no import needed) |
| `GarageAlign` | pivot from `ROOT_Pivot`, snap the garage to `GarageLink` |
| `GarageDoors` | open / close the roll-up doors |
| `GarageSetup` | Stage 4: materials, glass, neon, collision + prop attributes on an imported .glb |
| `GarageSigns` | Stage 4: SurfaceGui sign text |
| `GaragePrompts` | Stage 4: ProximityPrompts + server handlers |
| `GarageLighting` | Stage 4: Lighting preset + fixture SurfaceLights |
| `GarageVehicles` | Stage 4: player car spawn pads, hero cars, exit route |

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

Props (`GarageLayout.props`: 173 in Stage 3, 185 in Stage 4) come in three flavours:
```lua
local B = require(G.GarageBlockout)
B.build()                                   -- props = "proxy": one box Part per prop (its AABB)
B.build({ props = "detail" })               -- full Part props from GarageProps.luau (~5k parts)
B.build({ props = "none", clearances = true }) -- no props; see-through green CLR_* zones
```
Each prop is a Model `PRP_<Room>_<Def>_NN` in its `S3_*` / `S4_*` folder with attributes
`Prop`, `Kind`, `Room` and, where set, `Prompt` + `PromptObject` (ProximityPrompt text),
`Slot` (lifts), `Door` (dyno / alignment rack), `Host` + `Hero` (Stage 4 show cars). Proxy
boxes are solid — a lift's proxy fills its slot; use `"detail"` to drive a car onto a lift
or the dyno. In `"detail"` mode Stage 4 adds each prop's invisible `COL_Proxy` boxes and
turns off collision on its detailed Parts (`proxies = false` keeps per-part collision).
Stage 4 sign text is added automatically (`signs = false` skips it); then:
```lua
require(G.GaragePrompts).attach(model)       -- prompts (call .listen(model) from a server Script)
require(G.GarageLighting).apply(model)       -- lighting preset + fixture lights
```

## 3B. Import the Blender meshes

1. Build: `blender --background --factory-startup --python blender/build.py -- --stage 4`
   (or download the `garage-exports` artifact from the GitHub Actions run; it has
   `stage1/` … `stage4/`, plus `split/` with one .glb per collection — e.g.
   `garage_stage4_S3_Wheels.glb` to import one wing's props on their own).
2. Studio → **Import 3D** → `exports/stage4/garage_stage4.glb` (earlier stages:
   `exports/stage<N>/garage_stage<N>.glb`).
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
   **Stage 4: steps 5–7 and the attributes of step 9 are automated** — run
   `require(G.GarageSetup).apply(garage)` in the command bar (section 7). The manual
   rules below are what it applies.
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

## 7. Stage 4 — step by step (import + playtest)

> In the game's own place, use the shorter steps in
> [PLAYTEST_GUIDE.md](PLAYTEST_GUIDE.md#optional-use-the-blender-meshes-for-the-lobby). They keep the
> car bays, spawn point and outside ground. The steps below are for a garage on its own.

**A. Get the files**
1. Sync the modules (section 1; Rojo also adds the `GarageRuntime` server Script and sets
   Lighting → Technology = Future).
2. Get `garage_stage4.glb`: GitHub → Actions → latest `garage-build` run → artifact
   `garage-exports` → `stage4/garage_stage4.glb` (or build it: section 3B step 1).

**B. Import + set up (Studio, Edit mode, command bar)**
3. **Import 3D** → `garage_stage4.glb`: one Model, keep positions, Anchored on. Rename the
   Model `Garage` (or keep the importer's name and use it below). Check the size reads
   ≈ 290 × 56 × 281 studs (section 3B step 3).
4. Run, in one go:
   ```lua
   local G = game.ReplicatedStorage.Garage
   local garage = workspace.Garage
   require(G.GarageAlign).setPivotFromRoot(garage)
   local report = require(G.GarageSetup).apply(garage)
   print(report.matched, "/", report.parts, "parts mapped;", report.proxies, "proxies;",
         report.fidelitySet, "fidelity set;", #report.unmatched, "unmatched")
   require(G.GarageSigns).build(garage)
   require(G.GaragePrompts).attach(garage)
   require(G.GarageLighting).apply(garage)
   require(G.GarageAlign).alignToTrack(garage, workspace.GarageLink)
   ```
   - `GarageSetup.apply` sets Material + Color per slot, **Glass → Transparency 0.65**,
     **Neon** diffusers / sign edges / arrows → no collision, no shadow, floor paint →
     no collision, `CollisionFidelity` per mesh (Box / Hull / PreciseConvexDecomposition),
     every `COL_*` proxy → invisible + colliding while the detailed MeshParts of that prop
     stop colliding, and copies `Prompt`, `PromptObject`, `Slot`, `Hero` ... attributes onto
     each `PRP_*` Model. `report.unmatched` lists parts it could not map (should be empty;
     if the importer renamed things, tell the next session).
   - `CollisionFidelity` can only be changed in **Edit mode** (command bar / plugins); a
     running game can't. So do step 4 once and **save the place**.
5. Optional MaterialVariants: `require(G.GarageSetup).createMaterialVariants({ "M_Concrete_Polished" })`
   creates an empty variant per slot name in MaterialService; add Color/Normal/Roughness
   maps to it, then re-run `GarageSetup.apply(garage)` — every part with that slot picks it
   up. (Empty variants render flat, so only create the ones you will texture.)

**C. Play-time wiring** — the `GarageRuntime` Script does this on server start (attributes on
the Script: `GarageName`, `Lighting`, `LightingPreset` = `"showroom"` | `"night"`,
`HeroCars` = false to park every show car): pivot, `GarageSetup.apply` (minus fidelity),
signs (if not saved in the place), prompts + `GaragePrompts.listen`, lighting.
6. Hook your game into the prompts (server):
   ```lua
   local Prompts = require(game.ReplicatedStorage.Garage.GaragePrompts)
   Prompts.on("Order Coffee", function(player, info) --[[ give a coffee ]] end)
   ```
   Actions without a handler fire `ReplicatedStorage.GarageAction:FireClient(player, action,
   propName, propDef)`, so a LocalScript can open the matching shop / menu.
7. Player cars (server):
   ```lua
   local V = require(game.ReplicatedStorage.Garage.GarageVehicles)
   local pad = V.freePad(garage)                  -- ANC_CarSpawn_* with no car on it
   if pad then V.placeCar(garage, carModel, pad.name) end   -- car pivot must face its nose
   V.setHeroCar(garage, "PRP_Exhaust_HeroSupercarLime_01", false)   -- free the dyno for players
   local route = V.exitRoute(garage, pad.name)     -- waypoints: pad -> aisle -> track exit -> gate
   ```

**D. Stage 4 playtest checklist (please report back)**
- [ ] `report.unmatched` is empty and `report.fidelityFailed` is 0 (Edit mode).
- [ ] Every sign reads the right way round and sharp from the floor: wing boards over the
      5 showrooms, "MAIN GARAGE LOBBY" when looking back from each wing, wing titles on the
      far walls, section signs over the displays, track-exit signs, parts shop / lounge.
- [ ] Hanging arrow boards point at the right wings from both sides; a tall car / truck
      passes under them (bottom at 26).
- [ ] Neon edges glow (Bloom) but text isn't washed out; tune `GarageSigns.build(garage,
      { brightness = 1.2 })` or the preset's bloom if needed.
- [ ] Walk up to: a wheel rack ("Browse Rims"), the cafe bar ("Order Coffee"), the bumper
      stand ("Inspect Front Bumper"), the dyno console ("Run Dyno Pull": beacon flashes and
      the dyno car shakes for 8 s), a spawn-pad lift ("Customize Car"). One prompt at a
      time, at a comfortable height.
- [ ] Spawn a car on each teal-bracketed pad (`V.placeCar`): it sits on the lift deck, nose
      to the aisle, and drives off the lift, up the aisle and out a track exit to the gate.
- [ ] Hide the dyno hero car, drive a car through the East bay door onto the rollers: the
      fence's open end lets you in, the operator gate is by the console. Same for the
      alignment rack through the West bay door.
- [ ] Window-tint station (Paint), roll-cage display + jig (Engine) don't block walkways.
- [ ] Avatars and cars don't snag on lifts, racks, shelving, the dyno or show cars (they
      collide with the simple `COL_*` boxes; ramps stay drivable).
- [ ] Lighting: interior is bright and even (no black corners), the floor shows soft
      reflections with Technology = Future; note FPS with the 124 fixture lights (try
      `GarageLighting.addFixtures(garage, { shadows = false })` — the default — or fewer).
- [ ] Anything that feels off (sign size / height, text size, prompt distance, light
      brightness) → tell the next session the sign / prop name and what to change.

## Coordinates cheat sheet

Blender `(x, y, z)` → Roblox `(x, z, −y)`. Roblox −Z (the default "forward") = north = track
side. Origin = lobby centre at floor level. `ANC_TrackLink` = Roblox `(0, 0, −144)` facing −Z.
