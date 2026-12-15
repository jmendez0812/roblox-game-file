# Build stages — roadmap & acceptance criteria

Each stage is a module in `garage_kit/stages/` returning a `Plan`. Stages are cumulative:
`--stage 3` builds 1 + 2 + 3. Later stages **read markers/boxes from earlier stages** for
placement instead of re-typing coordinates. Visual direction: `docs/reference/01..04`.

---

## Stage 1 — Shell & Layout ✅

**Scope:** footprint, floor slabs, outer/inner walls with door/bay/window openings, lobby
column grid, placeholder truss bearing lines, entry concourse, track connection apron +
gate, alignment pivot, markers.

**Generated (≈ 2.1k tris, 65 meshes):**
- `S1_Floors` — 10 slabs (polished concrete lobby, epoxy wings, tile concourse, asphalt apron)
- `S1_Walls` — 18 walls, 33 openings (3 track exits, 2 service bay doors, 5 showrooms,
  12 walk doors, 2 entries, 7 windows, 2 storefronts — see `OPN_*` markers)
- `S1_Structure` — 22 lobby columns (2×2×42), 9 bearing lines on the 24-stud grid
- `S1_TrackLink` — gate posts, gantry (96 clear wide × 24 clear high), threshold + guide line
- `S1_Root` — `ROOT_Pivot`
- `S1_Markers` — anchors, opening markers, zones, 14 car slots, mezzanine reserve

**Acceptance (owner, in Studio):**
- [ ] Import `exports/stage1/garage_stage1.glb` (or build the Part blockout) and confirm scale.
- [ ] Align to the track with `GarageAlign.alignToTrack` — the gate meets the road cleanly.
- [ ] Walk + drive: doors feel right for R15 avatars, cars clear the track exits (28 × 20).
- [ ] Note any room that should be bigger/smaller → edit `garage_kit/layout.py`.

---

## Stage 2 — Structure, glass, catwalks & lanes ✅

**Reads:** `TRS_BearingLine_*` (kind `truss_placeholder`) + `COL_*`, `OPN_*` (kinds
`window`, `storefront`, `entry`, `track_exit`, `showroom`, `bay_door`), `RES_Mezzanine`,
`SLOT_*`, room rects and resolved walls (via `stages/s2_site.py`). Nothing re-types a
Stage 1 coordinate. Code: `stages/stage2_structure.py` → `s2_roof`, `s2_lights`,
`s2_glazing`, `s2_doors`, `s2_mezzanine`, `s2_floor`.

- [x] Lobby roof: gable along Y (eaves 44 → ridge 54, 2-stud overhangs), two glazed
      skylight strips either side of the ridge, gable/eave infill to the walls; flat roofs
      over every wing + front rooms (`ROF_*`, own `S2_Roof` collection so it can be hidden).
- [x] 9 open-web steel trusses replacing the placeholders (bottom chord, sloped top chords,
      king post, verticals + Pratt diagonals, ~340 tris each) + purlins every 8 studs whose
      tops sit flush under the deck (`TRS_Lobby_*`).
- [x] Lights: honeycomb hex clusters (alternating 7-ring "flower" and 3-ring "trio") hung on
      cables from each inner truss down the drive aisle at Z 33; strip lights over all 14
      `SLOT_*`; linear fixtures in wings/front rooms, hex singles in the Paint wing. Every
      fixture = dark `_Frame` + `_Diffuser` in `M_Light_Emissive` (Neon, collide off).
- [x] Glazing: every `window`/`storefront`/`entry` opening gets mullions (max pane 8),
      a transom for tall openings and `M_Glass` panes (Transparency 0.65); entries keep an
      open doorway. Paint booth glass shell (28 × 32 × 16) in the Paint wing's NW corner +
      `RES_PaintBooth` for Stage 3.
