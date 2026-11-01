# Current project audit and next steps

Audit date: 2026-10-31  
Audited commit: `bc2f838`

Update 2026-11-01: the F5 greybox now includes the user-supplied diamond with
pickup, physical carrying, drop, throw, contextual prompts and lost-item
recovery. See `GREYBOX_TEST_ROOM.md` and `tests/brilliant_interaction_smoke.gd`.
The audit below describes the earlier baseline; deposit, extraction, results
and networking remain outstanding.

## What exists

- A configured Godot 4.7 Compatibility project.
- A first-person controller with movement, mouse look, sprint, jump, reset, and an interaction ray.
- A large greybox showroom with two routes, an extraction marking, a static safe, and scale references.
- A headless smoke script for inputs, floor settling, collision, route clearance, and reset.
- Scope, roadmap, architecture, workflow, test plan, and host-authority decision records.

## Gaps and risks

- M0 is not complete until all three developers open a clean clone and run the smoke check with the pinned editor.
- The development Mac's Steam Godot binary fails before project load because of its macOS/Metal compatibility, so this machine cannot currently validate runtime changes.
- `scenes/greybox_test_room.tscn` is the configured main scene, while `scenes/main.tscn` and `scenes/levels/test_room.tscn` form a second unused route. Consolidate only after confirming nobody is developing against the older scenes.
- The interaction prompt appears for any ray collision, but the safe has no `interact()` behavior. This currently communicates functionality that does not exist.
- The safe and its handles are static geometry. There is no carry state, valuable loop, deposit, extraction detection, result, retry, pause flow, or networking yet.
- The connection UI is a disabled shell and is not part of the active greybox main scene.
- External art can easily create a mismatched asset-flip look unless one character family, one environment family, and one palette are approved together.

## Ordered work

### 1. Close M0

Each developer performs a clean clone, opens the project in Godot 4.7.2, runs the main scene, and runs `tests/greybox_smoke.gd`. Record machine, OS, result, and errors in `docs/playtest_log.md`. Resolve the incompatible Mac editor installation.

### 2. Establish one canonical scene path

Confirm that no active branch depends on the older `main.tscn` path. Keep the greybox as the single bootable vertical-slice scene, or compose it from a small main scene. Remove duplicates only in a dedicated reviewed change.

### 3. Deliver the smallest offline loop

Implement in separate, reviewable slices:

1. A typed interactable contract and correct contextual prompt.
2. One small valuable that can be picked up, dropped, and deposited.
3. Extraction detection, a result state, and retry.
4. Pause and input release that cannot leave the run stuck.
5. A local two-handle safe state machine using temporary actors before networking it.

Every slice needs acceptance criteria and a rule-level or smoke regression check.

### 4. Run the art-direction test

Use the locally downloaded samples from `.asset-evaluation/` to create a disposable comparison scene outside the production level. Compare PSX People + PSX Factory against the cleaner blocky-character alternative. Approve one direction based on silhouette, readability, import quality, and performance—not the number of included assets.

Custom-build the hero safe, handles, first-person hands, and signature valuables. They are the product identity and gameplay interface.

### 5. Start M2 only after the offline loop closes

Network the already-proven state transitions over ENet. The host validates interaction distance, valuable ownership, carry slots, extraction, and results. Test two processes, then two physical machines, then latency and disconnects.

## Do not do next

- Do not buy large bundles before the comparison scene is approved.
- Do not add Steam transport, proximity voice, four-player support, weapons, progression, or procedural levels yet.
- Do not replace the greybox with art before route widths and carrying rules are validated.
- Do not commit third-party raw assets whose licenses prohibit repository redistribution.
