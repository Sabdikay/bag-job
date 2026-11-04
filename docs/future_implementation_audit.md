# Future Implementation Audit

Status: Investigation only; no implementation approved  
Audit date: 2026-11-04  
Scope: Roadmap gaps, incomplete workflows, and observed greybox polish issues

This document records possible future implementation work for approval. It is
not an implementation plan with permission to change gameplay. The active
milestone remains M1, and the repository's existing authority, scene, and
verification rules still apply.

## Confirmed roadmap tasks

These tasks are planned in [docs/sprints/week-2.md](./sprints/week-2.md) and
were confirmed against the current code and tests.

### 1. Three-developer clean-clone verification

- **Missing:** Clean-clone results for all three developers using Godot 4.7.2.
- **Why:** M0 cannot exit until the project is reproducible on each machine.
- **Evidence:** W2-001; [docs/current_status.md](./current_status.md);
  [docs/playtest_log.md](./playtest_log.md) is still only a template.
- **Implementation:** Run the documented greybox, loot, and safe smoke checks
  from clean clones and record machine, OS, commit, and results.
- **Complexity/time/risk:** S / 0.5–1 day / Low.
- **Acceptance:** Three recorded successful clean-clone checks with no
  unrecorded startup errors.

### 2. Confirm the canonical boot scene

- **Missing:** A team-confirmed canonical scene path; legacy compositions remain.
- **Why:** Developers may test different room/player compositions.
- **Evidence:** W2-002; [project.godot](../project.godot) boots
  `scenes/greybox_test_room.tscn`, while
  [scenes/main.tscn](../scenes/main.tscn) still composes the older route.
- **Implementation:** Confirm active usage, document one F5/F6 path, and remove
  duplicates only in a separate reviewed change.
- **Complexity/time/risk:** XS / 2–4 hours / Low.
- **Acceptance:** One documented canonical path and an explicit decision about
  legacy scenes.

### 3. Small-loot deposit

- **Missing:** The diamond has pickup/drop/throw/recovery but no deposit rule.
- **Why:** Deposit is required to complete the first objective in the offline
  loop.
- **Evidence:** W2-003; [scripts/gameplay/carryable_loot.gd](../scripts/gameplay/carryable_loot.gd)
  and [scripts/gameplay/loot_carrier.gd](../scripts/gameplay/loot_carrier.gd)
  contain no deposit state; the loot smoke test has no deposit assertions.
- **Implementation:** Add a host-owned deposit zone and idempotent deposited
  state, rejecting invalid location and duplicate requests.
- **Complexity/time/risk:** S / 1–2 days / Low.
- **Acceptance:** Valid deposit succeeds once; invalid, outside-zone, and
  duplicate deposits fail; reset restores the item and state; smoke coverage
  exists.

### 4. Safe extraction validation

- **Missing:** The extraction pad is visual geometry only; no extraction rule
  exists.
- **Why:** The cooperative safe objective must reject partial or unsafe
  extraction.
- **Evidence:** W2-004; `ExtractionPad` in
  [scenes/greybox_test_room.tscn](../scenes/greybox_test_room.tscn) has meshes
  but no trigger/script; [scripts/gameplay/carryable_safe.gd](../scripts/gameplay/carryable_safe.gd)
  has no extraction method.
- **Implementation:** Validate full safe bounds, grounded state, released
  carriers, valid carry state, and one-time completion.
- **Complexity/time/risk:** S / 1–2 days / Medium.
- **Acceptance:** Full valid placement completes; partial overlap, active
  carriers, invalid state, and duplicate requests do not.

### 5. Run state, results, and retry

- **Missing:** No authoritative run lifecycle, result screen/state, or retry
  transition exists.
- **Why:** The prototype needs a repeatable `start → objective → result → retry`
  loop.
- **Evidence:** W2-005; [docs/current_status.md](./current_status.md) lists
  results and retry as missing; no result/retry smoke test exists.
- **Implementation:** Add one run-state owner with explicit transitions and
  reset of loot, deposit, safe assignments, and callbacks.
- **Complexity/time/risk:** M / 2–3 days / Medium.
- **Acceptance:** Success/failure is readable, retry produces a clean run, and
  five consecutive cycles do not accumulate state.

### 6. Pause and input recovery

- **Missing:** Escape only releases mouse capture; there is no pause state or
  recovery flow.
- **Why:** Focus loss, retry, and resume must not leave interaction or carrying
  stuck.
- **Evidence:** W2-006; [scripts/test_player.gd](../scripts/test_player.gd)
  handles `ui_cancel` by changing mouse mode only; no pause test exists.
- **Implementation:** Add local pause/resume behavior and verify focus-loss,
  reset, retry, and stale-input handling.
- **Complexity/time/risk:** S / 1 day / Low.
- **Acceptance:** Pause suspends intended local gameplay, resume does not replay
  interact/throw, and temporary carry states recover correctly.

### 7. Carry-presentation decision

- **Missing:** No recorded decision exists between constrained full-body arms
  and a dedicated first-person viewmodel.
