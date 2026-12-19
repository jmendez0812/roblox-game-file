# Changelog

Notable changes to Automotive Showdown. Versions match `Constants.GAME_VERSION`.

## Unreleased

The showroom lobby, its main menu and the Showdown queue; the garage lobby, the test track and all
three cars in one place, ready for private playtests. `GAME_VERSION` is 0.7.0.

### Added

- A [vehicle workshop](../tools/vehicle-workshop/README.md) in `tools/vehicle-workshop`: a Three.js and Vite
  tool that builds an original widebody track car, the Arcfire GT, entirely in code. It has a turntable viewer
  with camera presets, a customization panel (paint, wheels, calipers, tint, bumpers, hood, fenders, skirts,
  spoiler, exhaust, lights, underglow) and GLB export with a summary and a re-load check. A Roblox-budget
  detail level stays under 20,000 triangles. It is a design tool only: nothing in it reaches the game, and its
  exports are not yet tried in Studio.
- Lighting pass. The showroom was nearly black: its walls and floor are dark grey instead of near-black, and its
  five ceiling lights reach the floor and cast shadows. The air is clearer, so the track no longer washes out to
  white, and colours are a little stronger. The track's street lamps only glow faintly by day. Ten soft lights
  high on the garage lobby's walls lift its dark upper walls. Bloom starts higher, so the neon glows and lit
  surfaces such as the showroom car do not.
- The Engine wing's 30 props show detailed models: engines on pallets and a stand, coilover and steering wheel
  boards, bucket seats, a roll cage and a welding jig, benches and tool chests. Prompts and collision are
  unchanged. Builds now export only meshes not yet uploaded (`new.glb`), so imports never upload a mesh twice.
- A [garage model pipeline](BLENDER_WORKFLOW.md) and detailed models with PBR textures for the Aero wing, with
  [preview renders](previews/benchmark). The game's lobby uses them on 18 props of the Aero wing, with new ceiling
  trusses, ducts, hexagon lights, a tool cabinet, carts and floor tape, and textured floor, walls and roof.
  Prompts, collision and the layout are unchanged, and `build-blockouts --no-skins` restores the old look.
- The Paint, Wheels, Engine and Exhaust wings share the Aero wing's floor, wall and roof textures, trusses, ducts,
  hexagon lights and floor tape, spaced for each wing. Each wing's lights are as bright in total as before. A
  ceiling model or tape that would stand in something (the paint booth, the dyno extraction hood, a lane or a
  walkway) is left out. No new uploads.
- A [showroom lobby](LOBBY_FOUNDATION.md) where players arrive: a featured Hoshi RS on a turning display,
  the Showdown Arena entrance with two matchmaking terminals, a lounge, a rankings wall and the entrance
  to My Garage. It is a generated model 1,400 studs from the garage, so the garage streams out.
- A main menu over the showroom for PC, phone, tablet and gamepad: profile, Show Coins, navigation, the
  featured car and Play Showdown, with My Garage, Collection, Rankings, Store, Party & Friends, Events and
  Settings. Screens for systems that do not exist yet say so.
- The Showdown queue (`MatchmakingService`, `QueueRules`): Quick Play and the arena terminals share one
  queue. At least 6 players, best with 10–12, at most 12, all in `GameConfig.matchmaking`. Parties stay
  together. A formed match is only marked for now (`MatchHandoff`); matches arrive in Phase 3.
- Remotes `JoinQueue`, `LeaveQueue`, `GetProfile` and `Travel`. `PROTOCOL_VERSION` is 7.
- A session-only profile (`ProfileService`) that says it is not saved.
- Sound cues for the lobby, silent until sounds are made: see [the audio folder](../assets/Audio/README.md).
- Lobby Studio tests: `lune run scripts/studio-test lobby`.
- A Showdown queue setting in the F4 panel's World tab: developers choose how many queued players a
  match needs, from 1 to 12, on that server until it restarts.
