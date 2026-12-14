# Automotive Showdown

A multiplayer Roblox game: *Dress to Impress, but with cars.* Players get a theme, build a
car against the clock and a budget, show it off, and vote on each other's builds.

**Status:** Phase 2 is built. You can join the garage, bring out the Hoshi RS, orbit it, and
change its paint, wheels, spoiler, bumpers, skirts, hood and stance. There are no matches and no driving yet. See the
[project status](docs/PROJECT_STATUS.md).

## Set up

You need Git, [Roblox Studio](https://create.roblox.com) and
[Rokit](https://github.com/rojo-rbx/rokit), which installs every other tool at the version
pinned in `rokit.toml`.

```powershell
rokit install
```

```powershell
rojo plugin install
```

Restart Studio after installing the plugin.

## Run the game

1. Build the place file, then open `build/AutomotiveShowdown.rbxl` in Studio:

   ```powershell
   rojo build -o build/AutomotiveShowdown.rbxl
   ```

2. Start live sync by double-clicking `start-sync.cmd`, or by running `rojo serve`. Keep that
   window open: closing it disconnects Studio.

3. In Studio, open the **Plugins** tab, choose **Rojo**, then **Connect**. File edits now
   appear in Studio as you save.
4. Choose **Test** in the menu at the top left and press the blue play button. For several
   players, choose **Server & Clients** and set the player count above 0.
5. Press **Bring out Hoshi RS**, then **Customize**.

## Check your changes

Run this before every commit. It checks formatting, linting, the build, types and tests.

```powershell
lune run scripts/check
```

To rebuild the garage after editing `scripts/blockouts`:

```powershell
lune run scripts/build-blockouts
```

Cars and parts come from Blender. See
[Making models](docs/VEHICLE_ARCHITECTURE.md#making-models).

To fix formatting:

```powershell
stylua src tests scripts
```

## Layout

| Path | Contents | Location in Roblox |
| --- | --- | --- |
| `src/server` | Server-only code | `ServerScriptService.Server` |
| `src/client` | Client-only code | `StarterPlayer.StarterPlayerScripts.Client` |
| `src/shared` | Types, constants, configuration | `ReplicatedStorage.Shared` |
| `assets/Vehicles` | Vehicle models | `ServerStorage.Assets.Vehicles` |
| `assets/Parts` | Part models | `ReplicatedStorage.PartModels` |
| `art` | Blender scripts for cars and parts, and the ids of their meshes | Not synced |
| `tools/asset_pipeline` | Prepares and checks vehicle models | Not synced |
| `world` | Places players stand in, such as the garage | `Workspace` |
| `tests` | Automated specs, run by Lune | Not synced |
| `scripts` | Developer tooling | Not synced |
| `docs` | Design and technical documentation | Not synced |

## Documentation

| Document | Answers |
| --- | --- |
| [GDD](docs/GDD.md) | What is the game? |
| [Gameplay storyboard](docs/GAMEPLAY_STORYBOARD.md) | What does a player see, step by step? |
| [MVP specification](docs/MVP_SPECIFICATION.md) | What must the first release contain? |
| [Technical architecture](docs/TECHNICAL_ARCHITECTURE.md) | How is the code organised, and why? |
| [Vehicle architecture](docs/VEHICLE_ARCHITECTURE.md) | How are vehicles and parts built? |
| [Networking and security](docs/NETWORKING_SECURITY.md) | How is client input handled? |
| [Testing strategy](docs/TESTING_STRATEGY.md) | What is tested, and where? |
| [Development roadmap](docs/DEVELOPMENT_ROADMAP.md) | What comes next? |
| [Changelog](docs/CHANGELOG.md) | What changed? |