- [x] Roll-up doors on 3 track exits, 5 showrooms, 2 bay doors: steel guides, chamfered coil
      housing above the head, slatted curtain + bottom bar. Curtain rests partly raised
      (track exits 70 %, bay doors 50 %, showrooms fully open); `GarageLayout.doors` +
      `GarageDoors.luau` move it between open / rest / closed.
- [x] Mezzanine deck +18 over `RES_Mezzanine` (notched around columns), front beam + posts,
      observation glass in the middle of the railing, east catwalk to the track wall on
      knee brackets, steel stair with floating treads, railings with mid-rail + toe board.
- [x] Floor paint (0–0.05 above the slab, collide off, no bottoms → no z-fighting): one
      filleted lane per wing (`config.LANE_MATERIALS`) from the Entry Concourse through the
      lobby to its showroom door with an arrow head; yellow/black 45° hazard stripes inside
      track exits, bay doors and at the stair foot; white outlines around the 14 slots;
      aisle arrows toward the track exits.
- [x] Budget: ~24k tris for stages 1–2 (≤ 40k), largest mesh ~1.8k (≤ 20k). Validator now
      checks every convex prism against every solid (sweep-and-prune + SAT).

**Acceptance:** `python tools/validate.py --stage 2` OK (zero overlaps), `pytest` green
(`tests/test_stage2.py`), headless build + `--render iso,top,cutaway,interior`, plan
`docs/plans/stage2_plan.svg` shows lanes, mezzanine, stair, glazing and doors.

## Stage 3 — Bay architecture & props ✅

**Reads:** rooms' inner faces, `OPN_*` (doors + windows), `SLOT_*`, `RES_PaintBooth`,
`ANC_LobbyCenter`, `ANC_PlayerSpawn`, `LNE_*` lanes, `STR_Mezz_Stringers` and every Stage 1/2
solid. Nothing in `garage_kit/stages/s3_*.py` types a world coordinate.

**How it places things** (`s3_site.Site3`):
- Builds `CLR_*` clearance zones (Markers, kind `clearance`, group `S3_Markers`): in front of
  every door on both sides (depth per kind, `config.CLEARANCE["door_depth"]`), straight
  walk-throughs between facing doors in wings/concourse rooms, each slot's drive-out path to
  the aisle, the side walkways behind the slots, the spawn pad, the paint booth door + car bay
  and the stair foot. Zones block props up to head height (8 studs).
- Lanes are blocked 1.5 studs either side (`CLEARANCE["lane"]`); window fronts are kept clear
  above their sill for 3 studs.
- `fill_wall` lines a wall face with modules (back to the wall), skipping anything blocked;
  `place_near` finds the closest free spot to a target; `place_in_line` puts a drive-on prop
  centred on an exterior bay door, just past its clearance zone, front toward the door.

- [x] Lobby: two-post lifts (posts outside the car track, drive-over plate) and scissor
      lifts alternating on all 14 `SLOT_*`; tool chests / air compressor carts / diagnostic
      carts in the gaps between slots (wall side); concierge + tuning island with screen
      totem and hex halo on `ANC_LobbyCenter` (prompt "Open Tuning Menu").
- [x] Paint: booth fit-out sized from `RES_PaintBooth` (downdraft grates beside the car bay,
      filter ceiling, angled light-bank housings, plenum, duct + fan to the roof), spray-gun /
      hose rack inside; vinyl wrap roll racks, colour-swatch walls, head/tail-light display
      stands, wrap plotter table.
- [x] Wheels: 3-tier wheel racks (chrome / black / bronze rims), 2-tier tyre racks, tyre
      stacks, brake rotor + caliper boards, tyre changer + wheel balancer, 4-post alignment
      rack in line with the West_Outer bay door.
- [x] Engine: V8 blocks on pallets + an engine stand, coilover pegboards, bucket-seat
      displays, steering-wheel boards, heavy-duty workbenches, tool chests.
- [x] Aero: 10 × 4 × 12 pallet shelving in two stock mixes (front bumpers, rear diffusers,
      side skirts, carbon hood stacks, widebody flares, GT wing), fender-flare wall boards,
      front-bumper inspection stand (prompt "Inspect Front Bumper"), fab bench.
