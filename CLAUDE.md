# Automotive Showdown

Roblox game in Luau, synced with Rojo. Server-authoritative. Targets PC, mobile and console
with 10-12 players per match.

## Commands

- `lune run scripts/check`: format, lint, build, type check and tests. Run before every commit.
- `stylua src tests scripts`: fix formatting.
- `lune run scripts/build-blockouts`: regenerate the garage.
- `lune run scripts/build-models`: rebuild car and part models from `art/`. Changing a mesh also needs
  Blender and an upload to the user's Roblox account, so ask first. See "Making models" in
  `docs/VEHICLE_ARCHITECTURE.md`.
- `py tools/asset_pipeline/vehicle_pipeline.py selftest`: check the vehicle asset pipeline. Run it after
  changing `tools` or `art`. Commands and states: `docs/ASSET_PIPELINE.md`.
- `rojo serve`: live sync to Studio. Edits to `Lighting` in `default.project.json` do not sync
  live; rebuild and reopen the place.

If the tools are not found, add `~/.rokit/bin` to PATH.

## Before a major task

Read the relevant document in `docs/`, then the existing code it touches. Current
state: `docs/PROJECT_STATUS.md`. Plan: `docs/DEVELOPMENT_ROADMAP.md`. Decisions and their reasons:
`docs/TECHNICAL_ARCHITECTURE.md`.

## Rules

- The server decides currency, inventory, ownership, budgets, votes, match state, results,
  rewards, purchases and saved data. A client only ever sends a request.
- Every remote is declared in `src/shared/Network/RemoteDefinitions.luau` and bound through
  `RemoteRegistry`. Handlers treat arguments as `unknown` and validate them. Update
  `docs/NETWORKING_SECURITY.md` and `PROTOCOL_VERSION` when a remote changes.
- Tuning values live in `src/shared/Config`, never inline. New rules about configuration go in
  `ConfigValidator` with a test.
- Vehicle, part and theme ids are permanent once released because save data uses them.
- Saved or networked data uses plain strings, numbers and tables. No Color3, CFrame or enums.
- Create a module only when something uses it. Do not add placeholder services.
- No real manufacturer names, logos or recognisable body designs. Reference images often show them:
  see `docs/ART_DIRECTION.md`.
- Monetization is never allowed to affect competition results.

## Code conventions

- Strict mode comes from `.luaurc`, so files do not need `--!strict`.
- Use string requires within one container (`require("../Types")`) so Lune can test the module.
  Use instance requires across containers (`require(ReplicatedStorage.Shared.Types)`).
- Keep rules and calculations in modules that use no Roblox services, so Lune can test them.
- Luau does not report a field missing from an entry in a `{ [string]: T }` table. Check
  required fields in `ConfigValidator`.
- In catalogue types, prefer a required list where empty means "no restriction" over an
  optional list. Literal types do not infer through an optional list.

## Approval needed first

Changes to the core loop, game modes, save data structure, monetization approach or major
frameworks; new external dependencies; removing features; destructive Git operations.

## Reporting

Say what was verified and how. Passing checks do not prove behaviour in Studio, so list what
still needs a Studio playtest. After a major task, update the affected docs and
`docs/CHANGELOG.md`, and keep `docs/PROJECT_STATUS.md` current.
