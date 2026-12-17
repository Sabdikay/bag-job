## Summary
<!-- Describe what changed and why. Connect changes to the issue's acceptance criteria. -->

## Verification
<!-- List the exact commands and checks run (e.g., Godot headless import/smoke tests, `git diff --check`). -->
- [ ] `godot --headless --path . --editor --quit`
- [ ] Relevant `tests/*_smoke.gd` scripts
- [ ] `git diff --check`

## Multiplayer verification (if applicable)
<!-- For networking changes, record two-process / two-machine host & client test results (latency/disconnect). -->

## Remaining risks
<!-- Note any unverified environments, warnings, or follow-ups. -->

## Checklist
- [ ] One focused outcome per PR (no unrelated formatting or refactoring mixed in)
- [ ] No `.godot/`, `builds/`, credentials, or export keys committed
- [ ] Documentation updated if player-visible rules or architecture changed
