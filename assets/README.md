# Assets

Everything here is synced to `ServerStorage.Assets`. Only the server can see it, so
clients cannot download models the server has not spawned.

Export models from Studio as `.rbxm` and create a folder when its first asset lands:

| Folder | Contents |
| --- | --- |
| `Vehicles/` | One base model per vehicle, named after `baseModelName` in `VehicleConfig` |
| `Wheels/`, `Spoilers/`, `BodyKits/` | One model per part, named after its part id |
| `Environments/` | Garage, arena and car meet models |

Rules: original work or properly licensed only, with no real manufacturer names, badges
or recognisable body designs. The authoring contract is in
[VEHICLE_ARCHITECTURE.md](../docs/VEHICLE_ARCHITECTURE.md).
