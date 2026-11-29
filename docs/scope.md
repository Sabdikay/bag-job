# BAG JOB prototype scope

Status: Draft 0.1  
Team: Three developers  
Initial platform: Windows PC  
Initial mode: Private online cooperative play  
Prototype players: 2  
Target after validation: 2–4

## Product promise

Getting the valuables out is harder than stealing them.

## Design pillars

- Shared burdens create cooperation.
- Failures have understandable causes.
- Players can recover from mistakes.
- The objective is visually readable.
- Reliability comes before simulation complexity.

## Included in the prototype

- One showroom
- One oversized safe with two carry handles
- Small valuables
- One route decision and one pressure source
- One extraction zone
- Results and retry
- A pistol interaction slice with host firing and a shared armed walk for
  co-op presentation

## Excluded from the prototype

- Banks, an open world, and driving
- Host migration and public matchmaking
- Full destruction and advanced weapon handling
- Global photo uploads and automatic video generation

The pistol slice is an explicit exception to the earlier prototype exclusion
of advanced weapons. Multiplayer weapon presentation covers the drawn state,
locomotion and aim. The requested NPC death/drag slice adds host-simulated
corpses and shared corpse poses. Guest firing, general ammo/health/player-death
replication and progression remain excluded. See `NPC_PHYSICS.md`. Auirel's
offline walkthrough also includes two sedans for traffic and player driving.
The co-op prototype milestones remain focused on the showroom.

## Technical direction

- Godot 4.7.2 with typed GDScript and desktop Forward+ rendering; see ADR-002
- `CharacterBody3D` player controller
- Host-authoritative ENet multiplayer
- Simple collision shapes and built-in Jolt physics
- Evaluate GodotSteam multiplayer only after the core ENet loop is reliable

Any new mechanic must replace another task or explicitly move a milestone.
