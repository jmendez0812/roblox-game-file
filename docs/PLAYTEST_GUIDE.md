# Playtest guide

How to build the whole game into one place, open it in Studio, and test it privately with friends.

The place holds the Stage 4 garage lobby, the test track joined to its gate, and all three cars: the
Hoshi RS, the Solvane GT and the Boulderjack 4x4.

## 1. Build and open the place

1. Double-click `build-place.cmd`, or run:

   ```powershell
   lune run scripts/build-place
   ```

   It writes `build/place.rbxl`, then checks it: nothing is missing or duplicated, the lobby's gate
   meets the track, and every car fits on every pad and can drive out. Only open the place if it ends
   with `Ready`. The place that was there before is kept in `build/backups`.
2. Open `build/place.rbxl` in Roblox Studio.
3. Press Play. You arrive in the entrance. Choose a car with the **Car** button (G, or D-pad right),
   then **Bring out**. A "Your car" label shows where it stands.

To let the computer play through it first: `lune run scripts/studio-test`.

If the build says Rojo could not write the file, close the place in Studio first.

### Live sync, to see code changes at once

1. Double-click `start-sync.cmd` and leave its window open.
2. In Studio: **Plugins > Rojo > Connect**.

Changes to `Lighting` in `default.project.json` do not sync. Build and reopen the place for those.

### Optional: use the Blender meshes for the lobby

The place already has the full lobby, built from Parts by the same manifests. Nothing needs importing
to playtest. The `.glb` only looks smoother, and Rojo cannot read `.glb` files, so it is a manual step:

1. On GitHub, open **Actions > garage-build**, pick the latest green run, and download the
   `garage-exports` artifact. The file is `stage4/garage_stage4.glb`.
2. Open `build/place.rbxl`. Make sure Rojo is **not** connected.
3. **Import 3D** the file as one model, keeping positions. This uploads its meshes to your account. Do
   not rename the model `Garage`.
4. In the command bar, in Edit mode, with the imported model's name in place of `garage_stage4`:

   ```lua
   require(game.ReplicatedStorage.Garage.GarageInstall).fromImport(workspace.garage_stage4)
   ```

   It should report 0 parts not recognised.
5. Right-click `Workspace.Garage`, choose **Save to File**, and save over `world/GarageLobby.rbxm`.
6. Build the place again. It should now say `Lobby: Mesh`.

To go back to Parts: `lune run scripts/build-blockouts --replace-mesh`. The automatic bay and door
checks only work on the Part version, so drive every pad yourself after switching.

## 2. Publish it privately

Roblox keeps a new game private until you release it. Private games are not in search or discovery.

1. Open `build/place.rbxl` and choose **File > Publish**.
2. Use the **same account that uploaded the car meshes**. In a game owned by anyone else, including a
   group, the cars can be invisible.
3. Give it a name with no real car brands, then **Save**.
4. Stop there. **Do not continue to the content questionnaire or press Publish for release.** That
   makes the game public.