- [x] Exhaust/Dyno: chassis dyno bay in line with the East_Outer bay door (diamond-plate
      platform + ramp, recessed well, twin chrome rollers on bearing blocks), dyno console
      (prompt "Run Dyno Pull"), cooling fan, ceiling extraction reel; header/exhaust/muffler
      and turbo/intake pegboards; tool chests + bench.
- [x] South: parts shop (behind-counter shelving, checkout desk "Open Parts Catalog", glass
      display counters), welcome desk ("Garage Info") + info kiosk ("Garage Map") beside the
      spawn, lounge & cafe (back counter with espresso machines, bar counter "Order Coffee"
      + stools, vending machines, cafe table sets, sofa).
- [x] Instancing: 173 props from 49 `PropDef`s → 263 shared meshes (~15k unique tris,
      ~73k rendered prop tris). Blender: one Empty per instance parenting linked
      duplicates; the .glb stores each mesh once.
- [x] Checker: prop parts are in the SAT overlap test (vs walls, Stage 2 detail and each
      other); new clearance check (`find_clearance_violations`); prop metadata (materials,
      collision, names, yaw) validated.
- [x] Luau: `GarageLayout.props` (pivot, yaw, AABB proxy, prompt/slot/door) +
      `GarageLayout.clearances`; `GarageProps.luau` (defs as Part lists);
      `GarageBlockout.build{ props = "proxy" | "detail" | "none", clearances = true }`.
- [x] Deferred to Stage 4 (done there): window-tint station, roll-cage frames, dyno safety fence.

**Acceptance:** `python tools/validate.py --stage 3` OK (zero overlaps, zero clearance
violations), `pytest` green (`tests/test_stage3.py`), headless build +
`--render iso,top,cutaway,interior`, plan `docs/plans/stage3_plan.svg` shows the props
and the dashed-green clearance zones.

## Stage 4 — Signage, hero cars, deferred props, collision & Studio wiring ✅

**Reads:** the cumulative Stage 1–3 plan only (`s4_site.Site4(prev)` = `Site3` + an exact SAT
index of every earlier solid, Stage 3 `CLR_*` zones and `LNE_*` lanes kept as blockers):
`OPN_*` openings, `SLOT_*`, room inner faces, `TRS_Lobby_*` trusses, `DOR_*` frame tops,
`LGT_*` fixtures, the `DynoBay` / `AlignmentRack` / lift props. No world coordinate is typed
in `garage_kit/stages/s4_*.py`.

