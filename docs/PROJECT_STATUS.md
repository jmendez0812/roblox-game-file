# Project status

Updated 2026-12-15. Version 0.5.0, plus the asset pipeline.

## Now

- **Done:** foundation, garage, one customizable car, parts, body kits, stance, asset pipeline.
- **Next:** [drive the Hoshi RS](DEVELOPMENT_ROADMAP.md#next-milestone-drive-the-hoshi-rs), the last
  piece of the first complete vehicle.
- **After that:** phone profiling, then a larger garage, then Showdown matches.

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
| When to add the Solvane GT and Boulderjack 4x4 to the game | Their meshes are uploaded. [Adding them](VEHICLE_ARCHITECTURE.md#cars-waiting-to-be-added) changes files the driving work also changes. Each is about 41,000 triangles, twice the target |
| Create a private GitHub repository | The project has no backup |
| Publish a private test place | The only way to measure on a real phone |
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
| Tests and Studio results | [TESTING_STRATEGY.md](TESTING_STRATEGY.md) |
| Plan and risks | [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md) |
| Starting point of this plan | [PROJECT_AUDIT.md](PROJECT_AUDIT.md) |
