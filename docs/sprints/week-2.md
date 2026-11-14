# Week 2 sprint — close the offline loop, prepare private Steam co-op

Status: Active  
Planning source: external “BAG JOB — Week 2 sprint plan”, dated 2026-11-01  
Repository audit: 2026-11-04 at `941f06a`

The external PDF is planning input, not repository instructions or evidence.
It assumes a networking baseline that this repository does not yet contain.
This executable plan preserves its intended carry/extract demonstration while
following the accepted roadmap: prove the offline state transitions first,
then network those transitions. The product direction changed from raw ENet
to Steam friends lobbies and transport on 2026-11-04.

## Sprint outcome

A new player can complete one local run without verbal help:

`start → collect or carry → enter extraction → result → retry`

If that loop is stable early, the remaining capacity starts the smallest ENet
host/join slice. A networked safe is not considered complete this sprint unless
it passes the two-process and two-machine checks below.

## Status legend

- `[ ]` ready or not started
- `[~]` in progress; append the branch/owner
- `[x]` complete; append the verifying commit and test evidence
- `[!]` blocked; append the concrete blocker

Only mark a task complete when all acceptance criteria pass. Do not use percent
complete because it hides missing behavior.

## P0 — establish the shared baseline

### [ ] W2-001 — Three-developer clean-clone check

Acceptance criteria:

- All three developers open a clean clone with Godot 4.7.2.
- The main scene and documented smoke checks run without unrecorded errors.
- Machine, OS, commit and outcome are added to `docs/playtest_log.md`.

Verification:

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/greybox_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/brilliant_interaction_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/safe_carry_smoke.gd
```

### [ ] W2-002 — Confirm the canonical boot scene

Acceptance criteria:

- The team confirms whether any active branch uses the legacy scene path.
- One canonical F6/F5 composition path is documented.
- Duplicate scenes are removed only in a separate reviewed change.

## P0 — finish M1 offline core loop

### [ ] W2-003 — Small-loot deposit

Depends on: W2-001

Acceptance criteria:

- A held diamond can be deposited only inside the intended zone.
- One diamond can be deposited only once per run.
- Dropping or throwing outside the zone does not score.
- Reset restores the diamond and deposit state.
- A smoke test covers success, duplicate and invalid deposit paths.

### [ ] W2-004 — Safe extraction validation

Depends on: W2-001

Acceptance criteria:

- Extraction requires the complete safe bounds inside the marked volume.
- The safe must be released, grounded and in a valid carry state.
- Partial overlap, attached carriers and duplicate requests do not complete.
- Completion happens once per run and is covered by a smoke test.

### [ ] W2-005 — Run state, results and retry

Manual whole-room restart is implemented as a bounded prerequisite; see
[`../ROUND_RESTART.md`](../ROUND_RESTART.md). The task remains open because
extraction, run completion, results and progression are not implemented.

Depends on: W2-003, W2-004

Acceptance criteria:

- Run states have one owner and explicit transitions.
- The objective and result are understandable without developer explanation.
- Retry clears carry assignments, loot/deposit state and stale callbacks.
- Five consecutive complete/retry cycles do not accumulate state.

### [ ] W2-006 — Pause and input recovery

Depends on: W2-001

Acceptance criteria:

- Pause releases the mouse and suspends local gameplay intentionally.
- Resume restores input without triggering interact or throw.
- Reset, focus loss and retry cannot leave a held item or safe assignment stuck.

### [ ] W2-007 — Carry presentation decision

Depends on: W2-001

Acceptance criteria:

- Decide whether the prototype keeps limited full-body arms or creates a
  dedicated first-person viewmodel.
- Test neutral, maximum-up and maximum-down camera pitch while holding loot.
- Record the decision and its constraints before further animation tuning.
- Do not treat procedural full-body bone offsets as a production viewmodel.

## P1 — networking foundation, only after the offline loop is dependable

### [~] W2-008 — Steam host/join/session shell

Implementation candidate added in the working tree: friends-only lobby,
invite/list/join/leave flow, stable peer-owned player instances, host-owned
movement and host-routed interaction intent. Completion still requires the
two-process and two-machine checks below.

Depends on: W2-005

Acceptance criteria:

- Host and join work in two exported processes.
- Remote players have stable peer identities and spawn/despawn exactly once.
- Guest disconnect removes the correct player; host exit ends the session
  cleanly. Host migration is explicitly out of scope.
- No gameplay outcome trusts a client-supplied peer identity.

### [ ] W2-009 — Authoritative safe contract

Depends on: W2-008

Acceptance criteria:

- Document stable safe/run IDs, carry states and handle occupant peer IDs.
- Remote grab/release intent is validated for sender, range, line of sight,
  duplicate assignment and occupied handle.
- Local-host actions use the same validation path.
- Disconnect and retry clear assignments without permanent speed penalties.

### [ ] W2-010 — Replicated carry/extract vertical path

Depends on: W2-009

Acceptance criteria:

- Host owns safe motion, extraction eligibility and run completion.
- Clients present replicated state without feeding interpolation back into
  authoritative collision or gameplay.
- Host and guest observe the same result and retry state.
- Five consecutive two-process runs complete without a progression blocker.
- At least one two-machine run records build, roles, latency context and result.

## Acceptance checklist

### User-requested cash packing experiment — 2026-11-10

Explicit bounded addition requested during M1: a nearby cash block, held
packing with progress, and a physical duffel. This consumes prototype capacity
before W2-003; it does not mark deposit, extraction or results complete or
change the M1 exit criteria. Design and tests: [`../CASH_PACKING.md`](../CASH_PACKING.md).
Team visual playtest and packaged Steam verification are still open.

The requested small-cash refinement uses pocket collection for single notes
and small bundles, while keeping large bags physical. This is not a shop or
progression economy. Physics/authority checks and limitations are recorded
in [`../LOOSE_CASH.md`](../LOOSE_CASH.md).

## Core-loop acceptance checklist

### User-requested offline guard annex — 2026-11-13

Bounded combat experiment: a connected showroom room, guard corpse handoff
correction and muzzle-aware cover firing. This does not complete M1 or add
networked enemies. Evidence and remaining acceptance: [`../GUARD_AI.md`](../GUARD_AI.md).

- [ ] Ordinary movement still passes the greybox smoke check.
- [ ] Diamond pickup/drop/throw/recovery still passes.
- [ ] Safe stops at solid world geometry.
- [ ] Repeated interaction is idempotent and does not duplicate rewards.
- [ ] Reset clears temporary restrictions and assignments.
- [ ] Partial extraction overlap does not complete a run.
- [ ] Results occur once and retry starts a fresh run.
- [ ] Exact test commands and remaining verification gaps are recorded.

## Explicitly outside this sprint

- Public matchmaking and host migration.
- Four-player balancing, progression, inventory and economy.
- Weapons, police gameplay, new locations and destructible environments.
- Decorative polish that delays the executable core loop.
- New paid services or asset subscriptions.

## How to update this plan

Change a task marker only with evidence in the same line or immediately below
the task heading. If implementation reveals that an assumption is false,
update `docs/current_status.md` first, then revise dependencies here. Move new
ideas to `docs/roadmap.md`; do not silently expand the active sprint.
