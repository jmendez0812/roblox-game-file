# Technical architecture

Modules under "Built" exist today. Everything else is the design to build toward.

## Principles

1. The server owns the truth. Clients request, predict and display.
2. Content is data. A new theme, vehicle or part should not need new logic.
3. Rules live in modules without Roblox services, so they can be tested automatically.
4. Modules are created when something needs them.

## Responsibilities

| Server | Client |
| --- | --- |
| Match state, timers, theme choice | Displaying state and countdowns |
| Vehicle spawning and ownership | Driving input |
| Validating builds and budgets | Instant build preview |
| Which car is being showcased | Showcase camera and effects |
| Votes, scores, rewards | Voting interface |
| Profiles, inventory, purchases | Showing balances and prompts |

## Modules

### Built

| Module | Purpose |
| --- | --- |
| `shared/Types` | Types shared by everything |
| `shared/Constants` | Version and protocol numbers |
| `shared/Config/GameConfig` | Match timing, group size, voting weights |
| `shared/Config/VehicleConfig` | Vehicle catalogue |
| `shared/Config/PartConfig` | Part catalogue |
| `shared/Config/SlotConfig` | Name and order of the customization tabs |
| `shared/Config/SuspensionConfig` | Ride height and wheel camber of each stance |
| `shared/Config/ThemeConfig` | Theme catalogue |
| `shared/Config/PaintConfig` | Finishes and the colors offered |
| `shared/Config/ConfigValidator` | Finds configuration mistakes in tests and at startup |
| `shared/Network/RemoteDefinitions` | Every remote and its rate limit |
| `shared/Vehicles/PaintRules` | Validates and cleans a paint request |
| `shared/Vehicles/PartRules` | Which parts fit which vehicle |
| `shared/Vehicles/BuildRules` | Validates and compares whole builds |
| `shared/Vehicles/ModelContract` | Checks vehicle and part models against the contract |
| `shared/Vehicles/VehicleAppearance` | Applies paint and parts; used by the server and by previews |
| `server/ServerBootstrap` | Validates config, starts services, binds handlers, publishes remotes |
| `server/Network/RemoteRegistry` | Creates remotes, limits rates, contains handler errors |
| `server/Network/RateLimiter` | Token bucket |
| `server/Services/VehicleService` | Spawning, garage bays, ownership, builds |
| `client/ClientBootstrap` | Confirms the protocol version, then starts the controllers |
| `client/Network/RemoteClient` | The only path from client code to the server |
| `client/Controllers/VehicleController` | Tracks the player's own car |
| `client/Controllers/CameraController` | Orbit camera for mouse, touch and gamepad |
| `client/Controllers/CustomizationController` | Customization session: preview, confirm, revert |
| `client/UI/Elements`, `Hud` | Interface look, main button |
| `client/UI/CustomizationPanel`, `TabBar`, `PaintPage`, `OptionPage` | Customization panel, its scrolling tab row and its pages |
| `shared/Config/DevToolsConfig` | Switches and limits of the developer toolkit and bug reports |
| `shared/DevTools` | Rules of the toolkit, without Roblox services, so Lune tests them |
| `server/DevTools` | Permissions, developer commands, teleports, reports and their storage |
| `client/DevTools` | The F4 panel, the F6 reporter, the overlay and the visualizers |
| `shared/Config/AudioConfig` | Lobby sound cues; an empty asset id means the sound is not made yet |
| `shared/Matchmaking/QueueRules` | The Showdown queue without Roblox services: joining, parties, countdown, picking a roster |
| `server/Services/MatchmakingService` | The one queue that Quick Play and the arena terminal share; publishes its state as attributes |
| `server/Services/MatchHandoff` | Where a formed match goes. Today it only marks the players; the seam for MatchService or a teleport |
| `server/Services/ProfileService` | Level, Show Coins and record for the profile card. Session only until DataService exists |
| `server/Services/LobbyService` | Showroom spawn, the display-only featured car and travel between showroom and garage |
| `client/Controllers/MatchmakingController` | The client's view of the queue and its only join and leave requests |
| `client/Controllers/LobbyController` | Menu camera, turntable, terminal prompts, travel and where the player is |
| `client/UI/Lobby/Style`, `MainMenu`, `Screens`, `MatchmakingPanel` | The lobby's design system, main menu, secondary screens and matchmaking window |
| `client/UI/UiSounds` | Plays `AudioConfig` cues, silently while a cue has no sound |

`GameConfig` and `ThemeConfig` are validated but nothing plays from them until Phase 3.

