# Codex and Claude handoffs

Use Git for source changes and this note for the context that is easy to lose between
Codex and Claude Opus. The GitHub remote is `origin`. Claude Code commits
and pushes whatever is in the checkout it works in, so give it its own worktree while Codex is working. Follow `DEVELOPMENT_WORKFLOW.md` and `CLAUDE.md` for project rules.

## Ownership

- Name one active driver for each task. Codex and Claude can review each other's work,
  but only the active driver edits the shared checkout at a time.
- Give each contributor a clear set of files. The task driver owns integration and the
  shared files listed in `DEVELOPMENT_WORKFLOW.md` (`Types`, `Constants`,
  `RemoteDefinitions`, `ConfigValidator`, and docs). Extend the ownership list in the
  handoff note when a task needs other shared files, such as project mappings or
  bootstraps.
- Keep changes to separate files when work is concurrent. For concurrent work, use
  separate worktrees and topic branches from the same base commit; do not have two
  people edit one file or the same checkout at once.
- When work is sequential in one checkout, state whether the handoff includes uncommitted
  changes. The receiver must first read the note and `git status`, and must keep those
  changes intact. Do not switch branches with a dirty checkout.

## Branch and handoff steps

1. Use the existing `feature/<topic>` branch for a continuation, or create one topic
   branch from `main` for new work, as described in `DEVELOPMENT_WORKFLOW.md`. Do not
   branch this checkout while its current changes are uncommitted.
2. Before handing work over, update the task entry below with the goal, base and branch,
   file ownership, completed work, remaining work, checks and Studio results, and whether
   changes are committed. Keep credentials and other secrets out of notes and commits.
3. The next driver reads the note, checks `git status --short --branch`, reviews the
   branch diff, then takes ownership of the listed files. A finished checkpoint can be
   committed on its topic branch after the required checks. Do not rewrite or discard
   another person's changes.
4. Integrate topic branches only after acceptance criteria pass and Studio results are
   recorded. Run `lune run scripts/check`; also run the vehicle pipeline self test after
   changes to `tools` or `art`. Review the combined diff and check for conflicting edits.
   Merging to `main`, destructive Git operations, and project approvals follow
   the existing workflow rules.

## Active handoff: vehicle driving security fixes

```text
Task: Harden vehicle reset, exit replication, and network-owner movement validation; document driving remotes.
Current driver: Codex (active execution session); Claude Code is the collaborator named in the request.
Next driver: Owner review after this fix pass.
Base commit: d54775e36840e2afa5ddcf46ccb9d109839734d9
Branch: feature/asset-pipeline
Working tree at task start: 19 modified tracked files and 18 untracked entries. These were already
  present before the fix pass and remain preserved. Only the files listed below are owned by this pass.
Acceptance criteria:
  - Bound client-owned car speed, horizontal displacement, and vertical position to server-checked limits.
  - Lock exit/reset transitions before yielding; compute exit placement from a stable current car transform.
  - Include other players in exit/reset clearance and never use an obstructed reset fallback.
  - Keep roof-exit placement stable for high-latency clients.
  - Document LeaveVehicle and ResetVehicle in NETWORKING_SECURITY.md.
  - Pass `lune run scripts/check` and record relevant Studio multiplayer/latency results.
Files owned for this fix pass:
  src/server/Services/DrivingService.luau
  src/shared/Driving/DriveRules.luau
  src/shared/Config/DrivingConfig.luau
  src/shared/Config/ConfigValidator.luau
  src/client/Controllers/DrivingController.luau
  src/server/ServerBootstrap.server.luau
  src/shared/Types.luau (only if the exit response contract needs a change)
  tests/ConfigTests/ConfigValidator.spec.luau
  tests/DrivingTests/Driving.spec.luau
  tests/StudioTests/DriveTest.client.luau
  tests/StudioTests/DriveTest.server.luau
  drive-test.project.json
  docs/NETWORKING_SECURITY.md
  docs/AGENT_HANDOFF.md
Committed or uncommitted: Existing branch work was uncommitted at task start; fix pass is uncommitted until checks finish.
Completed: Captured base commit and working-tree status; recorded task ownership and acceptance criteria.
Remaining / blockers: Implement fixes; run project checks and Studio multiplayer/latency verification; commit authorized branch work.
Checks and results: `lune run scripts/check` pending.
Studio playtest and results: Existing DriveTest covers normal driving/reset/exit and wall/hill exits. Add or run cases for blocked reset points,
  other-player clearance, concurrent exit/reset requests, and simulated latency. Results pending.
```

## Handoff template

For the next task, replace the active handoff block above with the current task details and keep
the previous handoff in Git history. Use `None` where a field does not apply. Include the base
commit, branch, acceptance criteria, file ownership, committed state, checks, and Studio results.
