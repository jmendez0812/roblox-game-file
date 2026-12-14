# Project audit

Taken on 2026-12-14 at version 0.5.0, commit `788670d`. This is a snapshot. For what is true now,
see [PROJECT_STATUS.md](PROJECT_STATUS.md).

## Architecture

One Roblox place, built by Rojo from `src`, `assets` and `world`. The server owns all state.
Clients send requests through `RemoteFunction`s that are declared in one file, rate limited and
validated. Vehicles, parts, themes and stances are data. Rules live in modules without Roblox
services, so Lune tests them outside Roblox. Details: [TECHNICAL_ARCHITECTURE.md](TECHNICAL_ARCHITECTURE.md).

## Systems

| System | State | Notes |
| --- | --- | --- |
| Networking, validation, rate limits | Implemented | 3 remotes |
| Vehicle spawning | Implemented | One car per player in 12 bays |
| Customization | Implemented | Paint, wheels, spoiler, front, rear, skirts, hood, stance |
| Garage world and orbit camera | Implemented | Mouse, touch and gamepad |
| Hoshi RS model and 19 parts | Implemented | Over its triangle and part targets |
| Multiplayer | Partial | Checked with two clients for paint, wheels and spoilers; never with 12 players |
| Ownership | Partial | Only "is it a starter car"; nothing is saved |
| Match timing, themes, voting weights | Configured only | Validated, but nothing plays from them |
| Driving and vehicle physics | Missing | Cars are anchored. `performance` values are unused |
| Solvane GT, Boulderjack 4x4 | Missing models | Catalogue entries and concept images only |
| Showdown, car meet, matchmaking | Missing | Designed in the [GDD](GDD.md) |
| Economy, inventory, saving, purchases | Missing | Data design only |
| Lighting, exhaust, interior, decals | Missing | `Exhaust` is a slot without parts |

Nothing was found broken. Unverified: real phones, frame rate, 12 players, and the items marked
"Not tested yet" in [TESTING_STRATEGY.md](TESTING_STRATEGY.md).

## Tools

| Tool | Checked on 2026-12-14 | Result |
| --- | --- | --- |
| Rojo 7.7.1 | Build, sourcemap, and a test server that answered | Works. Studio plugin installed |
| StyLua, Selene, luau-lsp, Lune | `lune run scripts/check` | Works |
| Blender 5.3 | Pipeline self test: create, save, export, read back | Works |
| Python 3.10 | Runs the pipeline | Works as `py`; the `python` command is only a Store shortcut |
| Figma connector | Signed in, full seat, Starter plan | Sign-in works. Creating or editing a file was not tried |
| GitHub CLI | Signed in with repository access | Works, but this project has no GitHub repository |
| Git LFS 3.7.1 | Installed and configured | Ready; no file uses it yet |
| Meshy, Tripo | No API key found | Not connected. Files can be downloaded by hand |

There are no third-party game packages.

## Technical debt and risks

| Item | Effect | Response |
| --- | --- | --- |
| Work exists only on one computer | A disk failure loses the project | Create a private GitHub repository. Needs the owner's approval |
| Hoshi RS has 33,678 triangles in 37 parts; the targets are 20,000 and 25 | May be slow on phones with 12 cars | Profile on a phone before modelling a second car |
| Cars have no physics | The first vehicle is not complete | Next milestone, see the [roadmap](DEVELOPMENT_ROADMAP.md) |
| Several reference images resemble real cars | Infringement, takedown | Rules in [ART_DIRECTION.md](ART_DIRECTION.md#originality) |
| Generated models are usually one fused mesh | Parts and wheels cannot be swapped | Separate them by hand in Blender, or use them only as a shape guide |
| Studio import and phone profiling are manual | Slows each asset | Steps are written down; publishing a private test place needs approval |

## Recommended order

1. Private GitHub repository, so the work is backed up.
2. Make the Hoshi RS drivable, which completes the first vehicle.
3. Profile it on a phone and settle the budgets.
4. Expand the garage toward the reference images.
5. Build the Showdown match, then voting, then saving and economy.
