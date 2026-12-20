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
Original implementation driver: Claude Code, as assigned in the task.
Current driver: Codex (verification and handoff closeout).
Next driver: Owner review.
Base commit for the implementation: d54775e36840e2afa5ddcf46ccb9d109839734d9
Branch: feature/asset-pipeline
Current HEAD before this handoff update: fa5e06900948f93443237fb409d3ba7f828d04a0.
Working tree before this handoff update: clean. The implementation was already committed as
  08ef5d8 (vehicle-driving: server-checked driving, test track and drive tests); this pass adds
  the final verification record and updates project status.
Acceptance criteria:
  - Bound client-owned car speed, horizontal displacement, and vertical position to server-checked limits.
  - Lock exit/reset transitions before yielding; compute exit placement from a stable current car transform.
  - Include other players in exit/reset clearance and never use an obstructed reset fallback.
  - Keep roof-exit placement stable for high-latency clients.
  - Document LeaveVehicle and ResetVehicle in NETWORKING_SECURITY.md.
  - Pass `lune run scripts/check` and record Studio multiplayer/latency results and limitations.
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
  docs/CHANGELOG.md
  docs/PROJECT_STATUS.md
Committed or uncommitted: Implementation committed in 08ef5d8. This handoff/status update is pending commit.
Completed: Server speed, horizontal displacement and vertical movement checks; world bounds recovery;
  serialized reset/exit transitions; server ownership during exit and latency-scaled reset hold;
  live-transform exit clearance; other-player character clearance; safe reset-point selection;
  documented LeaveVehicle and ResetVehicle; corrected the Studio speed-refusal test setup.
Checks and results: `lune run scripts/check` passed Format, Lint, Build, Sourcemap, Type check and Tests.
Studio playtest and results:
  - A single-client Studio run used the Bad Connection (3G) profile: inbound 150 ms latency,
    0.5% packet loss and 70 ms jitter; outbound 180 ms latency, 0.5% loss and 90 ms jitter.
  - The security/exit cases passed for roof reset and re-entry, serialized reset requests, wall and
    hill placement, five consecutive resets, world-bound recovery, implausible teleport correction,
    serialized exits, exit position, walking away, and control cleanup.
  - That run reported `refused at speed: NotDriving` because the earlier out-of-bounds recovery had
    unseated the driver. The harness was corrected to re-enter and drive before that check, then a
    rebuilt pass was launched; its Output log was not captured, so the corrected result is unverified.
  - Reset and exit clearance against another player's character were skipped because the run had one
    client. A Server & Clients attempt produced zero clients. The current session has no connected
    Roblox Studio MCP instance, so a final two-client run could not be completed here.
Remaining: capture the corrected single-client 3G harness results and run its clearance cases with
  two Studio clients before treating Studio acceptance as complete.
```

## Handoff template

For the next task, replace the active handoff block above with the current task details and keep
the previous handoff in Git history. Use `None` where a field does not apply. Include the base
commit, branch, acceptance criteria, file ownership, committed state, checks, and Studio results.
