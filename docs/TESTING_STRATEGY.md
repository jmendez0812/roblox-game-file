# Testing strategy

## Two-player competition

Run `lune run scripts/studio-test multi.round` in a signed-in Windows Studio environment.
This runs two clients through three consecutive rounds using the actual UI callbacks. It checks
the confirmed paint on the frozen entries, refuses self votes, verifies the opposing client
can view the car, checks scores of 4.40 and 3.60, and checks showroom return and stage cleanup.
Manual [two-window instructions](../README.md#play-a-two-player-round) cover player input.

## Stationary release checks

Run each Studio command separately. Reports in `build/studio-test/report.md` are replaced on each run.

| Argument to `lune run scripts/studio-test` | Mode | Verified on this branch |
| --- | --- | --- |
| `parked` (default) | Stationary | 33 checks across five cars, including blocked driving remotes, shutter positions, paint, return and despawn |
| `lobby` | Stationary | All seven tests passed including travel, queue controls and terminal |
| `multi.lobby` | Stationary | Two clients shared and left one queue |
| `car.tuner_coupe_01.ownership` | Temporary driving copy | Driver acquired physics control, exited and left the car parked |

The Lune service tests simulate both cancellation and disconnection at the countdown deadline.
A real six-player match and device performance still need separate verification.

## What runs where

| Layer | Tool | Covers | Cannot cover |
| --- | --- | --- | --- |
| Static | StyLua, Selene, luau-lsp | Formatting, common mistakes, types, module references | Behaviour |
| Automated | Lune | Rules, configuration, built place structure | Physics, rendering, replication, input |
| Studio, automatic | `lune run scripts/studio-test all` | Every car in the garage and on the track, the toolkit, two players | Real input devices, internet delay, saving, how it looks |
| Studio solo | Test mode | Interface, camera, spawning, one client | Multiplayer timing |
| Studio multiplayer | Server & Clients mode, player count above 0 | Replication, voting, disconnects | Real latency, devices |
| Published test place | Real devices | DataStores, teleports, purchases, performance | |

The first two run with `lune run scripts/check`. A pass there does not mean a feature works in
Roblox.

## Writing automated tests

Put specs in `tests/<Area>Tests/<Module>.spec.luau`. A spec returns a list of
`{ name, run }`, and a test fails by throwing. `TestKit` has a few helpers. Inject time and
randomness instead of waiting or repeating, as `RateLimiter` does with its clock.

Test rules that would hurt if broken. Planned areas:

| Area | Must cover |
| --- | --- |
| Vehicle | Cost totals, build save and load (fitment and rejected builds are covered) |
| Match | Every transition, timeouts, leaving in each phase, too few players |
| Voting | The formula, self-votes, duplicates, ties, missing votes |
| Economy | One payout per match, no negative balances |
| Data | Migrations, defaults, damaged data, lock takeover |

## Studio checklist: foundation

Passed on 2026-12-13 as part of the sprint 1 run below.

## Studio checklist: sprint 1

Run on 2026-12-13 in Studio, version 0.2.0.

- [x] Fresh join: spawn in the garage, bring out the car, customize, confirm paint.
- [x] Mouse and keyboard: drag, wheel, buttons, C to open.
- [x] Touch, simulated iPhone XR, landscape and portrait: tap, drag, scroll, confirm.
- [x] Gamepad, emulated: Y, D-pad, A, right stick, B.
- [x] Reset, and closing without confirming, restore the confirmed paint.
- [x] Dying while customizing closes the panel and restores the camera.
- [x] Two clients see each other's confirmed paint.
- [x] Leaving removes the car.
- [x] A refused paint request reverts the preview and shows a readable message.
- [x] The server refuses: paint with no car, unowned vehicle, unknown vehicle, missing vehicle id,
      bad color, unavailable finish, wrong type, missing paint, and calls made too quickly.

Not tested yet:

- [ ] Pinch zoom, gamepad trigger zoom, and C to close.
- [ ] A small phone, a tablet, and any real device. Frame rate has not been measured.
- [ ] 12 players with 12 cars.

## Studio checklist: wheels and spoilers

Run on 2026-12-13 in Studio, version 0.3.0.

- [x] All four wheels and three spoilers preview in the right place, facing outward.
- [x] Confirming fits the parts and leaves no preview behind. Closing restores the confirmed build.
- [x] Mouse; simulated iPhone XR, landscape and portrait; emulated gamepad through the tabs.
- [x] Two clients: a build confirmed while the other player is customizing stays hidden there, then
      appears with its parts when they close.
- [x] The server refuses: wrong-slot part, unknown slot, unknown part, missing paint, missing parts,
      wrong types, a list instead of slots, and calls made too quickly. The car is unchanged.

Not tested yet:

- [ ] Closing and reopening while a confirm is still waiting. The local server answers too fast.
- [ ] Everything listed as untested for sprint 1.

## Studio checklist: body kits and new models

Run on 2026-12-14 in Studio, version 0.4.0.

- [x] The car and every mesh face the right way, at the right size, with no gaps at the panels.
- [x] All three hoods and all four wheels. The Track front, rear and skirts, and the GT wing.
- [x] A build with every area changed is confirmed by the server.
- [x] Tab row by mouse, by arrow and swipe on a simulated iPhone XR, and by emulated gamepad.
- [x] iPhone XR, landscape and portrait: preview and confirm.
- [x] Gamepad B closes and restores the confirmed build.
- [x] Garage and lighting. No lighting migration notice when the place opens.

Not tested yet:

- [ ] The Street front, rear and skirts, in Studio. They were checked in Blender.
- [ ] Two clients with body kits.
- [ ] Frame rate on a real phone, and with 12 cars. The car is over its budget, so do this first.

## Studio checklist: suspension

Run on 2026-12-14 in Studio, version 0.5.0.

- [x] Factory, Lowered and Slammed preview correctly. Wheels stay on the ground and lean inward.
- [x] Slammed with Track front and skirts: nothing touches the floor.
- [x] Parts fitted while Slammed sit at the lowered height. The Street Wing fits.
- [x] Confirm, reset, close without confirming, and reopen.
- [x] iPhone XR, landscape and portrait: preview and confirm.
- [x] No errors in the client console.

Not tested yet:

- [ ] Two clients: each sees the other's confirmed stance.
- [ ] Reaching the Stance tab with a gamepad. It uses the same tab row and list as the parts.
- [ ] Slammed with the Street front, rear and skirts, the Track rear, or the Aero Disc and Bronze
      Eight wheels.

## Studio checklist: unified place

Run on 2026-12-15 in Studio on a PC with one player. Use the
[bug-hunt checklist](PLAYTEST_GUIDE.md#5-bug-hunt-checklist) for the rest.

| Check | Result |
| --- | --- |
| Arriving, the car picker, bringing out and swapping cars, opening the customization panel | Passed |
| Each car up a scissor lift from both ends, and onto the dyno and the alignment rack | Passed after a fix. A temporary script drove, with the hero cars on the dyno and rack removed |
| Each car through all three track doors, the gate and onto the track | Passed, driven by the same script at about 17 mph |
| Getting out on a lift, in the lobby and on the track | Passed |
| Sign text | Passed after a fix |
| A full lap, Reset and Return on the track, several players, phone, gamepad, frame rate | Not run |

`scripts/build-place`
measures boxes, so it cannot show how cars feel, how the lobby looks, or how fast it runs.

## Automatic Studio tests

Run on 2026-12-16 on a PC, with `lune run scripts/studio-test`.

| Part | Result |
| --- | --- |
| Everything, in one run | 119 of 121 passed, at `01c17ee`. Both failures were mistakes in the tests |
| `track.tuner_coupe_01.reset` | The server reset the teleported car three times, but the test moved it again before looking. Fixed, then passed 3 of 3, and once with each other car |
| `broken.driving` | One long frame made the standing car dip just as its height was read. The test now takes the middle of a second of readings. A 0.12 s freeze failed the old test and passes the new one |

The whole suite was not run again after those two fixes.

The Boulderjack and the Solvane cannot take the track's tightest hairpins inside the lane: their turning
circle is wider than the bend. The test allows for that.

Not tested: real phones and gamepads, internet delay, more than two players, saving reports, the webhook,
and how the panel looks.

## Studio checklist: lobby foundation

Run on 2026-12-18 on a PC, with `lune run scripts/studio-test lobby`, one player.

| Test | Result |
| --- | --- |
| `lobby.arrival`: a new character starts in the showroom; the garage spawn is off; the featured car has no seats or prompts and is anchored | Passed |
| `lobby.menu`: every navigation screen and Settings open, and Back returns home | Passed |
| `lobby.quickplay`: Play Showdown opens the panel; Find Match queues; the panel counts players and states the minimum; Cancel Search leaves; Close hides it | Passed |
| `lobby.terminal`: the arena terminal's prompt opens the same panel, labelled as the terminal, and queues and leaves the same queue | Passed |
| `lobby.explore`: Explore Lobby closes the menu and gives the camera back; the menu button reopens it | Passed |
| `lobby.travel`: My Garage travels to the garage, and Back to Showroom returns | Passed after a fix: the button showed before the trip had finished, and a press then was ignored |
| `lobby.rules`: duplicate joins, unknown and wrong-type sources, a terminal out of reach, a fourth request at once, leaving twice and an unknown destination are refused; the profile says it is not saved | Passed |

| `multi.lobby.queue`: two players join one queue, are counted, do not start a match, and leave | Passed after a fix: it ran after `multi.leaving`, which removes the second player. Lobby tests now come first |

Regression runs the same day, after the lobby change:

| Run | Result |
| --- | --- |
| `studio-test garage` | 58 of 59 passed. `car.tuner_coupe_01.build` was refused as `RateLimited`: with five cars, the build tests sent `SetBuild` faster than its limit refills. Each build test now waits two seconds; `car.tuner_coupe_01.build` then passed alone. The five in a row were not run again |
| `studio-test multi` | 8 of 8 passed over two runs. `multi.cars` failed once when Studio itself logged "Failed to load plugin permissions from cloud", and passed when run again |

After the screenshot fixes, `studio-test lobby` passed 7 of 7 again, and the menu was checked by eye in
a 1736 × 764 window and the Device Simulator's iPhone 17 Pro ([screenshots](LOBBY_FOUNDATION.md#screenshots)).

Not tested: a tablet, a 1080p screen, a real phone, a gamepad, six or more players
forming a match, a player leaving while queued (covered by the `QueueRules` tests and the service's
`PlayerRemoving` handler, not in Studio), and a Roblox party.

## Device coverage

Before finishing any interface work, check it in Studio's device emulator as a small phone, a
tablet and a 1080p screen, and complete it once using only a gamepad.
