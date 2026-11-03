# Architecture

## Runtime boundaries

| Area | Owns | Must not own |
| --- | --- | --- |
| Gameplay | Carry rules, loot rules, extraction, scoring, run state | UI layout or transport details |
| Networking | Session lifecycle, requests, replication, peer ownership | A second copy of gameplay rules |
| Player | Input intent, movement, camera, interaction requests | Authoritative rewards or extraction |
| UI | Menus, prompts, status, results presentation | Trusted game state |
| Scenes | Composition and references | Large amounts of reusable rule logic |

## Authority model

The host is authoritative for spawned loot, carry attachment, damage, extraction eligibility, score, and final results. Clients send intent; they do not announce successful outcomes. Presentation may predict reversible feedback, but the host response corrects it.

Each replicated entity needs one clear owner, a stable network identity, and an explicit spawn/despawn path. Network messages must be bounded and validated for sender, state, distance, and rate where relevant.

## Scene composition

- `scenes/main.tscn` composes the active level, players, and top-level UI.
- Reusable actors and interactables live in their own scenes.
- Level scenes place content but do not duplicate gameplay rules.
- Scripts are grouped by responsibility under `scripts/`.
- Shared tuning should become resources only after two real consumers exist.

The decorative jewelry stand composes imported GLBs, normalized ring wrapper
scenes and twelve local markers. `scripts/presentation/slot_content_randomizer.gd`
owns weighted visual selection, neighbour avoidance and regeneration cleanup.
The level places one reusable stand scene. These models have no loot rules or
network state; making them collectible later requires host-owned selection and
replication, rather than trusting independent visual draws. See
`docs/JEWELRY_STAND.md` for the measured mounting coordinates and public controls.

The eastern necklace display reuses the same randomizer with a single marker
and four normalized necklace scenes. Each room creation draws one decorative
variant with equal weights. Wrappers own scale, seating and hiding the exported
modelling helper. See `docs/NECKLACE_DISPLAY.md` for placement and checks.

## Physical valuables (offline M1 slice)

`scripts/gameplay/carryable_loot.gd` owns a valuable's physics, pickup reach
and line-of-sight validation, exclusive holder, release and lost-item recovery.
`scripts/gameplay/loot_carrier.gd` owns the player's single carry slot and the
camera-relative hold target. The player controller forwards interaction/throw
intent and renders the resulting contextual prompt.

Held loot stays in the world as a rigid body; a bounded spring runs through
`_integrate_forces()` so collision response remains active. The carrier is
temporarily excluded from collision until the released item clears its capsule.
Reset releases the item before moving the player.

Loot transitions and simulation require host authority. Clients are frozen
pending a later replication implementation. This slice adds no RPCs, transport,
deposit, score or extraction rules.

The player controller's procedural hand layer is presentation-only. It reads
the confirmed carry and throw signals from `LootCarrier`, applies a short
reach impulse, then blends the existing CoolGuy arm and finger bones toward a
grip pose. It always blends from the imported animation pose each frame, so
idle and walk animation remain the base and release does not leave bones stuck.

Sprint presentation is also presentation-only: Shift selects the existing
walk animation at a higher playback rate while movement speed increases. The
CoolGuy geometry is explicitly kept shadow-casting, so the animated full-body
pose updates the player shadow without introducing a second first-person rig.

Character damage volumes live under each persona's `DamageHitboxes` node.
`DamageHitbox` areas use collision layer 2 and expose a body-part name plus
damage multiplier for future host-authoritative weapon queries. They are
separate from movement collision and do not apply damage themselves; weapon
systems must validate the hit on the host.

## Dependency direction

UI reads state and sends intent. Networking transports intent and authoritative state. Gameplay validates transitions. Presentation reacts to confirmed state. Avoid circular dependencies and global mutable state; introduce autoloads only for true application-lifetime services.

## Performance posture

Target modest Windows PCs first. Use simple collision, measured physics rates, bounded spawned objects, and the Compatibility renderer. Profile before optimizing and record the tested hardware alongside performance claims.