### Planned services

| Service | Phase | Depends on |
| --- | --- | --- |
| MatchService | 3 | Nothing. Knows only phases and timers. `MatchHandoff.start` hands it the matched players |
| ShowdownService | 3 | MatchService, VehicleService; VotingService from Phase 4 and EconomyService from Phase 5 |
| VotingService | 4 | Nothing. Validates votes and calculates scores |
| DataService | 5 | DataStoreService |
| PlayerService | 5 | DataService |
| InventoryService, EconomyService | 5 | PlayerService |
| CarMeetService | 6 | VehicleService, VotingService |
| PurchaseService | 7 | EconomyService, InventoryService |

VehicleService applies builds, so the CustomizationService in the original plan is not needed.
Budget checks join `BuildRules` in Phase 3.

There are no circular dependencies. Services start in dependency order.

VehicleService will ask InventoryService about ownership from Phase 5. On the client,
ShowcaseController comes in Phase 4 and driving input in Phase 2B.

## Startup

1. The server validates configuration and stops with a readable list if anything is wrong.
2. Services start and bind their remote handlers.
3. Remotes are published last, so a client can never call one that has no handler.
4. The client waits for the game to load, then compares protocol versions.

## Network communication

Client requests use a `RemoteFunction` that returns `{ ok, value }` or `{ ok, error }`. Server
announcements, such as a phase change, will use `RemoteEvent` from Phase 3. Visible world state
replicates through instances and attributes, not remotes. Details and the remote inventory are
in [NETWORKING_SECURITY.md](NETWORKING_SECURITY.md).

## Vehicle data

A `VehicleDefinition` describes a vehicle type. A `VehicleBuild` describes one customized car
and is what gets saved, sent and voted on. See [VEHICLE_ARCHITECTURE.md](VEHICLE_ARCHITECTURE.md).

## Match state

```
WaitingForPlayers -> Intermission -> ThemeReveal -> VehicleSelection -> Customization

Customization -> Showcase(group 1) -> Voting(group 1)
              -> Showcase(group 2) -> Voting(group 2)   (only if there is a second group)
              -> Results -> Cleanup -> WaitingForPlayers
```

- Only the server changes phase. Clients receive the phase, its end time and public data.
- End times use `workspace:GetServerTimeNow()` so client clocks agree with the server.
- Participants are fixed when Intermission ends. Later joiners spectate.
- Every phase handles a participant leaving. If fewer than two remain, go to Cleanup.
- Rewards are recorded per match id and player, so a repeated call cannot pay twice.

## Player data (Phase 5)

One profile per player, stored with `DataStoreService` under `player_<UserId>`.

```
schemaVersion, currency, experience, reputation, level,
ownedVehicles { [vehicleId]: true }, ownedParts { [partId]: true },
savedBuilds { VehicleBuild }, selectedVehicle,
garageConfiguration, achievements, statistics
```

- Write with `UpdateAsync`, never a blind `SetAsync`.
- A session lock inside the record holds the server's `JobId` and a timestamp. A second server
  waits, or takes over an expired lock. This prevents duplication and lost data.
- Save every few minutes, when a player leaves, and in `game:BindToClose`. Retry with backoff.
- If a profile fails to load, the player must not play on a default profile that could
  overwrite the real one.
- Migrations are ordered functions from version N to N+1.
- Writes to one key are capped at 4 MB per minute. Throttled requests join a queue of 30, and
  requests beyond that are dropped.

## Assets

Models are `.rbxm` files in `assets/`. Vehicles sync to `ServerStorage.Assets.Vehicles` and parts
to `ReplicatedStorage.PartModels` (see ADR-009). Places live in
`world/` and sync to `Workspace`. The garage is generated by `scripts/build-blockouts`, and cars and
parts by `scripts/build-models` (see ADR-010).
Meshes, textures and sounds are uploaded to Roblox and referenced by asset id from those models.

## Performance plan

- Streaming is on. Each car is persistent for its owner, so it never half-loads for them.
- A distant showcase camera sees only streamed content, so clients must request streaming
  around the stage before a presentation starts.
- Only driven cars are simulated. Displayed cars are anchored.
- One vehicle per player, enforced on the server.
- Lighting uses `LightingStyle`. `Lighting.Technology` is deprecated but still set in the
  project file: without it, Studio treats the place as old and changes its lighting on opening.
- Measure with MicroProfiler and the device emulator before optimizing.

## Decision log

### ADR-001: Rokit instead of Aftman (accepted)

