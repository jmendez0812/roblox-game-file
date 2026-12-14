# Assets

Everything here is synced to `ServerStorage.Assets`. Only the server can see it, so
clients cannot download models the server has not spawned.

Export models from Studio as `.rbxm` and create a folder when its first asset lands:

| Folder | Contents |
| --- | --- |
| `Vehicles/` | One base model per vehicle, named after `baseModelName` in `VehicleConfig` |
| `Wheels/`, `Spoilers/`, `BodyKits/` | One model per part, named after its part id |

Places such as the garage live in `world/` instead, because they sync to `Workspace`.

`Vehicles/tuner_coupe_01.rbxm` is a generated blockout. Change it in
`scripts/blockouts/TunerCoupe.luau` and run `lune run scripts/build-blockouts`. Once a finished
model replaces it, remove it from that script so it is not overwritten.

Rules: original work or properly licensed only, with no real manufacturer names, badges
or recognisable body designs. The authoring contract is in
[VEHICLE_ARCHITECTURE.md](../docs/VEHICLE_ARCHITECTURE.md).
