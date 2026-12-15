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

## Stage 2 — Structure, glass, catwalks & lanes

**Reads:** `TRS_BearingLine_*` (kind `truss_placeholder`) + `COL_*`, `OPN_*` (kinds
`window`, `storefront`, `track_exit`, `showroom`, `bay_door`), `RES_Mezzanine`, room rects.

- [ ] Lobby roof: shallow-pitch roof (ridge along Y, ≈ 52–56 high) + wing flat roofs; leave
      clerestory/skylight strips (ref 01/03 show daylight). Keep roof a separate collection
      so it can be hidden for top-down screenshots.
- [ ] Steel trusses replacing the 9 placeholder bearing lines (bottom chord on columns,
      web members as simple boxes; ≤ ~600 tris per truss).
- [ ] Light housings: hexagonal ring clusters over the lobby aisle (ref 03/04) + linear
      strip housings in wings. Separate `M_Light_Emissive` slot so Roblox can use Neon or
      SurfaceLight later.
- [ ] Glass partitions in `window` / `storefront` openings (frame + `M_Glass` pane) and the
      paint booth glass shell placeholder (Stage 3 fills it).
- [ ] Roll-up door housings/frames on `track_exit`, `showroom`, `bay_door` openings (door
      curtain open by default; a closed curtain mesh as a separate object for scripting).
- [ ] Mezzanine deck (+18) on `RES_Mezzanine` + stairs + catwalk along one long side,
      railings (simple post + rail boxes).
- [ ] Colour-coded floor lane markings (from `config.LANE_COLORS`): lobby centre → each
      wing door; hazard stripes at track exits; parking slot outlines from `SLOT_*`.
      Use thin decal-like strips 0.05 above the floor, `collide=False`.
- [ ] Budget: ≤ 40k tris total for stages 1–2; no mesh > 20k.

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
