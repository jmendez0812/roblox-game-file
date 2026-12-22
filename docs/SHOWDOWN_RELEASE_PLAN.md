# Automotive Showdown · first release without driving

**Goal** — Players can walk into a car show, build a car they care about, compete on style and come back to their saved builds. Once the game works, adding another car should be an art task with a repeatable import checklist.

**Phase 2** — [Play the competition with two Studio clients](../README.md#play-a-two-player-round). The first version alternates Clean Build and Midnight Street Racing, offers all five loaners and collects ratings after each car. Results are unranked. The reveal uses a rotating viewport. Solo practice, a full physical stage and persistence remain future work.

**Implementation update** — The phase 0 queue and garage fixes and the phase 1 stationary workshop are implemented on `codex/stationary-showdown`. See [Studio results](TESTING_STRATEGY.md#stationary-release-checks) and [driving configuration](../README.md#driving-and-testing). The findings and verification record below describe the pre-change build. Real device baselines remain open.

**Audit baseline** — [GitHub main at 3e7a3e7](https://github.com/jmendez0812/roblox-game-file/tree/3e7a3e70d2d285c8b4d46ff6dd06ecf64e8bcaa1), verified against the remote. Paths below refer to that revision. The original checkout, `feature/asset-pipeline` at `d0c630c`, lacks 74 commits from main and has one unique documentation commit. Start implementation on a fresh branch from main. Carry this plan and relevant verification notes forward. Leave existing worktrees alone.

## What the player should experience

1. **Arrive.** See a featured build up close with two clear choices, **Play Showdown** and **My Garage**. Walking, friends, collection and settings remain available. Hide unfinished store and ranking screens.
2. **Queue or practice.** Both Play and the arena terminals enter the same queue. Show the real count, minimum and countdown, or “Next round” while the stage is busy. Let players hide the panel, customize while waiting and cancel from anywhere. A solo player can immediately practice a theme and see a photo reveal.
3. **Build.** Reveal the theme before car selection. Lend eligible cars equally. Start with Clean Build and Midnight Street using one stage. Give everyone the same parts and five minutes initially. Paint, wheels, stance and fitted parts stay available from the bay. A visible Apply button and saved-state indicator explain what will be judged.
4. **Show.** Lock the last confirmed build. Put each entry on the same turntable, with the same camera time and lighting. Hide names until results. Show each group of up to six, then rate the group using thumbnail reminders.
5. **Return.** Show the podium, score breakdown and each player's car. Offer Save Build for eligible owned cars, Play Again and Back to Lobby. Keep loaners and competition edits separate from personal builds.

**Recommended scope for the first playable build** — One Roblox place, one active round per server, a waiting queue and separate studio bays. Reuse the current showroom and workshop. Start with four players for a scored round, target six and cap at six until testing justifies twelve. Use two for developer tests. Solo practice gives no competitive rewards. These are proposals for ADR-007 and ADR-008 and queue tuning, not changes already made. Revisit cross-server matching if launch tests show too few players per server. Defer racing, Car Meet as a separate mode, purchases, global rankings, part budgets and more rooms.

## What I found

| Priority | Evidence on main | What to do |
| --- | --- | --- |
| Critical | `src/server/Services/MatchHandoff.luau` assigns an ID, displays Match Found for six seconds and clears it. No playable match follows. | Keep the current queue and replace the timer with a real round owner. |
| Critical | `MatchmakingService.leave` and its `PlayerRemoving` handler call `QueueRules.update` and discard the returned roster. The normal update loop handles it. | Route all advancement through one handler that consumes the roster exactly once. Add the regression below. |
| High | `GameConfig.match` allows two, while `matchmaking` needs six, targets ten and caps at twelve. The fill timers are 30 and 8 seconds. Only this server's players count. | Define what starts a round, what keeps one alive and what happens during low traffic. Show the live values everywhere. |
| High | `VehicleService.setBuild` validates a build and applies it to the live model. `CustomizationController` previews locally and submits only on confirmation. No match state owns a locked entry. | Store the accepted build as server data. Check round, owner, phase, deadline, theme and slots on every change. Never judge client previews. |
| High | Both bootstraps start driving. Vehicle spawn, return and despawn call `DrivingService`. The place build and garage alignment depend on the track. | Separate stationary display from optional driving before changing the map. |
| High | `ProfileService` starts from zero each session. `PlaytestConfig.unlockAllVehicles` is true. `VehicleAccess` otherwise permits starters only. The starter is ineligible for Off-Road King. | Introduce explicit match loaners and real ownership. Skip themes with no suitable cars. Keep rewards disabled until saves work. |
| High | Five vehicles and 75 part model files ship. The vehicle tool tracks three manifests and exports a GLB. The game assembler expects mesh metadata, Roblox IDs, catalogue entries and rigs. | Build the missing conversion and registration step. Test a sixth vehicle before committing to a production batch. |
| Medium | `CustomizationController.onGarageAction` handles Customize Car and shows “not open yet” for other actions. Lobby sounds are placeholders. | Wire useful stations directly to their tabs, remove inactive prompts and add a small set of sound cues. |
| Medium | `docs/PROJECT_STATUS.md` still describes three cars and pending cyber uploads. The five catalogue entries, models and texture IDs are already present. The old roadmap still prioritizes driving. | Align status, roadmap, asset guide and test matrix with the actual build. Verify textures visually before declaring either cyber car finished. |

### Reproduced queue failure

Using the real `QueueRules` and default settings in Lune, join seven solo players at second 0 and start the countdown. At second 30 remove one, then run the same update the leave handler runs. It returns six players and removes all six from the queue. The next tick returns nothing. The service currently ignores that first return, so those players can still see Queued with no roster left to start.

Test both Cancel and disconnect at the boundary. Expect one handoff of six, zero stranded status attributes, and no second handoff. Repeat with six dropping to five and expect no handoff. In the new service, keep waiting players queued until the stage is reserved. If setup fails, restore their original order and party grouping. Handle an expired timer with an unfillable party combination without showing a permanent zero.

## Build order and completion tests

Each row is a milestone. Finish the completion test before expanding its scope. Start a single reference camera and a sample car early, then apply the approved look across the rest of the game.

| Step | Work | Completion test |
| --- | --- | --- |
| 0 · Reproducible baseline | Start from main. Resolve the generated garage file differences below. Add game checks alongside garage CI. Fix the queue boundary case. Capture identical before views on desktop and phone. | A fresh checkout builds the place, regenerates matching garage files and passes the queue regression tests. |
| 1 · Stationary workshop | Disable driving by default, keep a separate development configuration and preserve the driving tests. Replace track-facing navigation with show and workshop routes. | All five cars spawn parked, customize, return to their bay and despawn. No seat, drive prompt, HUD, accessible track exit or working driving command. Walking and camera restore after reset and travel. |
| 2 · First complete round | Connect the queue to a server round with one theme, two existing cars, two testers, a short test clock, voting, results and cleanup. Use temporary scenery. | Two clients finish three consecutive rounds without restarting. A third can practice or wait, then join the next round. A disconnect or failed setup returns everyone safely. |
| 3 · Visual benchmark | Finish one menu shot, one working bay and the shared reveal stage. Review white, dark and saturated cars on real hardware. | The car is readable from first frame through results. No clipped controls or blown-out paint. Record frame times before duplicating assets. |
| 4 · Repeatable car import | Connect the existing Blender tools and Roblox assembler using one vehicle package. Prove it with a new external model and a revision. | A sixth car appears in practice, selection, competition and results with no handwritten gameplay edits. Reimport preserves its ID and the original five. |
| 5 · Full playable map and loop | Apply the benchmark, connect department prompts, add the second theme, finalize timings, queue feedback, audio, party and inactivity handling. | Four to six players can complete a round unaided on desktop and touch. Waiting players know when they play next. Evaluate twelve separately. |
| 6 · Saves and release checks | Persist builds, settings, ownership and results. Review playtest switches, reward rules and production access. Run a private published test before a public release. | Rejoining restores the right car and paint. Repeating a result cannot duplicate rewards. A failed load cannot overwrite an existing profile. All release checks below pass. |

## The map and graphics

### Phase 3 first pass

The menu now looks across a metal turntable toward a glazed skyline at dusk. Cyan and violet strips mark the edges of the room. The orange Hoshi RS is a display copy. Player builds keep their own paint. The ten indoor bays have numbered signs and paired inspection lights.

The reveal, ballot and results use the same persistent showroom. Each client temporarily replaces the display copy with the server's locked entry. The camera reserves space for the ballot and scales with the car. Reduced motion holds a three-quarter view. During these shots, the client hides avatars and restores them on exit.

To revise the set, edit `scripts/blockouts/Showroom.luau` or `scripts/blockouts/GarageLobby.luau`, run `lune run scripts/build-blockouts`, then `lune run scripts/build-place`. Tune the shared showroom preset in `roblox/src/shared/GarageLighting.luau`. Compare the same car in the editor, reveal and vote before changing exposure. Check both low and high graphics quality.

### Phase 3 workshop pass

The walking lobby has Showdown and Tuner Shop kiosks. The garage reuses the existing Painter floor maps, with five rolling counters and individual task lights. Practice orders group cosmetic changes by department, show the pending build locally, and submit one normal validated build on return. The inventory tablet tracks the route. The server checks pickup distance and attaches one visible case per department. Install all submits the draft to the server, which verifies the required cases and runs the lift before committing the build. The route display and preview remain local. Practice cases have no economic value.

Run `lune run scripts/studio-test lobby.shoprun` to verify a practice order and `lune run scripts/studio-test multi.round` for competition. All twelve bays have owner and vehicle signs, paint accents and portable equipment while occupied. Clients render the held tablet and mechanic poses from character attributes. Remaining work includes themed backdrops and the phone and six-player performance pass below.

### Phase 3.1 hydraulic service

The stationary server fits a two-post rig to each generated parking marker. It removes only overlapping decorative lift props in the running game. The legacy driving build keeps its original lift props. Each active car retains its anchored root and welded assembly. The server moves the carriage and vehicle together relative to the bay marker and restores collision after the landing area clears.

Adjust heights, travel speed, automatic return time, work duration and attachment names in `src/shared/Config/ServicePlan.luau`. Each order visits every changed body slot, one representative front wheel and one rear suspension station when selected, and the exhaust mount when needed. One successful commit applies the full set. A cancellation or interrupted session resets to the parked transform immediately. The E prompt checks the owning player and distance independently of its client visibility.

Run the four stationary suites separately with `lune run scripts/studio-test` followed by `parked`, `lobby.shoprun`, `multi.lifts` or `multi.round`. The dedicated lift session disconnects its second simulated player as its last test.

### Original reference and target

The existing [phone menu](https://github.com/jmendez0812/roblox-game-file/blob/3e7a3e7/docs/previews/lobby/09-phone-main-menu.jpg) predates the latest lighting change. I also reviewed the local graphics-pass captures `after-showroom-menu-view.jpg` and `after-garage.jpg`. The newer showroom is brighter. The white hood loses detail, the cyan ring dominates, and the arena door sits directly behind a small car. In the garage, nearby floor stripes, overhead signs and track exits compete for attention. Recheck these observations in a live build before making a full art pass.

**Proposed look** — A premium motorsport workshop on show night. Keep the existing steel roof structure, skylights and detailed equipment. Use pale concrete, brushed metal, charcoal and warm-white work lights. Reserve blue for interactions and one small color per department for orientation.

| View | Layout and interaction | Art acceptance test |
| --- | --- | --- |
| Arrival | Rotate the menu camera away from the arena door. Place the featured car to the right of the actions, with a paneled backdrop, workshop glazing and a glimpse of the stage. Move profile details into a small expandable area. | Start around 40–50% of screen width for the car, versus roughly 17% in the local wide capture. Fit by vehicle bounds and available screen area. Hood, wheels and roof stay clear of phone controls throughout rotation. |
| Walking lobby | Put the arena terminal and workshop entrance in the first sightline. Show live queue status above the arena, with a winner display after the first round. Make the lounge an overlook. | A first-time player can find both destinations in ten seconds without instructions. The menu offers equivalent shortcuts. |
| My Garage | Spawn facing the player's parked car. Give the bay a large number, the owner name and a neutral inspection wall. Use one short walking route with department colors ending at working prompts. Convert track doors to a closed service backdrop or a view into the show hall. | Wheels, Aero, Paint, Suspension and Exhaust open the relevant controls when supported. No forced walking during a timed round. No prompts for unavailable features. |
| Reveal and results | Use a shared stage design with a fixed camera path, neutral key light, wide rim light, soft contact shadows and a replaceable theme backdrop. Reuse it for photo mode and the podium. | Black paint separates from the wall, white retains panel lines, wheels touch the floor and paint matches the editor. Reduced motion uses a fixed three-quarter view. |

Start in `scripts/blockouts/Showroom.luau` and `roblox/src/shared/GarageLighting.luau`. Use the same lighting reference and exposure for all entries. Avoid changing global lighting for players still editing elsewhere. Prefer local fixtures and client camera effects. Work from `garage_kit/` for generated layout changes. Rebuild through the blockout scripts. Keep the showroom and workshop independently streamed and reuse existing materials before adding more meshes.

## Implementation notes

### Park cars and preserve driving for later

- Add a server-controlled driving flag, off in the release build. Gate both bootstraps, seat creation, driving inputs, camera, HUD, track service and developer shortcuts. Bind `LeaveVehicle` and `ResetVehicle` to the existing `RemoteRegistry.refuseUnbound` fallback when off. Publication asserts that every declared remote has a handler.
- Extract placement and return-to-bay behavior in `VehicleService`. Keep the anchored root, welded cosmetic parts, attachments, `VehicleAppearance` and the bay camera. Skip chassis registration and any dependency on driving to move a parked car. Make handling validation conditional for display-only cars. Keep driving fixtures in a separate test profile.
- First close the exits and remove test-drive text. Then decouple `scripts/blockouts/GarageLobby.luau` from `TestTrack.GarageLink` with a fixed garage origin. Update `default.project.json`, `scripts/place/PlaceCheck.luau`, world generation and place tests together before omitting the track. Keep bay clearance and floor checks in both profiles.

### Make a match own its builds

- Use `MatchHandoff.start` to reserve the stage and create a server match ID, roster, phase and end time. Replicate those values to clients. Keep queue admission, travel, respawn, car selection and build submission aware of match membership. Prevent lobby actions from replacing a locked entry.
- Phase order is reveal → select → customize → lock → showcase → vote → results → cleanup. Use `ThemeConfig` and `GameConfig` for timing. Retain the most recent accepted build on the server. Warn about unapplied edits before the deadline. Default missing selections to an eligible stock car. Reject late edits. Clean up disconnected players and release bays even if a camera or travel request fails.
- Give practice and competition separate bay reservations. Reserve capacity for a round before dequeuing. A client-side preview of the locked build on a common display mount can avoid streaming every competitor into view. Restore controls and camera on every exit, including death and timeouts.
- Score on the server with the existing 1–5 ratings, 40% style, 35% theme and 25% creativity. Average valid ballots per entry. Reject self, duplicate, out-of-phase, wrong-match and out-of-range votes. For the pilot, share tied places and mark the round unranked if any entry has fewer than two valid ballots or fewer than three active competitors remain. A two-client test exercises results with rewards off.
- Version saved data. Store stable IDs, paint, parts and stance, never live models. Revalidate on load, substitute stock if a part retires, preserve the original on a failed load and deduplicate reward writes by match and player. Defer currency spend until recovery and reconnect tests pass.

## How adding a car should work

**Creator experience** — Drop a GLB into one car folder, fill out one short description, review three images and a fit report, import approved assets through Studio, then run one integration action. After that, open the rebuilt place and test. The integration action is proposed work. No scripting should be required per car.

1. **Provide a starter file.** Ship a Blender template with a scale reference, body, glass, trim, one reusable wheel mesh and four wheel markers. Use the project's +Y nose in Blender, −Z in Roblox, ground at zero, centered body and one Blender unit per stud. Mark paint separately. Include optional mount markers for removable bumpers, hood, skirts, spoiler or exhaust.
2. **Support two levels of detail.** A basic competition car gets paint, wheels and tested stance settings. Advanced cars expose only extra slots actually modeled. A fused Meshy model needs separation and material cleanup in Blender before wheel swaps will work. Reject it with a specific checklist or keep it as background scenery. Never fit a second set of wheels over baked ones.
3. **Start from the asset.** Today `tools/asset_pipeline/vehicle.py` rejects a new ID until it exists in `VehicleConfig`. Allow a draft package first. Extend `art/vehicles/<id>/vehicle.json` with stable ID, name, category, source, usage rights, dimensions, paint mapping, wheel centers, fitment tags, stock parts, supported stance and optional slots. Keep approval and asset version history.
4. **Produce the missing data.** Extend `vehicle_pipeline.py` and `blender_worker.py` to emit a compatible per-car assembly manifest alongside the GLB. Generate catalogue and rig records, plus stock part definitions when needed. Reuse `VehicleRigs`, `ModelAssembler`, `ModelContract` and `BuildRules`. Validate IDs, scale, pivot, material names, missing mounts, ride-height clearance and triangle totals before upload. Start with the repo's provisional 20,000 triangles and 25 parts per complete car as warnings.
5. **Keep publishing deliberate.** Review front, side and rear thumbnails. After Studio import, feed the saved place and per-car manifest to `scripts/read-mesh-ids` in merge mode. Check texture IDs and explicitly flag any untextured fallback. Use `scripts/build-models` with the per-car manifest. Stage outputs, validate them, then update the registered catalogue and assets together. Never silently replace unrelated IDs.
6. **Prove it scales.** Backfill the five existing cars without changing their IDs. A clean checkout should be able to validate registered assets without ignored local work files. Add one real Blender car and one cleaned Meshy example when available. Reimport a paint revision and verify a saved build survives. Target under ten minutes of hands-on integration for a compliant asset, excluding modeling, cleanup, rendering and platform processing. Record actual time.

## Verification record

| Check on the main snapshot | Result |
| --- | --- |
| Formatting, lint, Rojo build, sourcemap, type check | Passed. Selene passed separately in the matching clean worktree after fetching its API definitions. |
| `lune run tests/run` and `lune run scripts/build-place` | 151 passed, zero failed. Checked place built with 12 garage bays and all cars unlocked for playtesting. The queue edge case above was a separate reproduction. |
| Garage Python tests and `tools/export_roblox_layout.py --check` | On Windows with Python 3.13, 113 passed, three manifest comparisons failed and 15 skipped because the standalone Luau CLI and compiler were unavailable. Compared with generated output, two lines differ in `GarageDetail.luau` and 25 in `GarageProps.luau`. Examples include rotated boxes and turn plates. Compare Windows and Linux generation and stabilize equivalent rotations before regenerating. A visible defect is unconfirmed. |
| Vehicle `list` and `validate all` | Hoshi is integrated, Solvane and Boulderjack published. Hyperion and Valkyrie report “not started” despite game assets. Validation skips absent manifests and stopped on a missing current processed result for Boulderjack in the clean copy. This does not invalidate its committed model. |
| Vehicle pipeline `selftest` | Passed using Blender 5.3 and a synthetic car in a temporary workspace. A path containing braces initially blocked thumbnail rendering. The test exercised local processing, approval checks and GLB round-trip. It did not publish a car to Roblox. |
| Studio and real devices | Reviewed saved captures and prior results in `docs/TESTING_STRATEGY.md`. No fresh Studio session, live multiplayer round, device profiling or upload during this audit. |

## Release checklist

- [ ] A new player reaches the first visible car edit within 60 seconds without help. A player alone can finish a practice build and view it on stage.
- [ ] Test 1, 2, 4, 6 and overflow players. Exercise a party at the cutoff, cancel at zero, a late join, AFK selection, a reset during reveal and a disconnect during each phase. No duplicated, stranded or overlapping rosters.
- [ ] Capture the same menu, bay, reveal and results shots on desktop and a real low-end phone. Test touch, mouse and gamepad. Target sustained 30 FPS on the reference phone with six entries, measure worst frame times and memory over three rounds, then evaluate twelve. Reduce visible props, overlapping lights and shadows before reducing hero car detail.
- [ ] Track time to first edit, queue waits and cancellations, round completion, votes submitted and voluntary requeues. If the queue often cannot fill, test smaller unranked rounds or cross-server pooling before adding content.
- [ ] Validate save/load, rejoin and failure recovery on a private published build. Verify playtest access, developer commands, car unlocks and rewards with a normal account. Keep purchases hidden.
- [ ] A creator can follow one illustrated car guide from a clean checkout, use a new model, revise it and roll back without editing game scripts.

**First implementation ticket (completed)** — Add the seven-to-six cancellation and disconnect regression tests. Centralize queue advancement, then verify the server hands off each roster once. This can ship independently of the art direction, round size and final car catalogue.
