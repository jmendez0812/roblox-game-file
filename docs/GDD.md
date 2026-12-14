# Game design document

## Concept

Automotive Showdown is a multiplayer car customization and competition game: *Dress to
Impress, but with cars.* Creativity is the main competitive advantage. A player should feel
they built their own car, not that they picked a preset.

The audience is casual Roblox players first, with enough depth to keep car enthusiasts.

Dress to Impress, Forza Horizon and real car meets are inspirations for mechanics and
presentation only. Nothing is copied from them.

## Pillars, in priority order

1. **Vehicle customization:** deep, modular and satisfying.
2. **Competition:** themes, timers, showcases and voting.
3. **Social interaction:** showing cars, meeting people, visiting garages.
4. **Progression:** persistent collections, builds and rewards.
5. **Monetization:** fair, and mostly cosmetic.

## Core loop

Join, pick a vehicle, receive a theme, customize within time and budget, present, vote,
earn rewards, unlock more, then play again or relax at a car meet.

## Game modes

Both modes share vehicles, customization, profiles, inventory and progression.

### Showdown

The main mode: a structured match for up to 12 players.

| Phase | Length | What happens |
| --- | --- | --- |
| Waiting for players | Until 2 or more join | Players gather |
| Intermission | 20 s | Upcoming match is announced |
| Theme reveal | 8 s | Theme is shown |
| Vehicle selection | 20 s | Players pick an eligible vehicle |
| Customization | 5 min, set per theme | Players spend a temporary budget |
| Showcase | 12 s per vehicle | Cinematic presentation, in groups of six |
| Voting | 40 s per group | Players rate the group they just saw |
| Results | 15 s | Scores, winners and rewards |
| Cleanup | 5 s | Vehicles removed, players returned |

With 12 players, Showcase and Voting each run twice, once per group, and a full match takes
just under 10 minutes. Voting straight after each group is a
[proposal](TECHNICAL_ARCHITECTURE.md#adr-006-vote-after-each-group-of-six-proposed-for-phase-4)
that keeps the cars fresh in memory. Lengths are starting points in `GameConfig`.

### Car Meet

A relaxed social space with no required rounds. Players drive, park in display spaces, inspect
builds, invite friends, take screenshots and join optional voting or themed events.

## Themes

Themes are data: name, description, eligible categories, allowed finishes, budget, length,
environment and reward multiplier. The MVP has five:

| Theme | Eligible categories |
| --- | --- |
| Midnight Street Racing | All |
| Clean Build | All |
| Drift King | Tuner, Sports, Muscle |
| Off-Road King | Off-road, Truck, SUV, Rally |
| All Black Everything | All |

Planned later: Retro Revival, Luxury Executive, Cyberpunk, Track Monster, Budget Beast.

## Vehicles

The MVP has three original, fictional vehicles. Names are working titles.

| Vehicle | Type | How to get it |
| --- | --- | --- |
| Hoshi RS | Compact tuner coupe | Starter |
| Boulderjack 4x4 | Off-road pickup | 3,000 Show Coins, level 2 (provisional) |
| Solvane GT | Modern sports coupe | 4,000 Show Coins, level 3 (provisional) |

Later categories: supercar, muscle, luxury, SUV, truck, rally and classic.

## Customization

| Area | MVP | Later |
| --- | --- | --- |
| Paint | Color, gloss, metallic, matte | Chrome, pearlescent |
| Body | Basic kits, spoilers | Bumpers, skirts, fenders, hoods, grilles, mirrors |
| Wheels | Swapping | Finish, size, tire profile, lettering, fitment |
| Suspension | Presets | Ride height, camber, stance |
| Lighting | None | Headlights, taillights, underglow |
| Extras | None | Decals, plates, tint, banners, exhausts, interior |

Cosmetic and performance customization are separate systems. The MVP is cosmetic only.

## Scoring

Each voter rates each rival from 1 to 5 on three categories. Nobody can rate themselves.

`Final score = Style x 0.40 + Theme accuracy x 0.35 + Creativity x 0.25`

## Economy and progression

Each player receives exactly one reward per match. These are starting values.

| Result | Show Coins | XP |
| --- | --- | --- |
| First | 500 | 250 |
| Second | 350 | 200 |
| Third | 250 | 150 |
| Participation | 150 | 100 |

- **Show Coins** buy vehicles, parts, cosmetics and garage upgrades.
- **XP** raises player level.
- **Reputation** comes from results, community recognition, achievements and events.
- **Competition budget** is temporary, exists only during a match, and is never Show Coins.

## Personal garage (later)

Owned vehicles, saved builds, a featured vehicle, garage appearance, trophies and inventory.

## Monetization (later)

Candidates: VIP garage pass, cosmetic packs, extra build slots, showcase effects, garage
environments and private server features. We never sell wins, better scores, competitive
advantages or influence over votes.

## Look and feel

Semi-realistic: believable proportions, modern garages, deliberate lighting, cinematic cameras.
The interface is dark charcoal with white text and a restrained cyan accent. It must be
readable and fully usable with mouse, touch and gamepad. Performance on low-end phones wins
over visual fidelity when the two conflict.
