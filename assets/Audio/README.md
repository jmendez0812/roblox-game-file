# Audio

Two workshop effects are ready for owner upload. The MP3 masters are local in `build/workshop-audio/` and available from the ElevenLabs flow below. Each uses the existing UI sound group and master volume. Both remain silent in Roblox until assigned approved asset IDs.

| File and cue | Trigger | ElevenLabs generation |
| --- | --- | --- |
| `Pickup.mp3` | Collect a department order | `09wwVj7CUpcX6QfDrn54` |
| `Install.mp3` | Server accepts a complete order | `XL2LOYfFwZpOXoTA4nYi` |

Generated with ElevenLabs Sound Effects v2 in [Workshop Foley](https://elevenlabs.io/app/flows/DdKPC4dOfnyoWoOZe9RC). Check the account license before commercial release. Grant audio access to the experience when importing.

## Phase 3.2 spatial masters

The [Workshop Foley flow](https://elevenlabs.io/app/flows/DdKPC4dOfnyoWoOZe9RC) contains the raw ElevenLabs Sound Effects v2 takes. The processed mono 44.1 kHz MP3s are in the local `build/workshop-audio/Ready` directory and `build/WorkshopFoley.zip`. Keep the masters outside Git until distribution rights are confirmed.

| Cue | Selected generation | Playback |
| --- | --- | --- |
| Pump | `LBk6AjrvOxRmluadNg3q` | Loop while moving, lower pitch on descent |
| Impact | `upO2EpbtceXEvSR3481M` | One burst per socket contact |
| Ratchet | `YHSH9LXb3N2GSR5F9DJp` | One short series of pawl clicks per stroke |
| Spray | `WcVy6zRcnt59gi4nIIqj` | Air hiss during paint passes |

Upload the **Ready** clips to the experience owner's Roblox account, grant the experience access and enter each approved ID in the matching AudioConfig cue. The spatial player uses bundled layers until the corresponding master loads. Test the mix near the vehicle and at the next bay. The latch still uses the bundled clip.

## Spatial workshop effects

`src/client/UI/WorkshopAudio.luau` uses Roblox's bundled `action_falling.ogg`, `volume_slider.ogg` and `action_jump_land.mp3` under `rbxasset://sounds/`. A filtered loop and pitched tone follow hydraulic travel, with a short latch sound at each end. The mechanic's tool uses timed pulses or an air hiss. Effects attenuate from 7 to 40 studs and follow the interface sound volume. These fallback effects require no owner uploads. The separate Pickup and Install confirmation cues still need uploaded IDs.

## How a sound gets into the game

1. Make or license the sound (see [Sources](#sources)). Keep the source file in the folder for its area,
   below, so it can be remade or edited later.
2. Upload it to Roblox from the owner's account (Creator Hub, or Studio's Asset Manager). Roblox
   moderates audio, so allow time before it can play.
3. Put the `rbxassetid://…` id in the cue's `assetId` in
   [`src/shared/Config/AudioConfig.luau`](../../src/shared/Config/AudioConfig.luau). Nothing else changes:
   `UiSounds.play(cue)` finds it.
4. Play it in Studio at the volume set in `AudioConfig`, and adjust `volume` there, not in the file.

A cue with an empty `assetId` is silent on purpose. Never fill one with a stand-in sound: an empty id is
how the game, the Settings screen and this page tell finished sound from missing sound.

## Folders

| Folder | What goes there | Played by |
| --- | --- | --- |
| `Lobby/` | Showroom ambience: room tone, distant garage work, a quiet engine idle near the display car | Not wired yet: needs an `AudioEmitter` in the showroom |
| `UI/` | Hover, select, confirm, back and error clicks | `UiSounds`, from every lobby button |
| `Matchmaking/` | Joined queue, left queue, match found | `LobbyController`, when the queue state changes |
| `Showcase/` | Stingers and reveals for the runway and podium | Phase 4 |
| `Customization/` | Part fitted, paint applied, build confirmed | Practice shop run pickup and install events |
| `Music/` | Lobby loop, results, podium | Not wired yet |

Commit source files only if they are small (under 2 MB each) and licensed for the repository. Larger
masters belong outside Git, with a note here saying where.

## Cues in use

| Cue | Folder | Character | Length | Loudness |
| --- | --- | --- | --- | --- |
| `Hover` | UI | Very soft, short tick, high and clean | Under 0.08 s | Quietest of all |
| `Select` | UI | Firm click, like a switch on a dashboard | Under 0.12 s | Medium |
| `Confirm` | UI | Two-step rising chime with a light mechanical edge | Under 0.4 s | Medium |
| `Back` | UI | Short falling click, softer than `Select` | Under 0.12 s | Medium-low |
| `Error` | UI | Low, muted double buzz, never harsh | Under 0.3 s | Medium |
| `QueueJoined` | Matchmaking | Turbo spool or rising synth swell that resolves | 0.6–1.0 s | Medium-high |
| `QueueLeft` | Matchmaking | The same swell reversed and shortened | Under 0.5 s | Medium |
| `MatchFound` | Matchmaking | A confident hit with a short engine rev | 1.0–1.5 s | Loudest UI cue |

The identity is a premium showroom: clean, mechanical and calm. Avoid arcade sounds, cartoon effects and
loud bass. Every UI cue must be comfortable to hear a hundred times, so `UiSounds` varies the pitch a
little on each play.

Volume groups (`group` in `AudioConfig`) become `SoundGroup`s named `LobbyUI`, `LobbyAmbience` and
`LobbyMusic` in `SoundService`. The Settings screen's sound switch sets their volume.

## Sources

- **ElevenLabs** (sound effects and music). An ElevenLabs connection is available to Claude Code on the
  owner's PC, but generating spends the owner's credits, so it is only used when the owner asks. The
  descriptions in the table above are written to be used as prompts.
- **Roblox's audio library**, for licensed sounds that are free to use on Roblox.
- Recordings or purchases with a license that allows use in a Roblox game. Record the license here.

No real manufacturer's engine recordings marketed under the manufacturer's name: the same rule as for
models applies.

## Not done yet

- Pickup and Install still need approved Roblox asset IDs.
- The showroom has no ambience or music, and nothing plays engine sounds in the lobby.
- Showcase and other customization cues remain open.
