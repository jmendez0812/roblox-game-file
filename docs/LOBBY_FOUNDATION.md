# Lobby foundation

The first thing a player sees: the showroom, its main menu and the Showdown queue. Version 0.7.0.

## What a player gets

1. They arrive in the **showroom** with the main menu open. The camera frames the featured Hoshi RS
   turning on its display platform and sways slowly.
2. **Play Showdown** opens the matchmaking panel. **Find Match** joins the queue; the panel shows players
   found out of 12, the minimum of 6 and the 10–12 target, how long they have waited, the countdown once
   there are enough, and any refusal in words. **Cancel Search** leaves. **Hide** keeps them queued, and a
   pill at the top of the screen brings the panel back. For testing with fewer players, a developer can
   lower the minimum in the F4 panel's World tab (Showdown queue), on that server until it restarts.
3. **Explore Lobby** (or M, or the gamepad's D-pad up) closes the menu and hands back walking. The
   **Showdown Arena** terminals, either side of the arena doors, open the same panel. The **My Garage**
   console travels to the garage.
4. In the garage everything works as before, plus a **Back to Showroom** button.

Navigation: Home, My Garage, Collection, Rankings, Store, Party & Friends, Events, and Settings from the
gear by the profile. Gamepad B goes back one step. On screens narrower than 1,000 design units the
navigation moves to a scrolling row along the bottom.

## What is real and what is not yet

| Part | State |
| --- | --- |
| Queue: join, cancel, counts, minimum, countdown, parties, disconnects, rate limits | Real, on the server |
| A formed match | Marked only: players see **Match found** for six seconds, then stay in the lobby. Showdown matches are Phase 3 |
| Queue across servers | Not built. One server's players queue together (see [ADR-013](TECHNICAL_ARCHITECTURE.md#adr-013-a-separate-showroom-lobby-with-a-menu-first-interface-accepted)) |
| Profile: level, experience, Show Coins, record, rank | Real numbers from the server, all zero. Nothing awards them before Phase 3, and nothing is saved before Phase 5. The card says **Not saved yet** |
| My Garage | Travels to the garage and lists the cars a player may drive |
| Collection | Every car, with which are available and what locked ones will need |
| Rankings, rankings wall | Empty states: no ranked matches exist |
| Store | Says it is not open and that purchases will never affect judging |
| Party & Friends | The player's Roblox party in this server and a working **Invite Friends** prompt |
| Events | The themes a Showdown can draw. Timed events come later |
| Settings | Reduce motion (stops the camera sway and turntable) and interface sounds. Not saved between servers |
| Sound | Every cue is wired and silent: see [Audio](../assets/Audio/README.md) |

No test data is shown anywhere. Every number on screen comes from the server.

## How it is built

| Piece | Where |
| --- | --- |
| Showroom geometry | `scripts/blockouts/Showroom.luau`, built into `world/Showroom.rbxm` by `lune run scripts/build-blockouts` |
| Queue rules, without Roblox services | `src/shared/Matchmaking/QueueRules.luau`, tested by `tests/MatchmakingTests` |
| Queue service, terminal reach, state attributes | `src/server/Services/MatchmakingService.luau` |
| What happens to a formed match | `src/server/Services/MatchHandoff.luau` |
| Profile | `src/server/Services/ProfileService.luau` |
| Spawn, featured car, travel | `src/server/Services/LobbyService.luau` |
| Settings | `GameConfig.matchmaking`, `GameConfig.progression`, `GameConfig.lobby`, checked by `ConfigValidator` |
| Client queue view, the only join and leave requests | `src/client/Controllers/MatchmakingController.luau` |
| Menu camera, turntable, prompts, travel, where the player is | `src/client/Controllers/LobbyController.luau` |
| Design system | `src/client/UI/Lobby/Style.luau` |
| Menu, screens, matchmaking window | `src/client/UI/Lobby/MainMenu.luau`, `Screens.luau`, `MatchmakingPanel.luau` |
| Studio tests | `tests/StudioTests/Server/LobbyTests.luau`, `tests/StudioTests/Agent/LobbyTests.luau` |

Quick Play and the terminals both call `MatchmakingController.join`, which sends `JoinQueue` with
`"QuickPlay"` or `"Terminal"`. The server keeps one queue and decides everything: membership, the
player's party, whether a terminal is in reach, and when a match forms. Clients read the queue from
attributes on `ReplicatedStorage.MatchmakingState` and on their own player. Remote details:
[NETWORKING_SECURITY.md](NETWORKING_SECURITY.md#remote-inventory).

The lobby looks for the showroom by name. A place without one keeps the old behaviour: players arrive
in the garage and no menu shows.

### Design system

Colours: background `#101419`, surface `#191F26`, panel `#202832`, accent `#299DFF`, soft accent
`#65C7FF`, text `#FFFFFF`, muted text `#AAB6C2`, success `#35C78A`, warning `#E8AD4B`, danger
`#E45B63`. Titles use Michroma; body text uses Builder Sans.

The whole interface is laid out in design units and scaled by one `UIScale`, so a design unit is a pixel
on a 1280 × 720 screen and larger on bigger ones. Phones see at least 600 units of height. Buttons are at
least 48 units tall, show hover, press, gamepad selection and disabled states, and play a sound cue.
Menus keep clear of Roblox's own top bar with `ScreenInsets`.

### The future customization tablet

Nothing in the lobby is shared with it except `Style`, which it may use. It should live in its own
controller and screen, open with T, a touch button and a gamepad button, and send its requests through
the existing `SetBuild` path. The lobby only blocks garage customization while the player is in the
showroom, with `CustomizationController.setBlocked(true, "Lobby")`, which the tablet can use too.

## Testing it in Studio

1. `lune run scripts/build-place`, then open `build/place.rbxl`, or run `rojo serve` with Studio open.
2. Play. Check, on a PC window first:
   - the menu shows over the showroom, the car turns, and the camera sways slowly;
   - every navigation entry opens its screen and Back returns home;
   - Play Showdown, Find Match, Cancel Search and Hide each do what they say;
   - Explore Lobby, walk to a terminal at the arena doors, press E: the same panel opens;
   - walk to the My Garage door and press E, then use Back to Showroom.
3. Device Simulator: a phone in landscape, a tablet, and 1920 × 1080. Nothing should overlap or fall off
   screen, and the navigation should become a bottom row on the phone.
4. With a gamepad: the selection starts on Play Showdown, B goes back, D-pad up toggles the menu.
5. Test → Clients and Servers with 2 players: both queue, the panel says 2 / 12, and no match starts.

`lune run scripts/studio-test lobby` does most of this by itself, and `studio-test multi.lobby` checks two
players in one queue. A queue of six or more can only be tested with real players or a local server of
six. Results of the last run are in [TESTING_STRATEGY.md](TESTING_STRATEGY.md).

## Screenshots

Taken 2026-12-18 in a Studio playtest of `build/place.rbxl`, after the fixes below: a 1736 × 764
window, and the Device Simulator's iPhone 17 Pro (a 750 × 381 game view) for 09–11. They are in
[`previews/lobby`](previews/lobby). 06 and 08 are from the first set, before the fixes; nothing they
show changed.

| | |
| --- | --- |
| [Main menu](previews/lobby/01-main-menu.jpg) | [Matchmaking, ready](previews/lobby/02-matchmaking-ready.jpg) |
| [Matchmaking, searching](previews/lobby/03-matchmaking-searching.jpg) | [Collection](previews/lobby/04-collection.jpg) |
| [Rankings](previews/lobby/05-rankings.jpg) | [Explore Lobby](previews/lobby/06-explore-lobby.jpg) |
| [Arena terminal](previews/lobby/07-arena-terminal.jpg) | [Terminal's matchmaking panel](previews/lobby/08-terminal-matchmaking.jpg) |
| [Phone: main menu](previews/lobby/09-phone-main-menu.jpg) | [Phone: matchmaking](previews/lobby/10-phone-matchmaking.jpg) |
| [Phone: Collection](previews/lobby/11-phone-collection.jpg) | |

### What the first screenshots showed, and the fixes

1. **Too small on phones.** The interface scaled to 0.54 on the iPhone 17 Pro, so navigation buttons
   were about 24 pixels tall. `Style.canvas` now keeps it at 0.85 or more wherever the screen is at least
   340 pixels tall, and the compact layout makes room: on that phone navigation buttons are 37 pixels
   tall, and an open screen covers the brand and profile card, so it has 248 pixels of height, not 170.
2. **The terminal screens read "SHOWDO".** The title is smaller and fits: "SHOWDOWN".
3. **The content panel covered the "Not saved yet" tag.** The tag now sits beside the profile card.
4. **The terminal screens' text showed through the content panel.** The panel is opaque.
5. **The matchmaking backdrop left a bright strip** under Roblox's top bar. The dimming now reaches
   past the safe area and covers the whole screen.

Still open: **the look is darker and plainer than the references.** Walls are flat black, and the cyan
edge lights bloom strongly in the menu camera's view, which is near the "excessive neon" the brief
warns about.

The terminal's "press E" prompt does not appear in Studio's screen captures, but the game shows it,
and pressing E opened the panel. In the Device Simulator, clicks sent by the Studio MCP missed the
buttons, so the phone screens were opened with the keyboard instead.

## Remaining work

- Phase 3: a real match behind `MatchHandoff.start`, and the competition garage it leads to.
- [ADR-007](TECHNICAL_ARCHITECTURE.md#adr-007-world-layout-needs-approval-before-phase-3): one place or
  several. A cross-server queue (MemoryStoreService, TeleportService) follows that decision.
- Player saves (Phase 5): real profile numbers, owned cars and saved settings.
- Sounds for every cue, showroom ambience and music.
- Global and seasonal rankings once matches award results.
- An imported mesh showroom in place of the Part blockout, if the blockout is not polished enough.
- The customization tablet.