The original plan named Aftman. Its repository is archived and its author says it is no longer
maintained. Rokit is maintained by the Rojo organisation and is a drop-in replacement, so
`rokit.toml` replaces `aftman.toml`.

### ADR-002: No Wally packages yet (accepted)

Nothing needs a third-party package, so there is no `wally.toml`. Wally will be added with the
first real dependency, which requires approval.

### ADR-003: Lune for automated tests (accepted)

Lune runs Luau outside Roblox, so rules and the built place are checked in seconds from the
command line. Engine behaviour still needs Studio.

### ADR-004: Colors saved as hex strings (accepted)

DataStores cannot store `Color3`. Using `"#RRGGBB"` everywhere avoids conversion mistakes.

### ADR-005: Parts declare what they fit (accepted)

Vehicles have fitment tags and parts name the tags they need. The alternative, a part list on
every vehicle, would need every vehicle edited for each new part.

### ADR-006: Vote after each group of six (proposed for Phase 4)

Twelve showcases followed by one vote would mean 33 ratings at once. Voting after each group
splits that up. Every phase in the original design is kept.

### ADR-007: World layout (needs approval before Phase 3)

| Option | For | Against |
| --- | --- | --- |
| One place with separate zones | Simple, instant travel, easy testing | All modes share one server's players and performance budget |
| **Several places sharing this codebase (recommended)** | Each mode gets its own capacity and lighting; matches are isolated | Loading screens, teleport failures to handle, and teleports need a published test |

Phases 1 and 2 are the same either way, so this does not block current work.

### ADR-008: Loaner vehicles in Showdown (needs approval before Phase 3)

A new player owns only the Hoshi RS, which cannot enter Off-Road King. Recommendation: in
Showdown, any player may borrow any eligible vehicle for that match. This keeps matches fair
and lets players try cars they may later want to own. The alternative is to pick only themes
that every player in the match can enter.

### ADR-009: Part models are visible to clients (accepted)

A preview must appear the moment a part is pressed, so clients need every part model. The cost is
that a modified client could copy them, which is also true of any car it can see. Vehicles stay on
the server until spawned. If the catalogue grows large enough to slow joining, load parts on
demand.

### ADR-010: Models are Blender scripts (accepted)

Blocks could not give the semi-realistic look the game needs, and only uploaded meshes can show
custom shapes. Models are written as Python scripts for Blender, so they can be reviewed, rebuilt and
varied like code. Studio's importer is used only to get an asset id for each mesh.
`scripts/build-models` then assembles the models, so materials, tags, pivots and welds are never set by
hand and the model contract is checked before anything is written.

The cost is that contributors who change a shape need Blender, and that a changed mesh must be
uploaded again.

### ADR-011: One manifest per vehicle, for production facts only (accepted)

Models may also come from generators, so each vehicle has a `vehicle.json` with its source, license and
approval. It does not repeat anything the game uses: the pipeline reads sizes and slots from
`VehicleConfig` through `scripts/describe-vehicles`. The alternative, a full JSON description that
generates the Luau, would replace a typed catalogue that already has tests.

The tool uses only Python's standard library, and the game does not depend on it.

### ADR-012: Driving before matches (accepted)

Driving was planned with the car meet in Phase 6. The owner's development directive asks for one
complete, drivable vehicle before the garage and game modes are expanded, so it moved to Phase 2B.
Driving still never affects Showdown scores.

### ADR-013: A separate showroom lobby with a menu-first interface (accepted)

The owner asked for a compact premium showroom as the first thing players see, with the interface as
the main way around and the competition garage kept apart. The showroom is a generated model,
`world/Showroom.rbxm` from `scripts/blockouts/Showroom.luau`, placed 1,400 studs west of the garage
so streaming unloads the garage and the track while a player is in the lobby. Its model is
`Persistent`, so its spawn, terminals and display are always there.

The garage keeps its `Spawn`, which tests and car bays rely on, but `LobbyService` turns it off
when a showroom exists. Travel is a server-checked request (`Travel`), so a client never moves
itself between areas.

Queue state replicates through attributes rather than a new `RemoteEvent`, like the rest of the
visible world state. The queue runs in one server for now. `QueueRules` takes plain user ids and
party groups, and `MatchHandoff` is the only place that acts on a formed match, so a later
MemoryStoreService queue and `TeleportService` reserved servers can replace them without changing
the client or the remotes. That waits for [ADR-007](#adr-007-world-layout-needs-approval-before-phase-3).

