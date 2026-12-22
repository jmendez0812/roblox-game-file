# Showdown presentation playtest

Build with `lune run scripts/build-place` and open `build/place.rbxl`. In Studio, start Server & Clients with two players. For a spectator, add a third client and leave it in the showroom, outside the queue.

1. On both competitors, choose Play Showdown and find a match. Choose different cars. The opening grid shows the selected loaners before editing. Skip on one screen and check that the other screen keeps tracking the cars.
2. Choose a contrasting paint color on each car. On the Solvane GT, fit Twin Oval under Exhaust. Lock both builds. Look for a rear close-up labeled Twin Oval on the Solvane. A stock exhaust should never receive that label.
3. In the showroom, use **Watch Live** during a presentation. The camera joins the current shot. Leave and rejoin. The spectator has no ballot. After the opening grid, the spectator returns to the showroom during building and can watch again when judging starts.
4. Give one car 5 / 4 / 4 and the other 3 / 4 / 4 in Style, Theme and Creativity. Expect 4.40 and 3.60. Repeat with identical ballots for shared first place. Each match stands alone. If a build receives no votes, the event has no winner.
5. Check that the camera and controls return after results. Repeat with one competitor leaving during a reveal. Check both remaining screens and queue again.

## Automated Studio coverage

Run each command separately with Studio available.

| Command | Coverage |
| --- | --- |
| `lune run scripts/studio-test multi.round` | Three consecutive two-player matches, real ballots, paint, close-ups, local skip, tie and return |
| `lune run scripts/studio-test multi.broadcast` | Dedicated three-client session, synchronized viewing, rejected spectator action, rejoining and competitor disconnect |
| `lune run scripts/studio-test multi.lifts` | Concurrent garage work and recovery |
| `lune run scripts/studio-test lobby.shoprun` | Tablet, pickup, cancellation and installation |

## Extending the show

`MatchHandoff` owns phase start times, deadlines, snapshots and scores. The public `ShowdownLive` attribute carries only presentation state. The director reads server time and mounts at most two local anchored models. The opening grid is discarded before editing. Judging uses the server-confirmed locked builds.

For new cosmetic slots, supply a named mounting attachment and part definition through the vehicle pipeline. Adjust the offset in `ShowdownDirector.details` when a new slot needs a different angle. Test the stock and fitted versions. The first two details run during the five-second showcase. Further cuts can run while ballots are open, so a fast vote may end the sequence early.

`ShowdownAudio` layers bundled clips through the presentation volume group. For a listening pass, check the level of the spatial rev on each pad, the verdict chord, mute behavior and silence on leaving. The automated audio check covers room playback only.
