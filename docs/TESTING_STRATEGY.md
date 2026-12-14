# Testing strategy

## What runs where

| Layer | Tool | Covers | Cannot cover |
| --- | --- | --- | --- |
| Static | StyLua, Selene, luau-lsp | Formatting, common mistakes, types, module references | Behaviour |
| Automated | Lune | Rules, configuration, built place structure | Physics, rendering, replication, input |
| Studio solo | Play | Interface, camera, spawning, one client | Multiplayer timing |
| Studio multiplayer | Local server with several clients | Replication, voting, disconnects | Real latency, devices |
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
| Vehicle | Part fitment, cost totals, build save and load, rejected builds |
| Match | Every transition, timeouts, leaving in each phase, too few players |
| Voting | The formula, self-votes, duplicates, ties, missing votes |
| Economy | One payout per match, no negative balances |
| Data | Migrations, defaults, damaged data, lock takeover |

## Studio checklist: foundation

Not yet run.

- [ ] `build/AutomotiveShowdown.rbxl` opens without errors.
- [ ] The Rojo plugin connects to `rojo serve`, and a file edit appears in Studio.
- [ ] Play: the character stands on the floor rather than falling.
- [ ] Output shows `[Server] Automotive Showdown 0.1.0 ready`.
- [ ] Output shows `[Client] Connected to Automotive Showdown 0.1.0`.
- [ ] No red errors in Output.

## Device coverage

Before finishing any interface work, check it in Studio's device emulator as a small phone, a
tablet and a 1080p screen, and complete it once using only a gamepad.
