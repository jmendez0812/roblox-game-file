# Changelog

Notable changes to Automotive Showdown. Versions match `Constants.GAME_VERSION`.

## 0.1.0 - 2026-12-13

Project foundation. No gameplay yet.

### Added

- Rojo project with server, client, shared and asset mappings, plus a temporary floor and spawn.
- Pinned toolchain: Rojo, StyLua, Selene, Lune and luau-lsp, managed by Rokit.
- Shared types, constants, and game, vehicle and theme configuration: three vehicles, five themes.
- Configuration validator that runs in tests and at server startup.
- Remote registry with per-player rate limits and contained errors.
- Server and client startup with a protocol version check.
- Automated tests, and one command that runs every check.
- Design and technical documentation.

### Changed from the original plan

- Rokit replaces Aftman, which is no longer maintained.
- `wally.toml` is left out until there is a dependency to manage.
- `ECONOMY_DESIGN.md` is left out until Phase 5. Starting reward values are in the GDD.
