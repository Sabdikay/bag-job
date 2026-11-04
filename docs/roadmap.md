# Prototype roadmap

The goal is a small, replayable vertical slice—not a broad collection of unfinished systems. Each milestone must satisfy its exit criteria before the next begins.

## M0 — Foundation (verification still open)

- Project opens with the pinned Godot version.
- Main scene loads a test room, player placeholder, and UI shell without errors.
- Repository workflow, architecture, scope, and test plan are documented.
- Every teammate can run the same project from a clean clone.

Exit: all three developers complete the clean-clone smoke test.

## M1 — Offline core loop (current)

- Player can move, look, interact, and pause.
- One small valuable can be collected and deposited.
- The oversized safe requires two handles represented by local test actors.
- Extraction produces an unambiguous result and retry.

Exit: a new player understands the goal without verbal explanation and can complete one run.

## M2 — Two-player ENet vertical slice

- Host, join, leave, timeout, and retry work on two machines.
- Host owns loot, safe carrying, extraction, scoring, and failure state.
- Both players see the same outcome after disconnects and ordinary latency.
- A complete run is possible from lobby through results without editor intervention.

Exit: five consecutive remote sessions complete without a progression-blocking defect.

## M3 — Pressure and route choice

- One pressure source changes player decisions without making failures arbitrary.
- One route choice has readable risk and reward.
- Audio and feedback communicate danger, carrying state, and extraction state.

Exit: at least 70% of playtesters can explain why they succeeded or failed.

## M4 — Production validation

- Performance meets the agreed minimum hardware target.
- Onboarding, settings, accessibility basics, and recovery paths are present.
- Art direction is coherent using licensed or team-owned assets.
- Packaging and two-machine regression checks are repeatable.

Exit: the team decides from playtest evidence whether to expand to 2–4 players and evaluate Steam transport.

## Explicitly later

Steam transport, public matchmaking, host migration, four-player balance, progression, large levels, advanced weapons, and destructible environments are not prototype prerequisites.