- **Why:** Further animation work may be invalidated by extreme camera pitch
  artifacts.
- **Evidence:** W2-007; [scripts/test_player.gd](../scripts/test_player.gd)
  directly modifies the imported full-body skeleton; no viewmodel scene exists.
- **Implementation:** Test neutral, maximum-up, and maximum-down pitch while
  carrying, then document the chosen approach and constraints.
- **Complexity/time/risk:** XS/S / 0.5–1 day / Low.
- **Acceptance:** Three pitch cases are tested and the presentation decision is
  recorded before additional polish.

### 8. Complete and verify the Steam session shell

- **Missing:** Steam host/join code exists, but two-process and two-machine
  behavior is not certified.
- **Why:** Configuration smoke tests cannot prove multiplayer lifecycle
  correctness.
- **Evidence:** W2-008; [scripts/networking/network_world.gd](../scripts/networking/network_world.gd);
  [tests/network_session_smoke.gd](../tests/network_session_smoke.gd) checks
  setup only; [docs/steam_multiplayer.md](./steam_multiplayer.md) states that
  real Steam behavior remains unverified.
- **Implementation:** Test exported host/client builds, stable spawn/despawn,
  guest disconnect, host exit, and retry.
- **Complexity/time/risk:** M / 2–4 days / Medium.
- **Acceptance:** Two processes and at least one two-machine session pass the
  documented lifecycle checks.

### 9. Authoritative safe contract

- **Missing:** No network contract defines safe/run IDs, handle occupant IDs,
  carry states, or remote request validation.
- **Why:** The safe is the primary shared object and must not desynchronize.
- **Evidence:** W2-009; [scripts/gameplay/carryable_safe.gd](../scripts/gameplay/carryable_safe.gd)
  only validates local actor state; [scripts/networking/network_world.gd](../scripts/networking/network_world.gd)
  has no safe-specific request contract.
- **Implementation:** Document identifiers and route local/remote requests
  through the same host validation for sender, range, line of sight,
  occupancy, disconnect, and retry.
- **Complexity/time/risk:** M / 2–3 days / Medium.
- **Acceptance:** Invalid, duplicate, occupied, and out-of-range requests are
  rejected and all assignments clear on disconnect/retry.

### 10. Replicated carry/extraction vertical path

- **Missing:** Only transforms are synchronized; carry state, deposit,
  extraction, score, results, and retry are not replicated.
- **Why:** Host and guest need the same authoritative cooperative outcome.
- **Evidence:** W2-010; [scripts/networking/network_world.gd](../scripts/networking/network_world.gd)
  attaches transform synchronizers only; [scripts/gameplay/carryable_loot.gd](../scripts/gameplay/carryable_loot.gd)
  freezes non-authoritative clients pending replication.
- **Implementation:** Replicate host-owned gameplay state without allowing
  client interpolation to feed back into rules.
- **Complexity/time/risk:** L / 4–7 days plus machine testing / High.
- **Acceptance:** Five two-process runs complete with matching host/client
  carry, extraction, result, score, and retry state, including one recorded
  two-machine run.

## Newly identified greybox and interaction issues

These were discovered during the same audit and include the user's attached
safe-handle image. They are separate from the roadmap tasks above because they
are presentation, interaction-target, or content-polish issues.

### 11. Sprint animation does not read as running — partially addressed

- **Implemented:** Sprint now selects the imported CoolGuy `Run` animation
  through the `Run_loop` resolver alias. Movement speed and host-authoritative
  movement rules are unchanged.
- **Still open:** The run clip's knees and elbows do not yet read as a
  convincing running pose and need a separate animation/presentation pass.
- **Verification:** The greybox smoke test checks that walk and run resolve to
  distinct animation clips. The asset-lab smoke test already requires the
  imported `run` clip.
- **Remaining manual check:** Confirm the run clip's visual timing in a
  graphical Godot 4.7.2 session from first- and third-person views.

### 12. Safe handle hand placement is visually incorrect — adjusted

- **Observed issue:** In the attached image, the hands are visually inside or
  below the yellow handle area. The red guide marks the intended grip region:
  the hands should sit on the outer left and right safe-handle bars, not inside
  the yellow central handle/face geometry.
- **Evidence:** [scripts/test_player.gd](../scripts/test_player.gd) targets
  `_safe_handle.global_position` with only a small `0.015` offset toward the
  player. The safe's handle targets are the `Area3D` nodes in
  [scenes/greybox_test_room.tscn](../scenes/greybox_test_room.tscn), while
  the current visual grip pose is separately hard-coded.
- **Implemented:** IK targets now move outward from each handle's center and
  slightly toward the carrier, matching the outer-side red-line grip intent.
  Handle collision and host-authoritative assignment are unchanged.
- **Still open:** Confirm the exact visual placement in Godot and tune the
  offsets if the imported hand mesh still intersects the safe.
- **Complexity/time/risk:** S / 1–2 days / Medium.
- **Acceptance:** Both hands visibly contact the intended outer bars from
  neutral, high, and low camera pitch; solo and two-player carrying use the
  correct side; hands do not intersect the yellow safe face or handle volume.

