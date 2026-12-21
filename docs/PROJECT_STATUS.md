# Project status

## Stationary workshop

- The showroom, garage, 12 bays and five customizable cars are available. All cars are unlocked for testing.
- Driving is disabled by default. See [the switch and Studio tests](../README.md#driving-and-testing).
- The queue handles cancel and disconnect at the deadline through the same handoff as a normal tick.
- A [two-player Studio competition](../README.md#play-a-two-player-round) now runs through selection, customization, reveal, voting, results and return. One stage runs per server.
- [Release plan](SHOWDOWN_RELEASE_PLAN.md) and [playtest guide](PLAYTEST_GUIDE.md).

## Historical notes before the stationary workshop

Updated 2026-12-18. Version 0.7.0.

### Previous status

- **Done:** foundation, three customizable cars, parts, body kits, stance, asset pipeline, and one place
  with the garage lobby, the test track and driving.
- **Also done:** a [developer and playtest toolkit](DEVELOPER_TOOLKIT.md), with tests that play the game
  in Studio. All three cars drive every lift, the dyno, the rack, all three exits and a full lap.
- **New:** the [lobby foundation](LOBBY_FOUNDATION.md). Players arrive in a showroom with a main menu, a
  featured car, and Play Showdown. Quick Play and the arena terminals share one server-side queue (6 to
  12 players). Its Studio tests pass. A formed match is only marked, because matches are Phase 3.
- **Now:** the owner's look at the showroom and menu, on a PC, a phone and a gamepad; then the rest of
  the [Studio checklist](TESTING_STRATEGY.md#studio-checklist-unified-place) and a
  [private playtest](PLAYTEST_GUIDE.md).
- **Next:** [drive the Hoshi RS](DEVELOPMENT_ROADMAP.md#next-milestone-drive-the-hoshi-rs), the last
  piece of the first complete vehicle.
- **Also in progress:** the [garage visual upgrade](superpowers/specs/2026-12-16-garage-visual-upgrade-design.md). The
  Aero wing's detailed models and its floor, wall and roof textures are in the game's lobby, and the Paint,
  Wheels, Engine and Exhaust wings share its surfaces, ceiling and lights, with no change in frame time on a PC
  ([results](superpowers/plans/2026-12-17-garage-rooms.md#results)). The Engine wing now has its own
  detailed models in the lobby too, uploaded and checked in a Studio playtest ([previews](previews/benchmark)).
  The full garage drive test passes (59 of 59). The Wheels wing's models are in the game too; its
  brake sets cast no shadow, which had dropped Studio to 5 fps there. The full drive test passes again after that fix (59 of 59).
- **After that:** phone profiling, then Showdown matches behind the queue.

## First vehicle

| Requirement | State |
| --- | --- |
| Model, orientation and scale | Done |
| Wheel positions | Done |
| Spawning, paint, parts, data, manifest | Done |
| Collision | One box for each car. Tested against walls, cones, lifts and doorways |
| Physics, driving, driving camera | Done, and tested in Studio without internet delay |
| Multiplayer test | Two players pass in Studio on one PC. Not tested over the internet, or with more players |
| Performance targets | Over both; never measured on a phone |

## Waiting for the owner

| Decision | Why it matters |
| --- | --- |
| Check that the cyber cars' normal maps show in Studio | Roblox wants tangents in imported meshes, and the cars' files were exported without them. Studio may add them by itself |
| Publish a private test place, following the [playtest guide](PLAYTEST_GUIDE.md) | The only way to measure on a real phone. The new cars are about 41,000 triangles each, twice the target, and the lobby has about 8,500 parts |
| Import the [cyber cars](VEHICLE_ARCHITECTURE.md#the-cyber-cars) in Studio and upload their textures | Hyperion Zero and Valkyrie GT are modelled, baked and validated, but cannot enter the catalogue without mesh ids |
| [ADR-007](TECHNICAL_ARCHITECTURE.md#adr-007-world-layout-needs-approval-before-phase-3) and [ADR-008](TECHNICAL_ARCHITECTURE.md#adr-008-loaner-vehicles-in-showdown-needs-approval-before-phase-3) | Needed before Showdown, not before driving. ADR-007 also decides whether the queue moves across servers |
| Lobby sounds | Every cue is silent until sounds are made. ElevenLabs can make them, but it spends the owner's credits, and uploading uses the owner's Roblox account |

## Documents

Topics with nothing decided yet have no document.

| Topic | Document |
| --- | --- |
| Game design, economy, monetization | [GDD.md](GDD.md), [MVP_SPECIFICATION.md](MVP_SPECIFICATION.md), [GAMEPLAY_STORYBOARD.md](GAMEPLAY_STORYBOARD.md) |
| Look and references | [ART_DIRECTION.md](ART_DIRECTION.md) |
| Architecture, dependencies, player data, decisions | [TECHNICAL_ARCHITECTURE.md](TECHNICAL_ARCHITECTURE.md) |
| Networking and security | [NETWORKING_SECURITY.md](NETWORKING_SECURITY.md) |
| Vehicles, customization, performance targets | [VEHICLE_ARCHITECTURE.md](VEHICLE_ARCHITECTURE.md) |
| Model requirements and manifest | [VEHICLE_ASSET_SPEC.md](VEHICLE_ASSET_SPEC.md) |
| Blender and Roblox import | [ASSET_PIPELINE.md](ASSET_PIPELINE.md) |
| Garage models, textures and limits | [BLENDER_WORKFLOW.md](BLENDER_WORKFLOW.md), [SUBSTANCE_WORKFLOW.md](SUBSTANCE_WORKFLOW.md), [PERFORMANCE_STANDARDS.md](PERFORMANCE_STANDARDS.md) |
| Daily work, Rojo, Studio MCP, Git, GitHub, Figma | [DEVELOPMENT_WORKFLOW.md](DEVELOPMENT_WORKFLOW.md) |
| Building the place, private playtests, bug hunt | [PLAYTEST_GUIDE.md](PLAYTEST_GUIDE.md) |
| Showroom, main menu, matchmaking queue | [LOBBY_FOUNDATION.md](LOBBY_FOUNDATION.md) |
| Sound cues and audio requirements | [assets/Audio/README.md](../assets/Audio/README.md) |
| Tests and Studio results | [TESTING_STRATEGY.md](TESTING_STRATEGY.md) |
| Developer panel, bug reports, Studio tests, health check | [DEVELOPER_TOOLKIT.md](DEVELOPER_TOOLKIT.md) |
| Plan and risks | [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md) |
| Starting point of this plan | [PROJECT_AUDIT.md](PROJECT_AUDIT.md) |
