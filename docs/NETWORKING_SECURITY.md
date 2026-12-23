# Networking and security

Assume every client is modified. It can call any remote, with any arguments, at any rate.

## Request path

```
client code -> RemoteClient.invoke -> RemoteFunction
  -> rate limit (RemoteRegistry) -> handler validates arguments -> service -> RemoteResult
```

The registry guarantees that:

- Only remotes in `RemoteDefinitions` exist, and each has a handler before clients can see it.
- Each player has a separate allowance per remote. Excess calls get `RateLimited`.
- An error in a handler is logged on the server. The client sees only `InternalError`, so
  internal details do not leak.

The registry does **not** validate arguments or permissions. Every handler must.

## Handler checklist

1. **Type:** check every argument. They arrive as `unknown`.
2. **Range:** reject NaN, infinity, negative and fractional numbers where they make no sense.
   Limit string lengths and table sizes.
3. **Existence:** look ids up in configuration. Never use a client string as an instance path.
4. **Permission:** does this player own it, and are they in this match?
5. **Timing:** is it allowed in the current phase?
6. **Cost:** calculate it on the server. Ignore any price or total from the client.
7. **Repeat:** what happens if this is called twice in the same instant? Re-check after any
   yield.

Never call `InvokeClient`. A client can refuse to answer and hold the server thread forever.

## Remote inventory

| Remote | Arguments | Returns | Limit | Risk |
| --- | --- | --- | --- | --- |
| `GetSessionInfo` | None | Game and protocol version | Burst 3, then one per 2 s | None: public data |
| `SpawnVehicle` | Vehicle id | Nothing | Burst 2, then one per 2 s | Only Starter vehicles until profiles exist; one car per player |
| `RoundAction` | Match ID, Select / Ready / Vote, and vehicle ID or ballot | `true` | Burst 5, then two per second | Checks roster membership, phase, server deadline, slot, duplicate votes, self votes and integer ranges. Ready locks edits immediately. |
| `WorkshopCase` | Department ID, `Clear`, `Tablet`, `Stow` or `Fit` | Success | Burst 8, then 3 per second | Practice only. Requires an active car, living character and proximity to the designated cabinet. At most one cosmetic case per department. Clear and tablet state only affect the caller. Fit accepts the spawned car instance and a draft, checks identity, proximity, an anchored parked vehicle, BuildRules and all required cases. It locks the bay and returns the accepted build only after landing. The console prompt checks owner, character, range and availability on the server. Neither path accepts a height, position or animation from the client. |
| `SetBuild` | `{ matchId?, paint = { colorHex, finish }, parts = { [slot]: part id }, suspension }` | The build as accepted | Burst 4, then one per second | Checks current match ID and build deadline. Changes only the caller's own car; the request cannot name another. All parts are free to use until inventory exists |
| `LeaveVehicle` | None | `ExitSpot` (`x`, `y`, `z`, `facingX`, `facingZ`) | Burst 3, then one per second | Only the caller's current car; the server takes physics ownership, checks the exit space, and returns a server-selected stand position |
| `ResetVehicle` | None | `true` | Burst 2, then one per 2 s | Only the caller's current car; server checks driving state and safe placement, and refuses if no clear reset point exists |
| `GetToolkitInfo` | None | Whether this player is a developer, and which tools are on | Burst 3, then one per 2 s | The answer only decides what to show. The server checks again on every command |
| `DevCommand` | Command name, and a table | Depends on the command | Burst 20, then eight per second | The most powerful remote. Refuses everyone who is not a developer, and everyone while the toolkit is off. Runs only commands listed in `DevCommands`, on the caller and their own car, or on shared doors, light and gravity |
| `SubmitReport` | A report: category, severity, text, and device readings | `{ id, isSaved }` | Burst 2, then one per 20 s | Open to every player. `ReportRules.parse` keeps only known fields within set sizes. The server adds its own measurements, kept apart from the client's |
| `JoinQueue` | `"QuickPlay"` or `"Terminal"` | `true` | Burst 3, then one per 2 s | Joins the one Showdown queue. The server decides membership and the caller's party group from `Player.PartyId`. `"Terminal"` is refused unless the server finds the caller's character beside a `ShowdownTerminal` screen |
| `LeaveQueue` | None | `true` | Burst 3, then one per 2 s | Removes only the caller. Leaving the server removes them as well |
| `GetProfile` | None | `PlayerProfile` | Burst 3, then one per 2 s | Read only. The numbers are the server's own; `isSaved` is `false` until player saves exist |
| `Travel` | `"Showroom"` or `"Garage"` | `true` | Burst 2, then one per 2 s | Moves only the caller's own character, on foot, to a spawn the server picks. Refused while driving |

