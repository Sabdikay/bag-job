# Contributing to BAG JOB

## Before starting

First-time contributors: follow the [setup guides](docs/setup/README.md) to clone the repository, install Godot and run the tests.

1. Choose one small issue with acceptance criteria.
2. Confirm that it belongs to the current milestone in `docs/roadmap.md`.
3. Pull `main` and create a short-lived branch such as `feature/player-movement` or `fix/carry-desync`.

## While working

- Keep one branch focused on one outcome.
- Prefer small scenes and typed GDScript.
- Do not mix formatting, refactoring, and feature work.
- Never commit `.godot/`, builds, credentials, store keys, or export credentials.
- Import large binary assets through Git LFS and record their source and license.

## Before merging

- Run the checks in `docs/test_plan.md` that match the change.
- Test player-visible behavior in a packaged build when practical.
- For networking work, test host and client as separate processes under latency and disconnect conditions.
- Update the playtest log when humans played the change.
- Summarize behavior, verification, and remaining risks in the pull request.

## Commit and review

Use clear imperative commits, for example `Add host-authoritative carry requests`. A reviewer should be able to connect every changed line to the issue's acceptance criteria. Merge only after required checks and review pass; keep `main` in a runnable state.
