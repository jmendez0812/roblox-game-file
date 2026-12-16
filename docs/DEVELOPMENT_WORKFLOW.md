# Development workflow

## Commands

| Task | Command |
| --- | --- |
| Install tools | `rokit install` |
| Sync to Studio | `rojo serve`, or double-click `start-sync.cmd` |
| Build and check the place | `lune run scripts/build-place`, then open `build/place.rbxl` |
| All checks: format, lint, build, types, tests | `lune run scripts/check` |
| Everything that can be checked without Studio | `lune run scripts/health-check` |
| Play the game in Studio automatically | `lune run scripts/studio-test`. See [DEVELOPER_TOOLKIT.md](DEVELOPER_TOOLKIT.md#studio-tests) |
| Tests only | `lune run tests/run` |
| Fix formatting | `stylua src tests scripts` |
| Rebuild the garage | `lune run scripts/build-blockouts` |
| Rebuild car and part models | `lune run scripts/build-models` |
| Prepare and check a vehicle | See [ASSET_PIPELINE.md](ASSET_PIPELINE.md) |
| Check the asset pipeline itself | `py tools/asset_pipeline/vehicle_pipeline.py selftest` |

## Git

- `main` is the stable branch. The local `master` is from before GitHub and is no longer used.
- Small, checked changes can go straight to `main`, so the PC and phone stay in step. Use
  `feature/<topic>` for anything risky, unfinished or done alongside another agent.
- Run the checks before each commit. Run the pipeline self test too when `tools` or `art` changed.
- Merge when the acceptance criteria are met and the Studio results are written down.
- Every session commits and pushes its branch, as the sync protocol in `CLAUDE.md` says. Merging a
  topic branch to `main` and anything destructive need the owner's approval.
- Generated vehicle sources go through Git LFS. Run `git lfs install` once on a new computer.
- Never commit keys. `.env` files are ignored.

## Automatic sync

When Claude Code finishes a response, a hook runs `scripts/auto_commit_push.sh`, which commits and pushes
anything left over on the current branch. It stops without committing if it finds a likely secret, a file
over 50 MB, an unfinished merge or no branch. It never force-pushes.

- Update the PC before starting, after working on the phone: `git pull`.
- To turn it off for a session, set `CLAUDE_AUTO_SYNC=0` before starting Claude Code.
- It commits every change in the folder, so never run Claude Code and Codex in the same checkout at once.

## GitHub

The private repository is `jmendez0812/roblox-game-file`. Use it like this:

- One milestone per roadmap milestone and one issue per task, with a goal, dependencies, acceptance
  criteria, tests and links to the relevant document and Figma frame.
- Board columns: Backlog, Ready, In progress, Review, Done, Blocked.
- A pull request names its issue and says what was tested in Studio.

`docs/ci/game-checks.yml` runs the game's checks for every push and pull request, but it is not active.
Claude Code's GitHub sign-in may not add workflows. To turn it on, the owner copies the file to
`.github/workflows/game-checks.yml` on github.com. It has not run there yet, so check its first run.

Until the issues exist, the [roadmap](DEVELOPMENT_ROADMAP.md) and [PROJECT_STATUS.md](PROJECT_STATUS.md) track work.

## Figma

Design a large interface in Figma before building it. Small additions to the existing panel do not
need a design. No design file exists yet.

The account is on the Starter plan. Check how many pages a file may have before splitting one design
file into the eleven planned pages. If it is fewer, use sections on one page.

1. Create the file with shared colors and text styles that match `client/UI/Elements`.
2. Draw each screen for a phone and for 1080p.
3. Put the frame's link in its task.
4. Build it from the shared elements and compare it in Studio, where the final check happens.

## Working with agents

One lead owns integration and the shared files: `Types`, `Constants`, `RemoteDefinitions`, `ConfigValidator`
and the docs. Other agents get separate files. Two agents never edit the same file at once.

| Role | Files |
| --- | --- |
| Gameplay | `src/server`, `src/shared` rules, `src/client/Controllers` |
| Interface | `src/client/UI` |
| Models | `art`, `scripts/models`, `tools/asset_pipeline` |
| Testing | `tests`, Studio playtests, `docs/TESTING_STRATEGY.md` |
