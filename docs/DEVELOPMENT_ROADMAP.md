# Development roadmap

Follow the [stationary release plan](SHOWDOWN_RELEASE_PLAN.md) for current milestones. The two-player competition is playable in Studio. See the [test instructions](../README.md#play-a-two-player-round).

## Earlier driving roadmap

| Phase | Goal | Status |
| --- | --- | --- |
| 0 | Project foundation | Done |
| 1 | First vehicle in the garage | Sprint 1 done; [remaining tests](TESTING_STRATEGY.md#studio-checklist-sprint-1) on real devices and with 12 players |
| 2 | Customization engine: parts, fitment, wheels, spoilers, kits, suspension, build format | Built; [remaining tests](TESTING_STRATEGY.md#studio-checklist-suspension) with two clients and on real devices |
| 2A | Asset pipeline, art direction, audit | Done |
| 2B | First complete vehicle: driving, driving camera, phone profiling | **Next** |
| 2C | Garage from the reference images: departments, bay screens, lounge, vehicle selection | Planned |
| 3 | Showdown match engine: phases, themes, selection, budgets, disconnects | Planned |
| 4 | Showcase and voting | Planned |
| 5 | Economy and persistence | Planned |
| 6 | Car meet, using the driving from 2B | Planned |
| 7 | Polish, devices, monetization, closed test, release | Planned |

A phase is finished when its features work in Studio with several clients, not when the code
is written.

## Next milestone: drive the Hoshi RS

**Goal:** a player gets into their customized Hoshi RS, drives it around a test area and returns it to
its bay, and other players see it move.

**Depends on:** nothing. ADR-007 and ADR-008 do not affect it.

### Tasks, in order

1. Compare Roblox's constraint-based and raycast suspension in current documentation and one small
   prototype. Record the choice as a decision.
2. A chassis built from `VehicleConfig`, separate from the body, that works with every stance and part.
3. Server control of who drives: only the owner, one driver, returned on exit, leaving or dying.
4. Input for keyboard, touch and gamepad, with a drive, exit and reset control.
5. A driving camera that hands over cleanly to and from the customization camera.
6. A simple test area outside the garage doors.
7. Wheels that turn and steer, following the stance.

### Acceptance criteria

- Every stance and part drives the same, because all of them are cosmetic. Tested automatically where
  possible.
- A client cannot drive, move or reset another player's car. Speed and position are checked on the
  server.
- The car recovers from being upside down or falling out of the world.
- Customizing works only while parked, and a drive never loses the confirmed build.
- Two clients see smooth movement. Mouse and keyboard, simulated phone and emulated gamepad all work.
- Frame rate and memory are measured on a real phone and the car budgets are settled. This needs a
  private test place, which the owner must approve.

## Decisions needed

| Decision | Needed before | Recommendation |
| --- | --- | --- |
| One place or several ([ADR-007](TECHNICAL_ARCHITECTURE.md#adr-007-world-layout-needs-approval-before-phase-3)) | Phase 3 | Several, sharing this code |
| Loaner vehicles ([ADR-008](TECHNICAL_ARCHITECTURE.md#adr-008-loaner-vehicles-in-showdown-needs-approval-before-phase-3)) | Phase 3 | Allow borrowing in Showdown |
| Own profile code or a library such as ProfileStore | Phase 5 | Evaluate then; a library is a new dependency |

## Risks

| Risk | Impact | Response |
| --- | --- | --- |
| Original car models take longer than code | Blocks visual quality | Prove the contract with a blockout, then finish one car before starting others |
| 12 detailed cars on low-end phones | Unplayable for much of the audience | The Hoshi RS is over its triangle and part targets. Profile it on a phone before modelling a second car |
| Streaming hides showcase cars | Empty stage on camera | Request streaming before each presentation; test in Phase 4 |
| Waiting for 10-12 players early on | Empty matches | Start from 2 players and fill as more join |
| Votes driven by friendship | Feels unfair | Minimum voters, hidden scores, later pattern checks |
| Data loss or duplication | Destroys trust | Session locks and failure tests before any release |
| Too much in the MVP | Never ships | Work in vertical slices and hold the MVP scope |

## Sprint 1: first vertical slice (done 2026-12-13)

**Goal:** a player joins, enters a simple garage, spawns an original vehicle, rotates the
camera around it, opens the customization interface, changes the paint color and sees it
applied.

### Tasks, in order

1. **Garage blockout.** A compact room with a lit display pad and a spawn point facing it.
   Replaces the temporary `Foundation` floor.
2. **Hoshi RS blockout.** An original car shape built to the model contract, with all wheel and
   slot attachments and `Paintable` tags. It proves the pipeline. Final modelling in Blender
   follows once the slice works.
3. **Model check.** A server startup check that each available base model meets the contract.
4. **VehicleService.** Spawn on the pad, one car per player, cleaned up on leaving. Until
   profiles exist in Phase 5, only Starter vehicles may be spawned.
5. **Paint rules.** Shared validation of color and finish. No Roblox services, with automated
   tests.
6. **Remotes.** `SpawnVehicle` and `SetPaint` (now `SetBuild`), validated and rate-limited.
7. **CameraController.** Orbit and zoom for mouse, touch and gamepad, with limits, and a
   guaranteed return to the normal camera.
8. **Customization interface.** Open and close, color swatches, finish choice, confirm and
   reset. Designed for phone size first.
9. **Preview flow.** Instant local preview, server confirmation, and revert if refused.

### Done when

- The goal works from a fresh join, with mouse, touch emulation and gamepad.
- With two clients, each sees the other's confirmed paint and cannot change the other's car.
- `SetPaint` refuses a bad color, an unknown finish, a wrong type and calls made too quickly.
- Leaving removes the car. Dying or closing the interface restores the camera.
- All automated checks pass and the Studio results are recorded.

### Not in this sprint

Other vehicles, other parts, driving, saving, budgets, currency and finished art.
