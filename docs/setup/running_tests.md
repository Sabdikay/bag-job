# Running headless and smoke tests

Automated GDScript checks live in `tests/`—mostly `*_smoke.gd` scripts, with
`*_network_smoke.gd` variants for multiplayer checks.

## Headless import and test commands

Import the project first if `.godot/` is missing or stale:

```sh
godot --headless --path . --editor --quit
```

Run an individual smoke script at 60 FPS:

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/<name>.gd
```

Examples in `tests/`:

- `tests/greybox_smoke.gd`
- `tests/crouch_smoke.gd`
- `tests/crouch_pose_regression.gd`
- `tests/brilliant_interaction_smoke.gd`
- `tests/ar15_smoke.gd`

If `godot` is not on your `PATH`, use the full executable path (see
[godot.md](godot.md#putting-godot-on-path)).

## Networking and pre-commit checks

- Required verification per change type is documented in
  [`docs/test_plan.md`](../test_plan.md).
- Networking changes must be verified in two separate processes, and before
  milestone exit on two separate machines—never claim multiplayer works from
  code inspection alone.
- Before committing, check for whitespace errors and stray files:

```sh
git diff --check
```