### 13. Jewelry stand and individual rings have ambiguous interaction scope

- **Observed issue:** At the ring display, the player can collide with or appear
  to target the whole stand, while the intended future behavior may be to
  collect individual rings. The current content randomizer treats rings as
  decorative visual variants, so there is no explicit interaction contract.
- **Evidence:** [scenes/objects/jewelry_stand.tscn](../scenes/objects/jewelry_stand.tscn)
  has one root `StaticBody3D` with stand collision shapes and twelve
  `Marker3D` slots. The ring scenes are visual children selected by
  [scripts/presentation/slot_content_randomizer.gd](../scripts/presentation/slot_content_randomizer.gd);
  they do not expose loot interaction. The architecture explicitly says the
  stand is presentation-only and would require host-owned selection and
  replication before becoming collectible.
- **Proposed implementation:** Decide the intended scope first: decorative
  stand only, individual collectible rings, or both with distinct targeting.
  Then add explicit collision layers and interaction targets. If rings become
  loot, give each selected ring a host-owned identity, pickup state, and
  replication path; do not make visual randomization itself authoritative.
- **Complexity/time/risk:** XS for a stand-only targeting decision; M/L if rings
  become networked loot / 0.5 day to 1 week / Low for decision, High for
  collectible implementation.
- **Acceptance:** The stand and rings have an explicit interaction policy;
  prompts and raycasts target only approved objects; decorative rings cannot
  accidentally become collectible; collectible rings pass host-authority and
  reset tests if that option is approved.

### 14. Generic interaction prompt appears for non-functional objects

- **Observed issue:** The player can receive a generic “Press E to interact”
  prompt for any ray target with an `interact` method, while some visible
  objects or safe surfaces do not provide a meaningful action.
- **Evidence:** [scripts/test_player.gd](../scripts/test_player.gd) falls back to
  `"Press E to interact"` whenever the ray target has `interact`; the earlier
  audit also identified the safe/presentation mismatch. Interaction is not
  represented by a shared typed contract.
- **Proposed implementation:** Use an explicit interactable interface or
  capability check that supplies the real prompt and validates the action.
  Hide prompts for decorative collision and show a specific safe, loot, or
  deposit message only when the action is currently valid.
- **Complexity/time/risk:** S / 1–2 days / Low.
- **Acceptance:** Decorative geometry produces no prompt; valid targets show
  accurate contextual text; invalid range, line-of-sight, occupied, and
  completed states show no misleading action.

### 15. First-person full-body presentation clips at extreme pitch

- **Observed issue:** The current full-body mesh is also used for first-person
  presentation and is known to produce artifacts when looking far up or down.
- **Evidence:** [docs/current_status.md](./current_status.md) lists this as a
  current risk; [scripts/test_player.gd](../scripts/test_player.gd) modifies
  the imported full-body skeleton while camera pitch is clamped to ±85 degrees.
- **Proposed implementation:** Resolve through Task 7's presentation decision:
  either constrain and tune the full-body approach or introduce a dedicated
  first-person viewmodel.
- **Complexity/time/risk:** S/M / 1–4 days / Medium.
- **Acceptance:** Neutral, maximum-up, and maximum-down views do not show
  unacceptable head, arm, or camera clipping.

### 16. Canonical and legacy scenes can diverge in gameplay behavior

- **Observed issue:** The active greybox scene contains the current diamond,
  safe, networking shell, and presentation work, while the older test-room
  scene is still used by the safe smoke test and has different composition.
- **Evidence:** [scenes/greybox_test_room.tscn](../scenes/greybox_test_room.tscn)
  and [scenes/levels/test_room.tscn](../scenes/levels/test_room.tscn) are
  materially different; [tests/safe_carry_smoke.gd](../tests/safe_carry_smoke.gd)
  loads the legacy room.
- **Proposed implementation:** Complete Task 2, then either update tests to a
  canonical fixture or deliberately retain a small isolated fixture with
  documented purpose.
- **Complexity/time/risk:** S / 1 day / Medium.
- **Acceptance:** Tests and F5 use an intentional, documented scene strategy;
  no gameplay feature is silently validated against a stale composition.

## Recommended order

1. Confirm the canonical scene and clean-clone baseline (Tasks 1–2).
2. Implement deposit, extraction, and run state (Tasks 3–5).
3. Fix pause/input recovery and decide carry presentation (Tasks 6–7).
4. Fix safe-hand target placement (Task 12) before further carry animation.
5. Resolve sprint presentation (Task 11).
6. Define jewelry interaction scope and remove misleading prompts (Tasks 13–14).
7. Verify and extend networking only after the offline loop is stable (Tasks
   8–10).
8. Address extreme-pitch first-person presentation as part of Task 7/15.

The ring decision should remain separate from the offline diamond loop unless
the product scope explicitly changes from one valuable to multiple valuable
types. The safe-hand and sprint fixes can be implemented together as a
presentation pass, but should retain separate acceptance checks.
