# Automotive Showdown

A multiplayer Roblox car customization competition. Players build for a theme, reveal their
cars, rate each other and see the results. Driving is off. This round is unranked.

See the [hydraulic workshop guide](docs/HYDRAULIC_LIFTS.md) for lift controls, working heights, animation stages and tests.

## Bring in a Blender or Meshy car

Use the [road car import guide](docs/CAR_IMPORT.md) for GLB, FBX and OBJ models. The importer measures the source wheels, prepares a shell for Studio and registers the approved mesh IDs, suspension and wheel mounts. Use separate wheel geometry and a paintable body material.

To see the close-up details, choose **Pearl** in the paint menu and orbit the car. The tint follows the viewing angle while the saved swatch stays fixed. The two nearest cars receive extra brake hardware, headlamp lighting and cabin details.

## Try a shop run

Choose **Explore Lobby** and walk to the cyan Tuner Shop kiosk, or enter through **My Garage**. Bring out a car and choose **Customize**. The Solvane GT has an exhaust tab. Try Redline paint and Twin Oval exhaust.

- Equip **Tablet** from the garage hotbar to see your selected car, parts, next stop and packed cases. Its action button follows the same steps as the garage controls.
- **Confirm** applies the draft immediately.
- **Shop run** leaves a see-through preview in your bay. Follow the marker to Paint and then Exhaust. **Show destination** points the camera toward the next stop. Use **Collect** at each counter and **Install all** beside your own car. The main action also accepts C or gamepad Y.
- Each pickup adds a labeled case to your back. **Install all** starts a server-controlled sequence. Enable **Reduce Motion** to skip the orbit camera and scan and reduce repeated tool motion.
- **Cancel order** restores your original build. Changing location back to the showroom or entering a match clears an unfinished order.

Your assigned bay displays your name and car, with accent lighting matched to the confirmed paint. A mobile tool chest and compressor appear while the bay is occupied. The hotbar tablet is visible in your hands. Walk up to the illuminated console on the left lift post and hold **E**, the gamepad prompt or the on-screen prompt to raise or lower your own car. The console shows the current state. A manually raised car returns after 45 seconds. Lower it before opening the editor.

**Install all** operates the lift automatically. The painter sprays the side panel and exterior jobs use a ratchet at the selected panel. Wheels use a low lift with a crouched driver, suspension uses the rear wheel station at an intermediate height and exhaust work uses an overhead driver at full height. The server lowers the car before applying the complete order. Cancel during work to release your avatar and recover the bay without committing the draft.

Each department supplies all its selected parts in one visit. Practice orders are optional and give no rewards. Timed competitions keep the quick editor. See [workshop audio](assets/Audio/README.md) and the [vehicle artist brief](docs/CAR_ARTIST_BRIEF.md).

## Play a two-player round

1. Run `lune run scripts/build-place` and open `build/place.rbxl` in Studio. Use the regular place for manual play.
2. Select **Server & Clients**, set **2** clients and start the test.
3. In **both** client windows choose **Play Showdown → Find Match**. The Studio countdown is eight seconds.
4. Read the theme and choose a loaner in each window. After 25 seconds unselected players get the Hoshi RS.
5. Customize the cars. **Apply & Ready** confirms changes and locks that car. When both are ready, the reveal starts early. At 90 seconds the server takes the last confirmed build.
6. Each car gets a five-second showcase with detail shots. Switch to the other player's window to rate style, theme and creativity from 1 to 5, then submit. Each ballot has a 25-second deadline.
7. Results last 12 seconds. Both players return to the showroom and can queue again. Competition builds are temporary. The garage restores the previous personal car, if any.

Studio uses a two-player minimum. Outside Studio the queue still requires six and the build timer comes from the theme. No currency, XP or permanent wins are awarded. See the [release plan](docs/SHOWDOWN_RELEASE_PLAN.md).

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

1. Build and check the place by double-clicking `build-place.cmd`, or with the command below. Then open
   `build/place.rbxl` in Studio:

   ```powershell
   lune run scripts/build-place
   ```

2. Start live sync by double-clicking `start-sync.cmd`, or by running `rojo serve`. Keep that
   window open: closing it disconnects Studio.

