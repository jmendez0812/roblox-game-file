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
| `SetBuild` | `{ paint = { colorHex, finish }, parts = { [slot]: part id }, suspension }` | The build as accepted | Burst 4, then one per second | Changes only the caller's own car; the request cannot name another. All parts are free to use until inventory exists |

Refusals: `InvalidVehicle`, `NotOwned`, `VehicleUnavailable`, `NoFreeBay`, `PlayerLeft`,
`NoVehicle`, `InvalidPaint`, `InvalidColor`, `InvalidFinish`,
`InvalidBuild`, `InvalidParts`, `InvalidSlot`, `InvalidPart`, `PartDoesNotFit`, `InvalidSuspension`, plus
`RateLimited` and `InternalError` from the registry.

A build is accepted or refused as a whole, so a car never ends up half changed.

## Threats by system

Defences for systems that are not built yet are requirements, not existing features.

| System | Attack | Defence |
| --- | --- | --- |
| Voting | Self-votes, duplicates, late votes, out-of-range scores | Server checks voter, target, phase and whole number 1-5; one record per pair |
| Voting | Friends or alternate accounts boosting a player | Results need a minimum number of voters; detect unusual patterns later |
| Rewards | Triggering a payout twice | Payouts recorded per match id and player |
| Customization | Unowned, incompatible or over-budget parts | Server recalculates the whole build from ids |
| Vehicles | Mass spawning, moving other cars | One per player; only the driver gets network ownership, returned on exit |
| Movement | Teleporting a car the player controls | Driving is never scored, so impact is limited; add sanity checks with driving, in Phase 2B |
| Data | Server hopping to duplicate items | Session lock and `UpdateAsync` |
| Purchases | Faking a purchase message | Grant only inside `ProcessReceipt`, once per `PurchaseId`, after the save succeeds |
| Text | Offensive build names | Filter with `TextService` before anyone else sees it |
