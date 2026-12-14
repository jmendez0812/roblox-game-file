# Assets

Models that the game copies at runtime.

Export models from Studio as `.rbxm`:

| Folder | Contents | Location in Roblox |
| --- | --- | --- |
| `Vehicles/` | One base model per vehicle, named after `baseModelName` in `VehicleConfig` | `ServerStorage.Assets.Vehicles`, hidden from clients until spawned |
| `Parts/` | One model per part, named after its id in `PartConfig` | `ReplicatedStorage.PartModels`, so clients can preview instantly |

Places such as the garage live in `world/` instead, because they sync to `Workspace`.

The current models are generated blockouts. Change them in `scripts/blockouts` and run
`lune run scripts/build-blockouts`. Once a finished model replaces one, remove it from that script
so it is not overwritten.

Rules: original work or properly licensed only, with no real manufacturer names, badges
or recognisable body designs. The authoring contract is in
[VEHICLE_ARCHITECTURE.md](../docs/VEHICLE_ARCHITECTURE.md).
