# Development workflow

## Commands

| Task | Command |
| --- | --- |
| Install tools | `rokit install` |
| Sync to Studio | `rojo serve`, or double-click `start-sync.cmd` |
| Build and check the place | `lune run scripts/build-place`, then open `build/place.rbxl` |
| All checks: format, lint, build, types, tests | `lune run scripts/check` |
| Everything that can be checked without Studio | `lune run scripts/health-check` |
| Play the game in Studio automatically | `lune run scripts/studio-test`. See [DEVELOPER_TOOLKIT.md](DEVELOPER_TOOLKIT.md#studio-tests) |
| Tests only | `lune run tests/run` |
| Fix formatting | `stylua src tests scripts` |
| Keep a model made in Studio | `lune run scripts/save-from-studio <path> <file.rbxm>`. See [below](#keep-something-made-in-studio) |
| Rebuild the garage | `lune run scripts/build-blockouts` |
| Rebuild car and part models | `lune run scripts/build-models` |
| Prepare and check a vehicle | See [ASSET_PIPELINE.md](ASSET_PIPELINE.md) |
| Check the asset pipeline itself | `py tools/asset_pipeline/vehicle_pipeline.py selftest` |

## Rojo and Studio MCP

Two tools connect this project to Roblox Studio on the PC:

| | Rojo | Roblox Studio MCP |
| --- | --- | --- |
| Job | Carries files into Studio | Lets Claude see, test and play the open place |
| Direction | Repository to Studio only | Both ways, live |
| Permanent | Yes, it is in Git | No, until the result is saved to a file |
| Runs as | `rojo serve`, on port 34872 | `StudioMCP.exe`, part of Studio, started by Claude Code |

The whole game is built from the repository. `default.project.json` maps code, models, the lobby and the
track. Other services and instances are not mapped, so Rojo leaves them alone.

### Set up once per PC

1. `rokit install`, then `rojo plugin install` for the Studio side of Rojo.
2. In Studio, open a place, then **Assistant > ... > Settings > MCP Servers** and turn on **Enable Studio as
   MCP server**.
3. Install Roblox's official plugin. In Claude Code run `/plugin`, search for **Roblox Studio**, and check that
   the author is Roblox. On 2026-12-16 no catalog listed it, so this PC has a small local catalog,
   `~/.claude/local-marketplaces/roblox-official`, that points at
   [Roblox's repository](https://github.com/Roblox/roblox-studio-agent-plugin) at a fixed, reviewed commit.
   It was installed with:

   ```powershell
   claude plugin install roblox-studio@roblox-official
   ```

   To update, change the `sha` in that catalog after reading the changes. If `/plugin` lists the official one
   later, uninstall this one first, so there is only one.
4. Start a new Claude Code session. Plugins only load at the start.
5. Recommended: in the Rojo panel, **Settings > Confirmation Behavior > Always**. See
   [who owns what](#who-owns-what).

### Start working

1. Build the place:

   ```powershell
   lune run scripts/build-place
   ```

2. Open `build/place.rbxl` in Studio, or ask Claude to open it.
3. Start the sync in the same folder, and leave it running. `start-sync.cmd` does the same:

   ```powershell
   rojo serve
   ```

4. In Studio: **Plugins > Rojo > Connect**. Read the list of changes before accepting. With a fresh build
   there are only the place's name, `PrioritizeLightingQuality`, and the pivots of some door curtains.
   Anything else means the place and the folder do not match: abort, and build again.
5. Ask Claude "list my open Roblox Studio windows". It should name `place.rbxl`.

### Who owns what

Tested on 2026-12-16 with Rojo 7.7.1, by putting an empty folder in 18 places and connecting again.

| Rojo deletes what you add here | Rojo leaves what you add here |
| --- | --- |
| `ReplicatedStorage.Shared`, `.Garage`, `.PartModels` | `ReplicatedStorage` itself |
| `ServerScriptService.Server` | `ServerScriptService` itself |
| `ServerStorage.Assets.Vehicles` | `ServerStorage` and `ServerStorage.Assets` |
| `StarterPlayerScripts.Client` | `StarterPlayerScripts` itself, `StarterGui`, `Lighting` |
| `Workspace.Garage`, `Workspace.TestTrack`, and everything in them | `Workspace` itself and `Workspace.Vehicles` |

- Rojo asked before the first sync of an opened place. Later connections deleted things **without asking**.
  The **Always** setting above changes that.
- A script edited in Studio stays edited only until its file is saved or Rojo connects again. The edit never
  reaches the file.
- What Rojo leaves alone is still only in that place file. `build-place` makes a new place without it, and
  keeps the old one in `build/backups`.

The rules Claude follows are in [CLAUDE.md](../CLAUDE.md#rojo-and-roblox-studio-mcp).

### Change code

Example: "Make the Hoshi RS brake harder."

1. Find the value in `src/shared/Config` and read what uses it.
2. Edit the file. Rojo syncs it in about a second.
3. `script_read` or `script_grep` in Studio shows the new value.
4. `start_stop_play`, then drive with `user_keyboard_input`, or run the car's tests.
5. `get_console_output` for errors, then stop.
6. Run `lune run scripts/check` and `lune run scripts/studio-test <vehicle id>`.

### Change the environment

Example: "Add cones at the pit exit."

1. Look: `search_game_tree`, `inspect_instance`, `screen_capture` with a camera position.
2. Decide who owns it. The lobby and track are generated, so change `garage_kit` or `scripts/blockouts`, run
   `build-blockouts` and `build-place`, and open the place again. Complex meshes come from Blender.
3. For a new, separate thing, make one model directly in `Workspace`, for example `Workspace.TrackProps`.
4. Look at it, then keep it as below.

### Keep something made in Studio

1. Save the place: **File > Save**, or `save_place`. This only writes `build/place.rbxl`. It never publishes.
2. Copy the model into the repository. It refuses a model with scripts in it:

   ```powershell
   lune run scripts/save-from-studio Workspace.TrackProps world/TrackProps.rbxm
   ```

3. Map it in `default.project.json`, under `Workspace`:

   ```json
   "TrackProps": { "$path": "world/TrackProps.rbxm" }
   ```

4. Run `lune run scripts/build-place`, open the new place, look again, and commit both files. From then on Rojo
   owns the model: to change it, edit it in Studio and repeat steps 1 and 2.

For anything generated or from the Creator Store, write its source and license in the commit. No real brands:
see [ART_DIRECTION.md](ART_DIRECTION.md).

### Find a bug

1. Read the code and the live instances it uses.
2. Reproduce it in a playtest. `execute_luau` takes `Edit`, `Client` or `Server`, and the client and the server
   can disagree, so look at both.
3. Read `get_console_output`. Lines with `user_RojoManagedPlugin` come from the Rojo panel, not the game.
4. Take a screenshot with `screen_capture`, or a clip with `video_capture`.
5. Fix the cause in the file, let it sync, and play again. Add a test if one could have caught it.
6. Record it in `CHANGELOG.md`.

MCP is for looking and trying. `lune run scripts/studio-test` is the repeatable proof. It opens its own Studio
windows, so stop any playtest first.

### Good to know

- MCP clients can open and change any place your Studio account can, not only this one.
- Scripts, console text and screenshots that Claude reads become part of the conversation. Generating,
  inserting and uploading run as your Roblox account.
- Studio can add hooks named `StudioMCPHook` to `~/.claude/settings.json`. They run on every prompt, in every
  project. Studio's own setting for this is named `mcp-prompt-sharing`. If you do not want it, look for prompt
  sharing in the settings of Studio's Assistant.

### Troubleshooting

| Problem | What to do |
| --- | --- |
| No Studio tools in Claude | Run `/mcp` and reconnect `plugin:roblox-studio:windows`. If it is not there, start a new session |
| `plugin:roblox-studio:macos` failed | Normal on Windows. Only the entry for your system connects |
| Tools are there, but `list_roblox_studios` is empty | Open Studio and turn on **Enable Studio as MCP server**. The setting belongs to the signed-in account |
| It connected before, and now fails | Restart Studio, then reconnect in `/mcp`. Another program may be using port 13469 |
| Every tool appears twice | Run `claude mcp list`. Keep the `plugin:roblox-studio` one and remove the other: `claude mcp remove Roblox_Studio`. Codex has its own list, where `Roblox_Studio` is correct |
| Rojo does not connect | Check that the `rojo serve` window is open. "Address in use" means another one is running, maybe for another folder |
| Files change, but Studio does not | The Rojo panel must show Disconnect, not Connect. If it does, disconnect and connect again. After changing `.rbxm` files or `Lighting`, build and open the place again to be sure |
| Wrong project or old code | Each worktree has its own files and `build/`. Stop `rojo serve`, start it in the folder you are editing, and open that folder's `build/place.rbxl`. Update `main` with `git pull` |
| Rojo deleted or replaced work made in Studio | Do not save. Try Undo. Otherwise open the last saved place or one in `build/backups`, and keep the work with `save-from-studio` |
| Studio does not match the files | Disconnect Rojo, run `build-place`, and open the new place. The files are right, unless work was not kept yet |
| `build-place` cannot replace the place | Close the place in Studio |
| `build-place` fails | Read the message. Rojo names the bad file. After changing the garage or cars, run `build-blockouts` or `build-models` first. Then `lune run scripts/check` |
| Errors in a playtest | Fix the first error first, as later ones often follow from it. Look on the server and the client. "You must publish this place to access DataStore" is expected in a local place |

## Git

- `main` is the stable branch. The local `master` is from before GitHub and is no longer used.
- Small, checked changes can go straight to `main`, so the PC and phone stay in step. Use
  `feature/<topic>` for anything risky, unfinished or done alongside another agent.
- Run the checks before each commit. Run the pipeline self test too when `tools` or `art` changed.
- Merge when the acceptance criteria are met and the Studio results are written down.
- Every session commits and pushes its branch, as the sync protocol in `CLAUDE.md` says. Merging a
  topic branch to `main` and anything destructive need the owner's approval.
- Generated vehicle sources go through Git LFS. Run `git lfs install` once on a new computer.
- Never commit keys. `.env` files are ignored.

## Automatic sync

When Claude Code finishes a response, a hook runs `scripts/auto_commit_push.sh`, which commits and pushes
anything left over on the current branch. It stops without committing if it finds a likely secret, a file
over 50 MB, an unfinished merge or no branch. It never force-pushes.

- Update the PC before starting, after working on the phone: `git pull`.
- To turn it off for a session, set `CLAUDE_AUTO_SYNC=0` before starting Claude Code.
- It commits every change in the folder, so never run Claude Code and Codex in the same checkout at once.

## GitHub

The private repository is `jmendez0812/roblox-game-file`. Use it like this:

- One milestone per roadmap milestone and one issue per task, with a goal, dependencies, acceptance
  criteria, tests and links to the relevant document and Figma frame.
- Board columns: Backlog, Ready, In progress, Review, Done, Blocked.
- A pull request names its issue and says what was tested in Studio.

`docs/ci/game-checks.yml` runs the game's checks for every push and pull request, but it is not active.
Claude Code's GitHub sign-in may not add workflows. To turn it on, the owner copies the file to
`.github/workflows/game-checks.yml` on github.com. It has not run there yet, so check its first run.

Until the issues exist, the [roadmap](DEVELOPMENT_ROADMAP.md) and [PROJECT_STATUS.md](PROJECT_STATUS.md) track work.

## Figma

Design a large interface in Figma before building it. Small additions to the existing panel do not
need a design. No design file exists yet.

The account is on the Starter plan. Check how many pages a file may have before splitting one design
file into the eleven planned pages. If it is fewer, use sections on one page.

1. Create the file with shared colors and text styles that match `client/UI/Elements`.
2. Draw each screen for a phone and for 1080p.
3. Put the frame's link in its task.
4. Build it from the shared elements and compare it in Studio, where the final check happens.

## Working with agents

One lead owns integration and the shared files: `Types`, `Constants`, `RemoteDefinitions`, `ConfigValidator`
and the docs. Other agents get separate files. Two agents never edit the same file at once.

| Role | Files |
| --- | --- |
| Gameplay | `src/server`, `src/shared` rules, `src/client/Controllers` |
| Interface | `src/client/UI` |
| Models | `art`, `scripts/models`, `tools/asset_pipeline` |
| Testing | `tests`, Studio playtests, `docs/TESTING_STRATEGY.md` |