Refusals: `InvalidVehicle`, `NotOwned`, `VehicleUnavailable`, `NoFreeBay`, `PlayerLeft`,
`NoVehicle`, `InvalidPaint`, `InvalidColor`, `InvalidFinish`,
`InvalidBuild`, `InvalidParts`, `InvalidSlot`, `InvalidPart`, `PartDoesNotFit`, `InvalidSuspension`, plus
`TooFast`, `NoRoom`, `NoResetSpace`, `NotDriving`, `RateLimited` and `InternalError` from the registry.

Toolkit refusals: `Disabled`, `NotAllowed`, `UnknownCommand`, `InvalidPlace`, `NotForCars`,
`NoCharacter`, `CouldNotEnter`, `InvalidTuning`, `InvalidDoor`, `InvalidDoorState`, `DoorIsMoving`,
`InvalidTime`, `InvalidPreset`, `InvalidTest`, `TestIsRunning`, `InvalidReport`, `InvalidCategory`,
`InvalidSeverity`, `DescriptionTooShort`, `InvalidStatus` and `ReportNotFound`. Someone who is not a
developer always gets the same refusal, so they cannot find out which commands exist.

Lobby refusals: `InvalidSource`, `AlreadyQueued`, `NotQueued`, `MatchFound`, `TooFar`, `PlayerLeft`,
`InvalidDestination`, `Unavailable`, `NoCharacter` and `InVehicle`.

Queue state reaches clients as attributes, not remotes: `ReplicatedStorage.MatchmakingState` carries
`Phase`, `Queued`, `MinPlayers`, `TargetPlayers`, `MaxPlayers` and `StartsAt`, and each player carries
`QueueStatus`, `QueuedAt` and `MatchId`. Only the server writes them.

A build is accepted or refused as a whole, so a car never ends up half changed.

## Threats by system

Defences for systems that are not built yet are requirements, not existing features.

| System | Attack | Defence |
| --- | --- | --- |
| Matchmaking | Queueing twice, queueing from afar, flooding, starting a match early | One entry per player; the terminal reach is measured on the server; rate limits; a match only forms from the server's own count, never below `matchmaking.minPlayers` |
| Matchmaking | Splitting or joining someone else's party | Groups come from `Player.PartyId`, which Roblox sets; a client never names a group |
| Voting | Self-votes, duplicates, late votes, out-of-range scores | Server checks voter, target, phase and whole number 1-5; one record per pair |
| Voting | Friends or alternate accounts boosting a player | Results need a minimum number of voters; detect unusual patterns later |
| Rewards | Triggering a payout twice | Payouts recorded per match id and player |
| Customization | Unowned, incompatible or over-budget parts | Server recalculates the whole build from ids |
| Vehicles | Mass spawning, moving other cars | One per player; only the driver gets network ownership, returned on exit; reset and exit placement check other cars and player characters |
| Movement | Spoofed speed, teleporting, vertical movement | Server checks sampled speed and 3D displacement, and resets cars outside world bounds or after repeated implausible motion |
| Data | Server hopping to duplicate items | Session lock and `UpdateAsync` |
| Purchases | Faking a purchase message | Grant only inside `ProcessReceipt`, once per `PurchaseId`, after the save succeeds |
| Developer tools | Calling a command without permission, or claiming to be a developer | `DevPermissions` decides on the server for every call, from a list clients cannot read. Anything but `true` in a switch means off |
| Reports | Flooding, huge or false reports, reading the webhook address | Rate and size limits; server measurements kept separately; the address is a Roblox secret that scripts cannot read, and is never in the code |
| Text | Offensive build names | Filter with `TextService` before anyone else sees it |
