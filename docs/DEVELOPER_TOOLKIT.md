# Developer and playtest toolkit

Tools for finding out what is wrong with the game, for developers and for playtesters.

| Tool | Open it with | Who sees it |
| --- | --- | --- |
| Developer panel | F4, the **Dev** button, or a gamepad's left stick click | Developers only |
| Bug reporter | F6, the **Report Bug** button, or D-pad left | Everyone |
| Studio tests | `lune run scripts/studio-test` | Nobody in the game: they run in a copy of it |
| Health check | `lune run scripts/health-check` | Runs on your computer |

## Switches

In `src/shared/Config/DevToolsConfig.luau`. Only `true` turns something on. Rebuild and publish after
a change: a running server does not notice it.

| Switch | Now | What it does |
| --- | --- | --- |
| `EnableDevToolkit` | On | The panel and every developer command. Off also turns off the next two |
| `EnableDevOverlay` | On | The live readings and the visualizers |
| `EnableAutomatedTestTools` | On | The panel's Tests tab |
| `EnablePlaytestFeedback` | On | The bug reporter. Works without the toolkit |
| `EnableExternalFeedbackWebhook` | **Off** | Also sends reports to a web address. See [below](#sending-reports-to-a-webhook) |

## Who is a developer

`src/server/DevTools/DevUserIds.luau`. Players cannot read this file.

- The account that owns the game. This does nothing when a **group** owns it, so list people by id.
- Anyone in `userIds`. The number is in a profile's address: `roblox.com/users/<UserId>/profile`.
- Anyone testing in Studio.

The server checks this again for every command. A changed client that asks anyway gets `NotAllowed`.

## The developer panel

| Tab | What it does |
| --- | --- |
| Teleport | Goes to any garage room, bay, lift, door, track section or typed coordinates, alone or with the car |
| Vehicle | Brings out, swaps, repairs and rights your own car, and tunes it |
| Visuals | Draws wheel rays, contact points, collision shapes, prompts and zones, and shows live readings |
| World | Doors, time of day, lighting and how many queued players a Showdown needs, **for everyone on the server** |
| Tests | Runs quick checks and says why any failed |
| Reports | Lists playtest reports and takes you to where each one happened |

- Teleporting moves you to a free spot near the target. If there is none, it says so and moves nobody.
- Tuning multiplies the car's normal numbers. It belongs to that one car, is never saved, and never
  changes `HandlingConfig`. Gravity is the exception: it changes for everyone until it is reset.
- The Showdown queue's minimum (1 to 12, normally 6 from `GameConfig.matchmaking`) lets a few testers
  start a match. It lasts until the server restarts and is never saved.
- To go to a place from a report, paste its line into the chat: `/teleport 0, 5, -120`.

A test in the Tests tab passes only if it checked something and every check held. `NOT TESTED` means it
could not run here, and says why.

## Playtest reports

The player picks a category and a severity and writes what happened. The form lists what will be sent
before they send it:

- their words, where they are, their car, and the last 10 seconds of driving as numbers;
- their frame rate, ping, screen size and kind of input;
- the newest warnings and errors;
- what the server measured itself, kept apart because a client can make things up.

It never records pictures, sound or chat. **Take Screenshot** asks Roblox to save a picture on the
player's own account. Roblox does not let a game read it, so ask for it separately.

Reports are saved in the `PlaytestReports_v1` DataStore. The player is told if saving failed. Then the
report only lasts until that server closes. Saving needs a **published** game. In Studio, it also needs
**Game Settings > Security > Enable Studio Access to API Services**.

A report holds the player's name and id. If Roblox asks you to erase a player's data, delete their
reports from that DataStore too.

### Sending reports to a webhook

Optional. Without it, reports are still saved.

1. In the Creator Dashboard, open the game and add a secret named `PlaytestReportWebhook`, with the web
   address as its value.
2. In Studio, allow HTTP requests in **Game Settings > Security**.
3. Set `EnableExternalFeedbackWebhook` to `true`, and publish.

**Never put the address in the code, in a commit or in a chat.** Anyone who has it can post there. The
game cannot read or print it, and it is never sent to players.

## Studio tests

They open Roblox Studio, play the game with real physics, and write a report:

```powershell
lune run scripts/studio-test
```

| Add this | To run |
| --- | --- |
| `garage`, `track`, `toolkit`, `lobby` | One group |
| `multiplayer` | Two players in one server |
| `switches` | The toolkit turned off, and with broken settings |
| `tuner_coupe_01`, or another vehicle id | Everything about one car |
| `track.tuner_coupe_01.full_lap` | One test, or every test whose id starts like this |
| `place` | Nothing: it builds `build/studio-test/manual.rbxl`, whose Tests tab has every test |

- It needs Windows and a Studio that is signed in. Leave the PC alone while it runs: Studio drops to
  about 5 frames a second when another window is active, and cars cannot be tested like that.
- If that happens, the run prints `WAITING` and goes on when the test window is active again. Click it,
  or leave the PC alone for 20 seconds and the script does it. A test that failed meanwhile runs again.
  After 10 minutes of waiting the rest is `NOT TESTED`.
- `track` takes several minutes for each car.
- The report is `build/studio-test/report.md`. The command fails unless every test passed or was skipped.
- It installs a small plugin for the run and removes it. If a run was stopped by force, delete
  `%LOCALAPPDATA%\Roblox\Plugins\AutomotiveShowdownStudioTest.rbxm`.
- The tests are only in those copies. `scripts/check` fails if one gets into the real game.

They cannot press real buttons, so they call the same code a button calls. They do not cover real
phones, real gamepads, internet delay, saving or the webhook.

### Adding a test

Server tests are in `tests/StudioTests/Server`, and what the player does is in `tests/StudioTests/Agent`.
Use `test.check(condition, "what should be true: what was measured")` for each thing you expect, and
`test.need` when the rest makes no sense without it. Always include the measured number.

## Health check

```powershell
lune run scripts/health-check
```

It looks for secrets, merge conflicts and forbidden calls, checks that every remote is handled and
documented, runs `scripts/check`, checks the built place, and validates the garage. It ends with what it
could not check. `quick` leaves out the garage's Python checks.

`docs/ci/game-checks.yml` runs it on GitHub. It is not active: see
[Development workflow](DEVELOPMENT_WORKFLOW.md#github).

## Adding a developer command

1. Add it to `commands` in `src/server/DevTools/DevCommands.luau`.
2. Treat `argument` as untrusted: check its type, range and that the thing exists.
3. Never run text as code, use it as a path, or let it name another player.
4. Add a button on the right page, and a case to `ToolkitTests` in both test folders.

## Limits

- Roblox gives scripts no CPU percentage, and no count of what a client has streamed in, so the panel
  does not show them.
- A developer command acts only on the developer who sends it, and their own car. Doors, light and
  gravity are shared.
- Before a public release, turn off `EnableDevToolkit` unless you want it there. Players could not use it
  either way.