3. In Studio, open the **Plugins** tab, choose **Rojo**, then **Connect**. File edits now
   appear in Studio as you save.
4. Choose **Test** in the menu at the top left and press the blue play button. For several
   players, choose **Server & Clients** and set the player count above 0.
5. Open **My Garage**, choose a car, press **Bring out**, then **Customize**.

### Driving and testing

Driving is off by default. The track stays in ServerStorage and cars stay in their bays.
To restore driving, change `enabled` in `src/shared/Config/DrivingConfig.luau` to true, rebuild
and restart the play session. The server moves the stored track into Workspace at startup.
Keep the flag false for the customization release.

Run `lune run scripts/studio-test parked` for the stationary workshop and
`lune run scripts/studio-test lobby` for the menu and queue. The default smoke test is parked.
The legacy garage, track and vehicle tests enable driving in their own test place.
For a quick driving check run `lune run scripts/studio-test car.tuner_coupe_01.ownership`.
These tests require signed-in Roblox Studio on Windows.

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
| `roblox/src` | [Garage lobby](#motorsport-garage-lobby) modules | `ReplicatedStorage.Garage`, `ServerScriptService.GarageServer` |
| `garage_kit`, `blender` | Generates the garage lobby | Not synced |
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

## Motorsport garage lobby

A semi-realistic Roblox motorsport garage lobby (hub-and-spoke tuning wings around a
central lobby) that connects to an existing race track. Geometry is generated in stages
by Blender Python scripts and imported into Roblox Studio; a generated Luau manifest lets
you rebuild the blockout from Parts and snap it to your track.

**Current stage: 4 — Signage, hero cars, collision & Studio wiring** (Stages 1–3 still
build on their own with `--stage 1|2|3`). Roadmap: [`docs/STAGES.md`](docs/STAGES.md).
Working notes for Claude Code sessions: [`CLAUDE.md`](CLAUDE.md).

| Stage 4 interior (signs, hanging boards, hero cars) | Stage 4 plan (signs + spawn pads) |
|---|---|
| ![interior](docs/previews/stage4_interior.jpg) | ![plan](docs/plans/stage4_plan.svg) |
| ![cutaway](docs/previews/stage4_cutaway.jpg) | ![top](docs/previews/stage4_top.jpg) |

Stage 3: [plan](docs/plans/stage3_plan.svg) · [interior](docs/previews/stage3_interior.jpg) ·
[cutaway](docs/previews/stage3_cutaway.jpg) · [top](docs/previews/stage3_top.jpg) —

Stage 2: [plan](docs/plans/stage2_plan.svg) · [interior](docs/previews/stage2_interior.jpg) ·
[cutaway](docs/previews/stage2_cutaway.jpg) · [iso](docs/previews/stage2_iso.jpg) —
Stage 1: [plan](docs/plans/stage1_plan.svg) · [iso](docs/previews/stage1_iso.jpg) ·
[top](docs/previews/stage1_top.jpg)

### Quick start

```bash
python tools/validate.py --stage 4             # check the layout (no Blender needed)
blender --background --factory-startup --python blender/build.py -- --stage 4 --render iso,top,cutaway,interior
# -> exports/stage4/garage_stage4.glb  (+ .blend), docs/previews/stage4_*.jpg
# no Blender? scripts/setup_cloud_env.sh installs the bpy wheel (+ the Luau CLI) into /tmp/bv
```

Then follow [`docs/ROBLOX_IMPORT.md`](docs/ROBLOX_IMPORT.md) (section 7 for Stage 4) to
import it, run the one-call Studio setup (materials, glass, neon, collision, signs,
prompts, lighting) and align it with your track.

### Where to change things

- Room sizes, walls, doors, windows, gate width: `garage_kit/layout.py`
- Materials, grid, Roblox limits, lane colours, prop clearances: `garage_kit/config.py`
- Props per area: `garage_kit/stages/s3_<area>.py` (placement rules in `s3_site.py`)
- Signs, hero cars, spawn pads, prompts, collision proxies: `garage_kit/stages/s4_*.py`
- Studio scripts: `roblox/src/shared/Garage*.luau`, server wiring `roblox/src/server/`
- After edits: `python tools/export_roblox_layout.py && python tools/plan_svg.py && python -m pytest`
