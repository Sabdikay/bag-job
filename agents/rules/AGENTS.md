# BAG JOB agent instructions

Read `docs/scope.md`, `docs/roadmap.md`, `docs/architecture.md`, and
`docs/current_status.md` before changing gameplay. For planned work, use the
active execution plan linked from `docs/current_status.md`; verify its status
against the code before selecting a task.

## Project constraints

- Use Godot 4.7.2 and typed GDScript.
- Do not add addons or dependencies without approval.
- Keep networking host-authoritative: the host validates loot, carrying, damage, and extraction.
- Use ENet for the initial multiplayer prototype.
- Prefer `CharacterBody3D` for players and simple collision shapes.
- Keep gameplay rules out of UI and presentation code.
- Treat `docs/decisions/` as accepted architecture; add an ADR before reversing a recorded decision.

## Change discipline

- Implement one bounded issue at a time.
- Explain the plan before cross-module changes.
- Do not edit unrelated scenes or resources.
- Do not hand-edit generated `.godot/` files or commit import artifacts.
- Keep scenes small and composed; avoid a single scene or script owning the whole game.
- Never commit credentials, private keys, export credentials, or Steam secrets.

## Verification

- Run Godot headless import and relevant tests after changes.
- Report exactly what was run and any remaining risks.
- Never claim multiplayer works based only on code inspection.
- Provide packaged multiplayer test steps for networking changes.

## Definition of done

- The requested behavior has explicit acceptance criteria.
- Relevant automated checks pass, or the exact verification gap is reported.
- Host and client paths are tested for networking changes.
- Documentation changes with player-visible rules or architecture.
- No new warnings, credentials, generated imports, or unrelated changes are committed.