- [x] **Deferred Stage 3 props** (`s4_stations.py`), placed with `Site4.place_near_fine` so
      they keep every clearance zone and lane: window-tint station in Paint (film cutting
      table "Choose Window Tint", glass test-pane rack with 50/35/20/5 % panes "Compare Tint
      Shades", heat-gun / squeegee cart "Apply Window Tint"); roll-cage display plinth
      ("Inspect Roll Cage") + cage jig ("Order Custom Cage") in Engine (mitred tube
      polylines); dyno safety fence (`DynoFence22`, yellow railing + see-through mesh panels)
      on three sides of the dyno with the drive-in end toward the East bay door left open
      and an operator gate at the console.
- [x] **Signage** (`s4_signs.py`, group `S4_Signage`): 75 sign texts. Every sign = dark
      steel `SGN_*_Frame` + dark `SGN_*_Face` panel + Neon LED edge `SGN_*_Glow` (wing
      colour) (+ Neon `SGN_*_Arrow` plates) as meshes; the TEXT is a `SignSpec` exported to
      `GarageLayout.signs` and drawn by a SurfaceGui (`GarageSigns.luau`) so it is razor sharp
      and editable. 5 wing name boards over the showrooms (lobby side, "SHOWROOM" sub-line) +
      "MAIN GARAGE LOBBY" on their wing side, walk-door labels, 5 wing title boards on the far
      walls, 30 section signs over the wall displays (WHEELS & RIMS, BRAKES & ROTORS, WRAP
      FILMS, COILOVERS, TURBO & INTAKE ...), concourse / parts shop / lounge / track-exit zone
      signs, a facade sign, and 8 double-sided hanging arrow boards on the lobby trusses
      (← WHEELS & TIRES, AERO & BODY KITS →, TRACK EXITS ↑ ...; bottom at +26, above the
      22-stud vehicle clearance, clear of the hex lights).
- [x] **Hero cars + spawn pads** (`s4_cars.py`): 4 silhouettes (widebody coupe, GT track car
      with wing, tuner sedan with ducktail, supercar with raised fenders) × paints, built as
      convex-prism PropDefs (body / glass / tyres / rims / lights / carbon trim, ≤ 230 tris
      per piece); settled exactly onto 4 lobby lifts (2nd + 5th slot per side), the
      alignment rack and the dyno rollers (rear axle over the roller well). Props carry
      `hero = removable`. Every other slot (10) gets `ANC_CarSpawn_<slot>` (deck height,
      nose to the aisle), teal floor brackets `MRK_CarSpawn_*` and a "CAR SPAWN NN" floor
      label; the validator proves a 7 × 16 × 5 car envelope is free above each.
- [x] **Prompts** (`s4_prompts.py`): 136 props carry `prompt` (ActionText) +
      `prompt_object` (ObjectText) — Browse Rims / Tires / Wraps / Body Kits ..., Customize
      Car (spawn-pad lifts only), Inspect <hero car>, Run Wheel Alignment, plus the Stage 3
      ones. Stage 3 props are tagged through `Plan.prop_updates`, so `--stage 3` is unchanged.
- [x] **Collision proxies** (`s4_collision.py`): 40 prop defs (lifts, racks, shelving,
      dyno, alignment rack, cars, cages, fence, booth ...) get a few merged boxes + exact
      ramp wedges (≤ 480 tris, drive-through gaps kept) → `COL_<Room>_<Def>_NN` child mesh
      per instance (126, hidden in renders, `PM_<Def>_COL` shared) + `GarageProps.collision`.
- [x] **Studio automation** (`roblox/src`): `GarageSetup` (materials / Glass 0.65 / Neon /
      CanCollide / CollisionFidelity / MaterialVariants / prop attributes from the
      generated `GarageMeshMap`), `GarageSigns`, `GaragePrompts` (+ server dispatch, dyno
      pull demo, `GarageAction` RemoteEvent), `GarageLighting` (preset + 124 SurfaceLights on
      the fixtures), `GarageVehicles` (pads, placeCar, hero show/hide, exit route), server
      `GarageRuntime.server.luau`; Rojo maps ServerScriptService + Lighting.Technology.
- [x] **Checks:** `find_stage4_issues` (sign kinds / faces / orthonormal axes, hanging boards
      ≥ vehicle clearance, no Stage 4 solid in an opening, CLR zone or lane, free spawn
      envelopes, one hero-or-pad per slot, proxies inside their prop and ≤ 600 tris) on top
      of the SAT overlap + clearance checks; `tests/test_stage4.py`; Luau compile + runtime
      smoke test against a Roblox API mock (`tests/test_luau_runtime.py`).
- [ ] Later (not in this stage): LODs for heavy props, small detail pass (bollards, cable
      trays, panel seams, floor drains), texture maps for the MaterialVariants (the hook-up
      exists: `GarageSetup.createMaterialVariants`), a player-car customisation UI behind the
      `GarageAction` RemoteEvent.

**Acceptance:** `python tools/validate.py --stage 4` OK, `pytest` green (Stages 1–4 + Luau),
headless build `--stage 4 --render iso,top,cutaway,interior`, `docs/plans/stage4_plan.svg`
shows signs, hanging boards and spawn pads; Stages 1–3 build and validate unchanged.
