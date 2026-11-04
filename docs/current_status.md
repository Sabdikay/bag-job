# Current project status

Last verified: 2026-11-04  
Verified commit: `941f06a`  
Active milestone: **M1 — Offline core loop**  
Active execution plan: [`sprints/week-2.md`](sprints/week-2.md)

This file is the short, evidence-based entry point for contributors and coding
agents. It describes what is present in the repository, not what a planning
document assumes is present.

## Working now

- The Godot project boots into the greybox showroom.
- The local player can move, look, sprint, jump, reset and interact.
- The diamond can be picked up, carried physically, dropped, thrown and
  recovered if lost.
- The oversized safe has two interactable handles, collision-aware scripted
  movement, carrier separation checks and local one-/two-carrier behavior.
- Player hands have procedural carry presentation; the safe uses handle IK.
- Officer and security-guard scenes have world collision and damage hitboxes.
- Jewelry and necklace displays provide presentation-only randomized props.
- Smoke checks exist for the greybox, diamond, safe, displays and asset lab.

## Not implemented

- Depositing a small valuable.
- Validated safe extraction, run completion, results and retry.
- A complete pause/settings flow.
- ENet host/join/session lifecycle, remote player spawning or gameplay RPCs.
- Replication of loot, safe, extraction, score or run state.
- Packaged two-machine multiplayer validation.
- A dedicated first-person arms viewmodel. The current full-body procedural
  arms cannot follow extreme camera pitch without visual artifacts.

## Known decisions and constraints

- Godot 4.7.2, typed GDScript and the Compatibility renderer are the project
  target. Local fallback testing on another engine version is not release
  verification.
- The eventual multiplayer implementation is host-authoritative over ENet.
- The host must validate carry assignment, loot, extraction and results.
- Do not add Steam transport, public matchmaking, weapons, economy or
  four-player balancing before the two-player ENet slice is reliable.
- The repository currently permits a solo actor to move the safe at half
  speed. Changing that rule to a strict two-player requirement is a gameplay
  decision and must update the architecture and tests in the same change.

## Current risks

- M0 clean-clone verification is not recorded for all three developers.
- `scenes/greybox_test_room.tscn` is the active vertical slice while the older
  `scenes/main.tscn` and `scenes/levels/test_room.tscn` path still exists.
- The full-body player mesh is also used for first-person presentation. A
  dedicated viewmodel is needed before polishing pickup/carry animations.
- Multiplayer behavior is unverified because the session layer does not exist.

## Before starting a task

1. Read `scope.md`, `roadmap.md`, `architecture.md` and this file.
2. Select the first unblocked item in `sprints/week-2.md`.
3. Confirm the task's dependencies and acceptance criteria against the code.
4. Implement one bounded issue and run its listed verification.
5. Update the task status and this file when repository capability changes.

## Status maintenance rule

Update this document in the same commit when a change adds or removes a
project capability, changes the active milestone, resolves a listed risk, or
changes the canonical scene/test path. Never mark multiplayer or a test as
working based only on code inspection.
