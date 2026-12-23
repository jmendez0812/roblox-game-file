# Asset pipeline

For a new GLB, FBX or OBJ from Blender or Meshy, start with [Import a road car](CAR_IMPORT.md).

This page covers the longer production review for cars. For garage models, see [Blender](BLENDER_WORKFLOW.md) and
[Painter](SUBSTANCE_WORKFLOW.md).

`tools/asset_pipeline/vehicle_pipeline.py` takes a car from a reference or generated model to an
approved model that can be imported in Studio. It works with files from any generator. It never calls
an online service, spends money or uploads anything.

```
reference -> model -> process -> look at it -> approve -> export -> Studio import -> build-models
```

It prepares and checks. It does not repair bad topology, split a fused mesh into parts or judge a
design. A person does those in Blender and at approval.

## Commands

Run them from the project folder. They need Python 3.10 or later, Blender and the Rokit tools.

| Command | What it does |
| --- | --- |
| `list` | Every vehicle and its state |
| `new <id> --provider meshy --file car.glb` | Starts a vehicle and copies in its source: `.glb`, `.fbx` or `.obj` |
| `process <id>` | Cleans, turns, scales and centres the source, applies materials and checks it |
| `validate <id>` or `validate all` | Checks the manifest and the last result |
| `thumbnail <id>` | Renders the front, side and rear |
| `report <id>` | Prints and saves a report |
| `state <id> <STATE> --note "..."` | Changes the state |
| `export <id>` | Writes a `.glb` and reads it back to prove it is complete |
| `selftest` | Runs everything on a made-up car in a temporary folder |

For example:

```powershell
py tools/asset_pipeline/vehicle_pipeline.py list
```

Add `--dry-run` to see what would happen, `--force` to replace finished work, or `--verbose` for
Blender's output. A failed command exits with 1. The log is `build/asset-pipeline.log`. If Blender is
somewhere unusual, set `BLENDER` to its full path.

## Files

| Path | Contents | In Git |
| --- | --- | --- |
| `art/vehicles/<id>/vehicle.json` | [Manifest](VEHICLE_ASSET_SPEC.md#manifest) | Yes |
| `art/vehicles/<id>/source/` | The original model, never changed | Yes, through Git LFS |
| `art/vehicles/<id>/work/` | Processed `.blend`, renders, report, export | No: rebuilt by the commands |

## States

| State | Meaning | Set by |
| --- | --- | --- |
| CONCEPT | References only | `new` |
| GENERATED | Has a source model | `new --file` |
| PROCESSING | Processed, with errors to fix | `process` |
| REVIEW | No errors; waiting for a person to look | `process` |
| APPROVED | The owner accepted it | `state` |
| PUBLISHED | Meshes are on Roblox and their ids are recorded | `state` |
| INTEGRATED | In the game and tried in Studio | `state` |

States move one step at a time. Changing the source of an approved car sends it back to REVIEW.

## Adding a car through the review workflow

1. Add the vehicle to `VehicleConfig`, with its size.
2. Run `new` with the file. For a car already in CONCEPT, put the file in its `source` folder and set
   `source.file` and `state: "GENERATED"` in the manifest.
3. Run `process`. It lists the materials it does not know. Map them in `import.materials`, and map the
   wheels and other replaceable objects in `components`.
4. Run `thumbnail`. If the car faces the wrong way, change `import.noseAxis`. Repeat until there are no
   errors.
5. Fill in `license`, show the owner the renders, then run `state <id> APPROVED`.

The review workflow above expects a catalogue entry. For a new road car with swappable game wheels, use the [direct import workflow](CAR_IMPORT.md). It generates the assembly manifest, catalogue entry and lift rig, including when the source came from Meshy.

## Importing to Roblox

Uploading adds assets to the owner's account, so ask first each time. The steps and the importer
settings are in [Making models](VEHICLE_ARCHITECTURE.md#making-models). Rojo does not sync mesh ids
live, so after `build-models` rebuild the place and open it again.

## Generators

Meshy and Tripo are optional, and no key is set up. To use one, generate on its website and download a
GLB. Before buying credits or using the result, check that its plan allows commercial use, and record
that in `license`.