Check it: in the [Creator Dashboard](https://create.roblox.com/dashboard/creations), open the game, then
**Publish settings > Manage Audience > Manage access**. It must be on the **Playtest** tab, not
**Public**. "Friends" is under Public, and lets in *all* your friends, so it is not invite-only.

## 3. Invite specific friends

| | Early testers | Playtesters |
| --- | --- | --- |
| How many | Up to 10 | More |
| Who | Roblox friends in Roblox's age range for you | Any user or group |
| Where | Studio: **File > Invite early testers** | Studio: **Collaborate**, add them, choose **Play** |
| Also needed | Nothing. They get an invite | **Manage access > Playtest > Playtesters** must be on, then **Save Changes** |

Start with early testers. Roblox may ask you to complete an age check first.

- Give **Play**, never **Edit**. Edit lets a person change and copy the whole game.
- Play access does nothing while the **Playtesters** setting is off. This is the usual reason a friend
  cannot join. Some testers also need a completed age check.
- To remove someone: **Manage Collaborators**, then X or **No Access**.

### Optional second lock: the allowlist

If the game's access is ever opened by mistake, this still removes strangers as they join. Edit
`src/server/PlaytestAllowlist.luau`:

```lua
enabled = true,
userIds = { 12345678, 87654321 },
groupId = 0, -- or your group's id
minRank = 1, -- the lowest rank let in, when a group is set
```

A UserId is the number in a profile's address. You, as the game's owner, always get in, and it is off
inside Studio. For a group-owned game, add your own UserId. Then publish the update.

## 4. Send an update

The repository is the source, so never fix things only in the published place: the next update
replaces them.

1. Build with `build-place.cmd`, and open `build/place.rbxl`.
2. Press Play once, and check that the Output window has no red errors.
3. **File > Publish As**, pick the private game, pick its start place, then **Overwrite**.
4. In the Creator Dashboard, restart the game's servers, or ask testers to leave and rejoin. A server
   that is already running keeps the old version.

To undo a bad update, restore an earlier version from the place's version history.

## 5. Bug-hunt checklist

Go in this order: an early failure often explains later ones. Press F9 in the game for the console.

**Spawning**

- [ ] You arrive standing in the entrance, not stuck or falling.
- [ ] Each of the three cars comes out on a pad, level, with wheels on the floor or the lift.
- [ ] Bringing out a different car replaces the first one.
- [ ] With several players, no two cars share a pad. Pads marked with blue lines outside are spares.
- [ ] F at a lift opens customization, and E at the car drives it. Neither sets off the other.

**Driving in the garage**

- [ ] Every car drives off its lift without catching on posts or arms.
- [ ] Every car can drive back onto a scissor lift.
- [ ] The dyno: drive up its ramp through the bay door on that side. Wheels rest on it, not inside it.
- [ ] The camera does not jump near walls, lifts or shelves.

**Out to the track**

- [ ] Drive out through each of the three track doors. The outer two need a diagonal turn around a lift.
- [ ] Nothing bumps at the gate, where the garage meets the track.
- [ ] Reset brings the car back to the start of the track. Flip it first.
- [ ] Get out far from the garage, then use **Return** to bring the car back.

**Signs and lights**

- [ ] Signs read the right way round, and arrows point to the right wing.
- [ ] No black corners and no washed-out areas. Nothing flickers on the floor.

**Several players** (two or more real devices)

- [ ] Others see your car, paint, parts and stance.
- [ ] Another player's car moves smoothly, and they cannot drive yours.
- [ ] Leaving removes your car and frees its pad. Joining late shows everyone's cars.

**Devices**

- [ ] A phone: buttons reachable, and frame rate noted (Shift+F5 on a PC, or Roblox's performance
      stats setting on a phone). The cars and lobby are heavy, so this is the most likely problem.
- [ ] One full run using only a gamepad.

### Reporting a bug

In the game, press **F6** or the **Report Bug** button, or D-pad left on a gamepad. It sends the place,
the car and the last seconds of driving, so the tester only has to say what happened. As a developer,
read the reports with **F4 > Reports**, which can take you to the spot. See the
[toolkit guide](DEVELOPER_TOOLKIT.md).

If the game cannot be opened, copy this instead:

```text
What happened:
What should have happened:
Steps:
Car and pad or place:
Device, and number of players:
Every time, or sometimes:
Red text in the console (F9):
```

| First fix | Then | Later |
| --- | --- | --- |
| Cannot join, cannot get a car, stuck, lost car, server error | Wrong for other players, controls, very slow | Looks, text, sound |

## Before a public release

- Turn off `unlockAllVehicles` in `src/shared/Config/PlaytestConfig.luau`.
- Turn off the allowlist.
- Decide whether `EnableDevToolkit` and `EnablePlaytestFeedback` in `DevToolsConfig.luau` stay on.

Roblox changes these screens often. Its current rules:
[publishing and audience](https://create.roblox.com/docs/production/publishing/publish-games-and-places),
[collaborators](https://create.roblox.com/docs/projects/collaboration).
