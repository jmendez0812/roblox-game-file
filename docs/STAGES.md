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

## Stage 3 — Bay architecture & props

**Reads:** `ZONE_*` (room volumes), `SLOT_*`, `OPN_*`.

- [ ] Wheels/Tires/Brakes: wall rim racks, tire stacks, tire machine + balancer blocks,
      alignment/service bay pit near the West_Outer bay door.
- [ ] Paint/Wraps/Lights/Tint: paint booth (glass + extraction ceiling), swatch wall,
      wrap roll racks, light display wall, tint station.
- [ ] Suspension/Engine/Interiors: engine stands, coilover/suspension wall, seat/wheel
      displays, roll-cage frames, workbenches.
- [ ] Aero/Bumpers/Spoilers/Body kits: heavy shelving with bumpers/hoods/wings,
      widebody fender wall, fabrication table (ref 04).
- [ ] Exhaust/Induction/Dyno: pegboard exhaust wall, turbo/intake display, dyno rollers
      pit + control desk + safety fence (near East_Outer bay door).
- [ ] Lobby: 2-post lifts / turntables on `SLOT_*`, lounge island, kiosks, vending.
- [ ] Parts shop counter + shelving; lounge seating.
- [ ] Props are modular, grid-snapped, instanced where repeated (Blender collection
      instances → one mesh asset in Roblox + many copies).

## Stage 4 — Signage, detail, LOD, collision & Studio polish

- [ ] Sign boards per wing (frames as meshes; text via Roblox SurfaceGui/Decal so it's
      editable — names from `Room.name`) + directional hanging signs (ref 03).
- [ ] Detail pass: bollards, toolboxes, cable trays, wall panel seams, floor drains.
- [ ] LODs for heavy props; simplified collision meshes (`*_COL`) with `CollisionFidelity`.
- [ ] Texture/material pass: MaterialVariants named after `M_*` slots; trim sheets.
- [ ] Studio lighting guide: Future lighting, Atmosphere, emissive housings → SurfaceLights,
      performance checklist (StreamingEnabled, part counts, draw calls).
