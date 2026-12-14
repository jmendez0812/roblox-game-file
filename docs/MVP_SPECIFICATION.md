# MVP specification

The first public release. Anything not listed here waits until this works.

## Scope

| Area | Included |
| --- | --- |
| World | One garage hub, one Showdown arena, one car meet |
| Vehicles | One tuner coupe, one sports coupe, one off-road pickup |
| Customization | Paint, wheels, spoilers, basic body kits, suspension presets, preview, saving |
| Showdown | Up to 12 players, five themes, selection, five-minute build, budget, showcase, voting, results, rewards |
| Car Meet | Spawning, display parking, social interaction, basic voting |
| Progression | Currency, XP, reputation, owned vehicles, saved builds, persistent profiles |
| Platforms | PC, mobile, console |

## Not in the MVP

Performance tuning, chrome and pearlescent paint, lighting options, decals, interiors,
personal garages to visit, themed events, trading, and the monetization catalogue.

## Acceptance criteria

### Customization

- A change is visible to the player in under 100 ms, before the server answers.
- A part that does not fit the vehicle can never be applied, even by a modified client.
- A build saved in one session loads identically in the next.

### Showdown

- A 12-player match completes every phase without manual intervention.
- Nobody can vote for themselves, vote twice for one car, or vote outside the voting phase.
- Scores match the documented formula and are calculated only on the server.
- Each participant is rewarded exactly once, including when players disconnect.
- The player's normal camera always returns after a showcase, however it ends.

### Persistence

- Coins, XP and vehicles survive leaving, server shutdown and a failed save that is retried.
- Joining a second server quickly cannot duplicate or lose data.

### Performance targets

Targets to measure against, not measured results. Test with 12 players and 12 customized cars.

| Device | Target |
| --- | --- |
| Low-end phone | 30 FPS or better |
| Recent phone, console, PC | 60 FPS |
| Server | Steady 60 Hz heartbeat |

### Input

Every screen can be completed with only a mouse and keyboard, only touch, or only a gamepad.

## Release gate

All criteria pass in a closed test with at least ten real players on mixed devices.