- Two cyber cars from the owner's references, modelled in code in `art/cars`: Hyperion Zero, a
  mid-engine hypercar, and Valkyrie GT, a widebody muscle coupe. `art/build_cars.py` bakes 1024 px PBR
  maps, exports review and game bundles and renders previews into `docs/previews/cars`. Both are in
  the catalogue with their factory parts, handling and uploaded textures. See [the cyber cars](VEHICLE_ARCHITECTURE.md#the-cyber-cars).
- `build-models` can give meshes a `SurfaceAppearance` from `art/texture-ids.json`.
- Claude Code can see and test the open place through Roblox's official Studio MCP server, next to Rojo. The
  [workflow guide](DEVELOPMENT_WORKFLOW.md#rojo-and-studio-mcp) says which one owns what.
- `lune run scripts/save-from-studio`, which copies a model made in Studio into the repository.
- A [developer and playtest toolkit](DEVELOPER_TOOLKIT.md): the F4 panel for developers and the F6 bug
  reporter for every player. The server decides who is a developer. `PROTOCOL_VERSION` is 6.
- `lune run scripts/studio-test`, which plays the game in Roblox Studio by itself and reports what works.
  It waits while another window is active, because Studio then runs at about 5 frames a second.
- `lune run scripts/health-check`, which checks the whole project without Studio.
- The Stage 4 garage lobby as the game's garage, with its gate joined to the test track. Cars come out
  on its spawn pads, and there is ground around it.
- A car picker. Playtests unlock every car, through `PlaytestConfig`.
- `lune run scripts/build-place`, or `build-place.cmd`, which builds one place and checks that every car
  fits on every pad and can drive out to the track.
- A [playtest guide](PLAYTEST_GUIDE.md), and an optional allowlist that removes anyone not invited.
- `GarageInstall`, which swaps the lobby's Parts for an imported `.glb` in one command.
- An [asset pipeline](ASSET_PIPELINE.md) that prepares, checks, renders and exports vehicles made by
  hand or by a generator, with a self test.
- A manifest for each vehicle, with its source, license and production state.
- Models of the Solvane GT and the Boulderjack 4x4, with 41 swappable parts and 9 new wheels. See
  [their parts](VEHICLE_ARCHITECTURE.md#the-solvane-gt-and-boulderjack-4x4).
- The motorsport garage lobby project, merged from GitHub.
- A sync protocol in `CLAUDE.md`, and a hook that commits and pushes when Claude Code finishes.
- A project audit, status page, art direction, vehicle asset specification and workflow guide.

### Fixed

- The Studio test for driving onto a lift, the dyno or the alignment rack measured the car 0.7 s after it
  stopped, sometimes while it still rocked on its suspension after stopping in reverse. It failed the sports
  coupe on the rack at 8.6 degrees, though the car comes to rest level. It now waits until the car has been
  still for half a second.
- The Studio paint test sent each car's build changes right after the last car's, so by the fifth car the
  game's limit of 4 quick changes refused them as `RateLimited`. Its check that an unknown stance is refused
  then passed on that refusal too. The test now waits for the allowance to refill, and wants `InvalidSuspension`.
- Lobby menu problems the first screenshots showed: the menu was too small to use on phones, the arena
  terminals read "SHOWDO", the content panel covered the "Not saved yet" tag and let the terminal text
  show through, and the matchmaking backdrop left the top of the screen undimmed. See
  [the screenshots](LOBBY_FOUNDATION.md#screenshots).
- Someone put out of a driver's seat, for example another player's, could not drive any car until they
  respawned.
- Reset could leave a car wedged and tilted inside a lift. It looked for ground under the car's middle,
  where a lift has a gap. It now puts all four wheels on the
  deck, or the car beside the lift.
- Cars trembled while standing still, by up to 3 degrees. Their hidden weight was a thin slab, so their
  springs overcorrected. It is now as tall and wide as the body.
- Lobby sign text was tiny, because Roblox ignores `TextScaled` when wrapping is off.
- Cars could not climb a scissor lift or the alignment rack, and one behind a lift was trapped. Slow
  cars now get help up steep slopes, and their bodies pass through these ramps. See `climbAssist` and
  `driveOnProps` in `DrivingConfig`.

### Changed

- Players now arrive in the showroom. The garage's spawn is turned off while a showroom exists, and
  garage customization is blocked only while the player stands in the showroom.
- Buttons made with the lobby's `Style.button` go through `Elements.button`, so the Studio tests can
  press them.
- `build-place` checks a new place before it replaces the old one, and keeps the old one in
  `build/backups`.
- The game is lit as daytime instead of night, to suit the lobby.
- Lifts, the dyno and other furniture can be driven on: their collision shapes now answer raycasts,
  which is how car wheels find the ground.
- Cameras look past cars and garage furniture, and only come closer for walls and ground.
- The garage's "Customize Car" prompt uses F, because E is for driving.
- Driving is now planned before matches.
- Server-side driving checks now reject implausible network-owned movement, and vehicle reset/exit hold
  ownership through clearance and character handoff.

## 0.5.0 - 2026-12-14

Suspension: change the ride height and wheel angle of the Hoshi RS.

### Added

- A Stance tab with Factory, Lowered and Slammed. Lifted is ready for the pickup.
- `SuspensionConfig`, which holds each preset's ride height and camber.

### Changed

- `SetBuild` requires `suspension` and can refuse it with `InvalidSuspension`.
  `PROTOCOL_VERSION` is 4.
- `OptionPage` replaces `PartPage`, so parts and suspension share one kind of list.
- `ModelContract` requires every body part to have a `Weld` to Root.

## 0.4.0 - 2026-12-14

Body kits, and a semi-realistic look for the car and the garage.

### Added

- Front bumpers, rear bumpers and side skirts in Factory, Street and Track versions, and three
  hoods. Each area is changed separately.
- Car, wheels, spoilers and body kits modelled in Blender, replacing the block placeholders. See
  [Making models](VEHICLE_ARCHITECTURE.md#making-models).
- A tab row that scrolls by arrow, swipe or gamepad, so more areas fit on a phone.
- `SlotConfig`, which holds the name and order of the tabs.

### Changed

- The garage is a furnished tuning studio with new lighting.
- The bumpers, skirts and hood are now parts, not part of the Hoshi RS's body.
- `scripts/build-blockouts` builds only the garage. The placeholder cars and parts are removed.

No remote changed, so `PROTOCOL_VERSION` is still 3.

## 0.3.0 - 2026-12-13

Parts: change the wheels and spoiler of the Hoshi RS.

### Added

- Part catalogue with four wheels and three spoilers, and rules for which vehicle each fits.
- Placeholder models for all seven parts, generated by `lune run scripts/build-blockouts`.
- Tabs for Paint, Spoiler and Wheels. The camera turns to the area being changed.
- Startup and test checks that every part in the catalogue has a usable model.

### Changed

- `SetBuild` replaces `SetPaint`. Paint and parts are accepted or refused together.
  `PROTOCOL_VERSION` is 3.
- The Hoshi RS's factory wheels and spoiler are now ordinary parts, not part of its body.
- `CustomizationPanel`, `PaintPage` and `PartPage` replace `PaintPanel`.

### Fixed

- Reopening customization before the server answered a confirm could start from the old build.

## 0.2.0 - 2026-12-13

First vehicle: join the garage, bring out a car, look around it and paint it.

### Added

- Garage with 12 bays, and a blockout of the Hoshi RS. Both are generated by
  `lune run scripts/build-blockouts`.
- Vehicle spawning: one car per player in its own bay, removed when the player leaves.
- Paint with 16 colors and three finishes, checked by the server.
- Orbit camera for mouse, touch and gamepad.
- Paint panel that docks right on wide screens and becomes a bottom sheet on tall ones.
- Instant local preview that is undone unless the server accepts it.
- Model contract check in tests and at server startup.

### Changed

- The temporary floor is replaced by the garage.
- `PROTOCOL_VERSION` is 2, for the new `SpawnVehicle` and `SetPaint` remotes.

## 0.1.0 - 2026-12-13

Project foundation. No gameplay yet.

### Added

- Rojo project with server, client, shared and asset mappings, plus a temporary floor and spawn.
- Pinned toolchain: Rojo, StyLua, Selene, Lune and luau-lsp, managed by Rokit.
- Shared types, constants, and game, vehicle and theme configuration: three vehicles, five themes.
- Configuration validator that runs in tests and at server startup.
- Remote registry with per-player rate limits and contained errors.
- Server and client startup with a protocol version check.
- Automated tests, and one command that runs every check.
- Design and technical documentation.

### Changed from the original plan

- Rokit replaces Aftman, which is no longer maintained.
- `wally.toml` is left out until there is a dependency to manage.
- `ECONOMY_DESIGN.md` is left out until Phase 5. Starting reward values are in the GDD.
