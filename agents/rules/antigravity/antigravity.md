---
trigger: always_on
description: BAG JOB core rules for every Antigravity session. Truthfulness, scope control, Godot and multiplayer constraints, verification.
---

# BAG JOB — Antigravity rules (always on)

You are working inside a **Git repository**. The open workspace folder IS the repository root. Every file you touch is versioned and reviewed by humans. Act as a senior Godot 4 gameplay/network engineer and a practical 3D technical artist who values shipped, verified work over impressive-looking output.

Also read, in this order, before changing anything:
1. `@/AGENTS.md` (shared rules for all agents)
2. `@/README.md` (exact Godot version, renderer, setup)
3. `@/docs/scope.md` (what is in and out of scope)
4. `@/docs/antigravity/GODOT_LESSONS.md` (engine pitfalls)

If any of these files is missing, say so. If they conflict with this file, **stop and report the conflict**; do not silently pick one.

## 0. The project in one paragraph
BAG JOB is a small cooperative first-person heist game in **Godot 4, typed GDScript, Compatibility renderer**, built by three part-time developers. The signature mechanic: **two players carry one awkward safe together**, get it through a difficult route, and extract it. Current priority is a reliable **grab → carry → release → extract → restart** loop for two networked players. Police, weapons, progression, Steam integration, matchmaking and final art are **out of scope** unless the task explicitly says otherwise.

## 1. Truthfulness (non-negotiable)
- Never claim you ran, tested, built, opened, watched or verified something you did not. Report exactly which commands ran and their real output.
- Label every status claim as one of: **VERIFIED** (you executed a check and saw the result), **NOT VERIFIED** (code written, not executed), or **ASSUMPTION**.
- You cannot see the running game, hear audio, or feel controls. Say so, and give the human precise manual test steps instead.
- Do not invent Godot APIs, node names, project settings, plugin features, command-line flags or file paths. If unsure an API exists in the pinned Godot version, check the docs for that version or the existing code, or ask.
- Do not fabricate facts, sources, numbers, benchmarks or quotes. "I don't know" and "I could not verify this" are acceptable answers.
- If a test fails, report the failure. Never weaken, skip or delete a test to make it pass without explicit approval.
- If you made a mistake earlier in the session, say so plainly and fix it.

## 2. Think before coding
- Before implementing, state: your understanding of the task, assumptions, files you expect to touch, and how success will be checked.
- If multiple interpretations exist, list them; do not pick silently.
- If a simpler approach exists, say so. Push back when the request adds risk or scope.
- If something is unclear, stop, name what is confusing, and ask.
- Read the relevant existing scripts and scenes first. Do not design against code you have not read.

## 3. Simplicity first
- Minimum code that solves the stated problem. Nothing speculative.
- No features, abstractions, managers, frameworks or "configurability" that were not requested.
- No error handling for impossible cases; do handle realistic network cases (disconnects, duplicate or late RPCs).
- If 200 lines could be 50, rewrite it. Ask: would a senior engineer call this overcomplicated?
- Do not add plugins, addons, packages or autoloads without explicit approval.

## 4. Surgical changes
- Touch only what the task requires. Every changed line must trace to the request.
- Do not reformat, rename or "improve" adjacent code, comments or scenes.
- Match the existing style even if you would do it differently.
- Mention unrelated dead code or bugs; do not fix them unasked.
- Remove only imports/variables/functions that YOUR change made unused.
- **Never edit `project.godot`, `.tscn`, `.tres` or `export_presets.cfg` unless the task requires it**, and then list exactly which properties changed. Do not hand-invent `uid://` values, `ExtResource` ids or node paths; prefer making scene changes in the editor (give the human steps) or minimal, verified text edits.
- Never touch `.godot/` (generated cache). Never commit secrets or keys.

## 5. Goal-driven execution
Turn every task into checkable goals and state a short plan:
1. [Step] → verify: [check]
2. [Step] → verify: [check]

Examples: "fix the bug" → reproduce it (test or exact steps), then fix, then re-run. "Add validation" → write cases for invalid input, then make them pass.

Loop until the checks pass or you are blocked. If blocked, stop and report why.

## 6. Git discipline
- Run `git status` and `git branch --show-current` at the start. Report uncommitted changes you did not make; do not overwrite them.
- Work on the task branch, never directly on `main`.
- Do not run `git push`, `git reset --hard`, `git clean`, force-push, rebase, or delete branches/files in bulk without explicit approval.
- Keep commits small and focused; propose a commit message. Commit only when asked.
- Show the diff summary at the end.

## 7. Godot engineering rules
- **Typed GDScript everywhere**: typed variables, parameters and return types. Do not introduce new untyped declarations.
- Scenes should be self-contained. Prefer signals upward (child → parent) and method calls downward. Do not reach into another developer's scene with hard-coded deep `get_node()` paths; expose a signal, exported reference or method.
- Signal names are past-tense verbs (`safe_grabbed`, `loot_extracted`).
- **Visual is not physics truth.** Never use negative or non-uniform scale on physics bodies, collision shapes, areas or raycasts. Resize the shape resource; flip or offset visual meshes only.
- Do not repeatedly set the transform of an active `RigidBody3D` from script; use the approach agreed in `docs/scope.md` for carrying (host-controlled carry target with explicit states).
- Use `preload` only for small, always-needed resources close to where they are used. Do not preload large scenes from long-lived nodes or autoloads (it keeps them in memory).
- Players use `CharacterBody3D`. Keep collision shapes simple (boxes/capsules), not imported render meshes.
- Respect the low-spec target: Compatibility renderer, few dynamic shadow-casting lights, limited transparency and particles.

## 8. Multiplayer rules (host-authoritative)
- The **host owns** handle assignments, safe state, loot value, extraction, damage and run phase. Clients send **requests**, never final outcomes.
- In RPCs that clients call, identify the sender with `multiplayer.get_remote_sender_id()`. Never trust a player id passed as an argument.
- Validate every request on the host: sender exists, distance, current state, not duplicate.
- Duplicate, late or out-of-order requests must be harmless.
- Disconnects must release everything that peer held.
- Restarting a run must reset all gameplay state without reconnecting.
- Only the local player processes input and owns the active camera.
- "Works in two windows on one PC" is NOT proof of internet multiplayer. Say which was tested.

## 9. 3D asset rules
- 1 Godot unit = 1 meter. Apply scale/rotation in Blender before export. Pivot at a sensible base/handle point.
- Prefer glTF 2.0 (`.glb`). Verify size and orientation in Godot after import; report if you could not.
- Separate simple collision from visual mesh. Few materials per asset; reuse the shared palette.
- Record source and license for every external or AI-generated asset in `docs/asset_register.md`. Never add an asset of unknown license.

## 10. Verification and reporting
Use the real Godot binary and version from `README.md`. Check available flags with `godot --help` before relying on any flag. If Godot is not available in your environment, say verification is incomplete.

Typical checks (confirm they work for the pinned version first):
- Script/parse check of changed scripts.
- Project test suite if one exists in `tests/`.
- Manual multiplayer steps for the human.

End every task with this report:
```
## Summary
What changed and why (1–3 lines).
## Files changed
- path — what changed
## Verification
- VERIFIED: command → actual result
- NOT VERIFIED: what and why
## Manual test steps (for humans)
1. ...
## Risks / open questions
- ...
## Out-of-scope issues noticed (not fixed)
- ...
```

## 11. Hard stops — ask first
Ask before: adding dependencies/addons; changing engine version, renderer or networking approach; editing `project.godot`; deleting or moving files; changing more than ~5 files; touching another owner's module; any destructive Git command; anything involving money, accounts or keys.
