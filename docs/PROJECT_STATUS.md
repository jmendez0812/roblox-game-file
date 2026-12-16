# Project status

Updated 2026-12-15. Version 0.6.0, plus the unified place.

## Now

- **Done:** foundation, three customizable cars, parts, body kits, stance, asset pipeline, and one place
  with the garage lobby, the test track and driving.
- **Now:** the rest of the [Studio checklist](TESTING_STRATEGY.md#studio-checklist-unified-place), then a
  [private playtest](PLAYTEST_GUIDE.md). One player on a PC has spawned and driven every car from the
  lobby to the track.
- **Next:** [drive the Hoshi RS](DEVELOPMENT_ROADMAP.md#next-milestone-drive-the-hoshi-rs), the last
  piece of the first complete vehicle.
- **After that:** phone profiling, then Showdown matches.

## First vehicle

| Requirement | State |
| --- | --- |
| Model, orientation and scale | Done |
| Wheel positions | Done |
| Spawning, paint, parts, data, manifest | Done |
| Collision | A single box for a parked car. Not tested while driving |
| Physics, driving, driving camera | Implemented on `feature/asset-pipeline`; Studio high-latency checks are in progress |
| Multiplayer test | Current driving security pass still needs a two-client Studio run; the 3G single-client run covers reset/exit handoff |
| Performance targets | Over both; never measured on a phone |

## Waiting for the owner

| Decision | Why it matters |
| --- | --- |
| Publish a private test place, following the [playtest guide](PLAYTEST_GUIDE.md) | The only way to measure on a real phone. The new cars are about 41,000 triangles each, twice the target, and the lobby has about 8,500 parts |
| Import the [cyber cars](VEHICLE_ARCHITECTURE.md#the-cyber-cars) in Studio and upload their textures | Hyperion Zero and Valkyrie GT are modelled, baked and validated, but cannot enter the catalogue without mesh ids |
| [ADR-007](TECHNICAL_ARCHITECTURE.md#adr-007-world-layout-needs-approval-before-phase-3) and [ADR-008](TECHNICAL_ARCHITECTURE.md#adr-008-loaner-vehicles-in-showdown-needs-approval-before-phase-3) | Needed before Showdown, not before driving |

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
| Daily work, Git, GitHub, Figma | [DEVELOPMENT_WORKFLOW.md](DEVELOPMENT_WORKFLOW.md) |
| Building the place, private playtests, bug hunt | [PLAYTEST_GUIDE.md](PLAYTEST_GUIDE.md) |
| Tests and Studio results | [TESTING_STRATEGY.md](TESTING_STRATEGY.md) |
| Plan and risks | [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md) |
| Starting point of this plan | [PROJECT_AUDIT.md](PROJECT_AUDIT.md) |
