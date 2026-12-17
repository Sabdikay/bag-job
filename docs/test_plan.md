# Test plan

Verification grows with the feature. A scene loading in the editor is not evidence that multiplayer works.

## Every change

- Import the project with the pinned Godot version (4.7.2; see [setup/godot.md](setup/godot.md)).
- Start the main scene and check the debugger for errors and new warnings.
- Exercise the changed behavior and its most likely failure path.
- Run `git diff --check` and confirm no generated or secret files are staged.

## Gameplay rules

- Test allowed and rejected state transitions.
- Test boundary values and repeated interaction.
- Prefer deterministic rule tests without scenes when practical.

Movement changes must include the dedicated crouch regression:

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/crouch_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/crouch_pose_regression.gd
```

## Scenes and content

Cash packing has rule and real two-process ENet checks, documented commands,
and packaged two-machine acceptance steps in [`CASH_PACKING.md`](CASH_PACKING.md).
Run those when changing held interactions, cash state or duffel unlock behavior.

Whole-room restart checks, including repeated offline resets and host/guest
generation handling, are documented in [`ROUND_RESTART.md`](ROUND_RESTART.md).

Loose-cash collection, exactly-once accounting and physical money-bag floor
stress checks are documented in [`LOOSE_CASH.md`](LOOSE_CASH.md).

- Open changed scenes and verify missing resources or broken references.
- Check collision layers, spawn transforms, ownership, and cleanup.
- Confirm the level remains completable after the change.

## Multiplayer

Use two separate processes and, before milestone exit, two separate machines.

- Host and join successfully.
- Reject invalid or duplicate requests.
- Join, leave, and reconnect from each important state.
- Disconnect the carrier, non-carrier, and host.
- Repeat with latency and packet loss simulation.
- Confirm host and client agree on loot, carry state, extraction, and result.

## Release smoke test

- Test a clean packaged build, not only the editor.
- Complete three consecutive runs.
- Verify input, audio, settings persistence, retry, and quit.
- Record build/commit, machines, participants, duration, failures, and follow-ups in `docs/playtest_log.md`.

## Current environment limitation

The Steam Godot 4.7.2 binary currently fails before project load on the development Mac because the installed macOS Metal framework lacks `_MTLCommandBufferEncoderInfoErrorKey`. Until the OS or editor is made compatible, Godot runtime verification on this machine is incomplete and must be performed on another supported machine.
