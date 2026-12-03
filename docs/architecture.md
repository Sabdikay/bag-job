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

The gameplay showroom, legacy test room, asset lab and lighting comparison use
`lighting/game_lighting.tscn`, which centralizes the calibrated studio rig.
Lighting belongs to the World3D, not individual actors: newly spawned shaded
models receive it without registration or per-model scripts. New levels should
instance that scene once, or deliberately replace its lights while retaining
the environment. A project fallback environment supplies sky reflections and
AgX when a scene omits its WorldEnvironment. Separate World3D viewports need
their own rig. Greybox reflection probes capture static room geometry on visual
layer 2 (also visible on layer 1), avoiding stale reflections of moving actors.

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

Auirel's rear door uses the standard aim-and-press-E interaction on either
leaf. The host advances both hinges and pauses the swing when a body blocks it.
The door scene synchronizes its target and current pose. To try it locally,
open `scenes/levels/auirel_rear_exit_preview.tscn` and run that scene with F6.

The full Auirel walkthrough is a separate offline scene at
`scenes/levels/auirel.tscn`. Choose **Auirel · Прогулка** in the startup menu
or **Esc → Игра и Звук → Перейти в Auirel** while playing Test Room.
The settings overlay loads the destination asynchronously and
offers a return trip. When entering or restarting Auirel, it keeps the scene
paused and covered while the walking grid, ambient cast and police patrols
initialize. Quick-bar weapons, magazine or cylinder ammo, fire
modes, and unused smoke stock carry over in both directions. Both entrances
start closed. Aim at a leaf and press E
to open or close it. A single shot shatters any breakable glazing along its
path and can still hit a character behind it. The brass frames, case bases,
and other solid cover still stop shots. Aim at a storefront pane or display
case and press E or shoot to break its glass. Aim at a revealed ring tray and
press E to bag all its rings. The district spawns one physical duffel on clear
floor near the player and records that tray's ring count in the bag. If there
is no clear floor nearby, the tray remains available. E equips the duffel on
the player's back, leaving both hands free to use the equipped weapon or move
furniture. With hands free, hold G for 0.65 seconds to throw the duffel in the
aim direction. A circle shows the charge and releasing G early cancels it.
The handles and shoulder strap simulate gravity, inertia, and contact and
settle when the bag rests on the floor. The showroom uses the existing game
necklace models on smaller angled cushions. Press E to collect a necklace
and leave the cushion in place.
Aim at furniture or a case's base to grab it with E and press E again to set
it down. The cases are arranged in rows and each can be moved separately.
A resting case stays in place when its glazing breaks. Shop furniture uses
the two-handed grip and weight rules shared with Test Room.
Furniture uses the existing physical carry slot with an upright
floor-level hold point. The greybox remains the default scene, starts offline with captured input,
and exposes session selection through the Lobby button in the HUD and settings. The current
Steam lobby stays in Test Room.

Auirel instances `scenes/levels/auirel_vehicles.tscn`, which places the parked
sedan and a traffic sedan on a closed lane across the public district. Both
use the same `VehicleBody3D` scene with four suspended wheels. Traffic uses
chassis sweeps to yield to pedestrians and other solid obstacles. The offline
seat session takes over the camera and the input while preserving the player's
inventory. It checks ground and body clearance before handing control back.
Paint and lamp materials are local to each car, and spatial audio uses the
existing SFX bus. Bullets query imported solid panels and independent panes
while driving uses the chassis colliders. Rear-seat slots attach the original
jewelry duffels and release them through the rear doors. Chassis contacts
determine collision damage and pass bounded momentum to the shared ragdoll
simulation. See [Auirel driving](AUIREL_DRIVING.md) for controls and tests.

Auirel's district has a 289.8 × 249.6 m ground slab and a 32.4 × 21.6 m shop.
The north and south streets cross the side roads and continue between
residential blocks. Sidewalks and ramped crosswalks serve both streets.
The roads continue visually into the surrounding city. Invisible boundaries
at the two ends of the main shopping street and in the two rear passages stop
the player. A driven car uses the player's boundary layer while its seat is
occupied. Pedestrians and AI traffic can cross these boundaries.
The front entrance opens into the showroom. Aim at a door and press E to open or close
the staff corridor, office, manager's office, security room, restrooms, or
individual restroom stalls. The manager's safe is reached through the office.
A seated guard watches two live monitors showing the showroom and rear corridor.
The mirror above the restroom sinks reflects the room and the player's animated
body from the viewing position. The CCTV feeds update while the player is in
the security room. Mobile draws both feeds continuously from the corridor
approach until the player leaves the area, keeping the render passes stable
across the doorway. The ceiling fixture uses a downward spotlight. Both CCTV
and the mirror exclude first-person hands and equipment. The central showroom islands open toward each other, with
ring cases along the front and rear and necklace cases joining the outer ends.
The occupied chair is fixed at the workstation. Intact storefront and display
glass blocks player movement until it breaks.

Auirel composes `scenes/levels/auirel_population.tscn` for eighteen offline ambient
roles. Scene-authored profiles and ordered stops select imported animations;
physical character wrappers follow collision-sampled AStar grids spanning the
district. Public-only routes keep citizens and police out of private alleys;
the dealer uses the full grid and authored alley hideouts. A separate
director coordinates greetings, staff conversations and the dealer's police
avoidance. Shared skin hitboxes, injuries and ragdolls remain on the character
prefabs. Death stops the moving wrapper through the shared character's `died`
signal. Gunshots and frag blasts drive nearby ambient reactions. Breaking a
storefront pane by hand can draw attention from pedestrians and the detective.
The detective reuses the public navigation grid and the shared revolver's shot
pipeline. The population reports the event source so he can distinguish a
witnessed player shot from an unwitnessed disturbance.
The police dispatch controller listens for real player shots. A nearby
security guard or officer radios the report, and both cruisers follow the
same approach at a safe gap to separate stops. Each unit checks its crew's exits before
deploying. Crews use the walking grid and shared world revolver. Four ambient
responders preserve their normal schedules outside an incident. The street
officer and security guard use the shared pistol pipeline while both bouncers
use close-range punches. NPC shots do not create additional dispatch calls.
The patrol sedan, SUV, six rigs, and spatial sirens come from the supplied
Police Pack.
This population is not replicated and does not change Test Room's cast previews.
Private seated animation variants let the boss keep his authored cash-counting
and facial animation while sitting in the office chair. The accountants and
seated street civilians reuse the same pose controller with their own anchors
on original map furniture. Desk and chair occupancy use explicit physics and
query collision exceptions. Inactive corpse bones stay inert.
NPC `say()` also drives a reusable presentation component that adds a private
mouth/lip blend shape to the cast's unrigged faces. Text-timed opening blends
over skeletal gestures and restores the neutral face after dialogue; death,
knockout and fleeing stop it. Imported geometry and shared skin/material
resources remain intact. Dialogue currently has text and gestures, with no
voice audio or audio-driven lip sync.
See `AUIREL_POPULATION.md` for roles, tuning, verification and limits.

## Physical valuables

Small notes and bundles use `LooseCashPickup` query-only areas. The host
validates collection, hides each source using its collector peer ID and
increments that player's replicated pocket total. Death/disconnect return
the unsecured sources; restart rebuilds them and clears totals. They do not
use `LootCarrier` or award extraction score. Physical bags remain in the
carry path, with opt-in shape sweeps/contact stabilization inside the physics
integrator. See `LOOSE_CASH.md`.

`scripts/gameplay/carryable_loot.gd` owns a valuable's physics, pickup reach
and line-of-sight validation, exclusive holder, release and lost-item recovery.
`scripts/gameplay/loot_carrier.gd` owns the player's single carry slot and the
camera-relative hold target. The player controller forwards interaction/throw
intent and renders the resulting contextual prompt.

Held loot stays in the world as a rigid body; a bounded spring runs through
`_integrate_forces()` so collision response remains active. The carrier is
temporarily excluded from collision until the released item clears its capsule.
Player movement checks the physical loot layer so unheld items stop the
capsule at contact before its motion can overlap their rigid bodies.
Reset releases the item before moving the player.

Loot transitions and simulation require host authority. Guests receive the
diamond's transform while their local rigid body is frozen. The diamond's
loot layer lets the safe's movement sweep ignore it while the diamond
continues to collide with the moving safe walls and floor.

The player controller's procedural hand layer is presentation-only. It reads
the confirmed carry and throw signals from `LootCarrier`, applies a short
reach impulse, then blends the existing CoolGuy arm and finger bones toward a
grip pose. It always blends from the imported animation pose each frame, so
idle and walk animation remain the base and release does not leave bones stuck.

While sprinting unarmed, the player uses the retargeted CoolGuy run clip and
falls back to a faster walk when no run clip is available. The CoolGuy geometry
casts the shadow from the animated full-body pose.

Character damage volumes live under each persona's `DamageHitboxes` node.
The player and combat AI resolve a host-validated WeaponHit through the shared
DamageCalculator. A combat guard's visible vest competes with skin in the
same nearest-surface query and owns its durability. [Balance and testing](weapon_armor.md)
`DamageHitbox` areas use collision layer 2 and expose a body-part name plus
damage multiplier for host-authoritative weapon queries. They are
separate from movement collision and do not apply damage themselves; weapon
systems must validate the hit on the host.
Officer and security personas also have separate layer-1 static capsule
collision bodies, so moving gameplay bodies such as the safe cannot pass
through their visual models or damage areas. Fatal damage replaces those
standing capsules with a constrained physical-bone corpse. Mesh-derived
triangle surfaces provide shot impacts; physical bones provide fallen hit
poses and host-owned dragging. Guests apply authoritative corpse snapshots
during skinning. See `NPC_PHYSICS.md` for layers, reset and validation.

The oversized safe is owned by `scripts/gameplay/carryable_safe.gd`. Exactly
two player actors that expose `set_safe_carrying()` may occupy its two handle
areas. The host validates both handle requests, fixed orientation, separation
and release/disconnect conditions. Safe movement uses a `CharacterBody3D` and
`move_and_collide()` during physics ticks, with the safe collision shape kept
in the world; it does not teleport a simulated rigid body from render code.
Carriers are speed-limited while the safe is active and restored on release.

The showroom uses `OpenableSafe` for the imported model and its hollow
collision. The host validates the lock interaction and advances the `Open`
clip while the door's collision follows the animated panel. An obstruction
pauses the swing until the door has room. Guests sample the host's replicated
clip time. The diamond remains an independent rigid body and recovers at
the safe's current interior spawn marker if lost.

One carrier may move the safe at half speed as a deliberate offline fallback;
the second handle increases the safe to its normal capped speed. A solo
carrier blends both arms and both finger chains into the pull/grip pose, while
two carriers use the claimed handle as each player's presentation-side hand
selection. During safe carrying, hand IK targets the actual handle position
from the player's side, with solo hands reaching the safe's left and right
handle positions.
Handle claiming is limited to 1.25 m so the arm chain can reach the grip;
moving beyond 1.6 m releases that handle. The host then restores movement and
shows a release message.

## Dependency direction

`RoundRestarter` reconstructs the authored `Props` branch and resets existing
players without destroying the `NetworkWorld` session root. `NetworkWorld`
owns the authority-only reliable restart and round generation. Gameplay intent
is tagged with that generation to reject stale input after restart. Settings
UI requests the operation after confirmation and enables it only for the host.
In offline Auirel the same menu action uses the existing asynchronous scene
loader to instantiate a fresh district with its authored inventory and cash.
Personal settings persist in either location. See `ROUND_RESTART.md` for the reset contract.

`CashPackingStation` owns held cash-packing checkpoints and exclusive host
work. `PackedCashBag` unlocks its pre-existing physical body only after
sealing; `cash_packing_visual.gd` and `cash_packing_hud.gd` read replicated
state. The existing player input route carries a held-interact bit, and the
host validates the current ray, reach, actor and carry state on each work
tick. Packing awards no score and leaves extraction/run ownership separate.
See `CASH_PACKING.md` for cancellation, reset and multiplayer checks.

Character footsteps are presentation owned by the modular `Footsteps` 3D audio
node. Private animation contact tracks (or a distance fallback) follow actual
ground movement; the host emits cosmetic playback RPCs. See `FOOTSTEPS.md` for
recording provenance, tuning, surface extension points and verification.

The reusable joint and cigar scenes are presentation-only props. The player
owns the selected F action state and `SmokingVisual` places scene instances on
head/hand bones and the local camera. Settings persist the selected action;
the existing host-controlled action RPC shares the cosmetic state. See
`SMOKING_PROPS.md`.

`SmokingSession` owns player puff counts and draw timing on the host. Reliable
action updates carry counts and draw/exhale serials; clients predict gestures
and apply the authoritative burn progress to all view/body copies. The visual
layer owns ash, coals, shortening and mouth/tip wisps. Visibility changes also
refresh emitter state, so changing cameras or hand views cannot leave a visible
prop without smoke. Finished items clear after the last draw; reset/death clears
the session and pending exhalations. NPC ambient cigars use the shared effects
without the player consumption controller.

UI reads state and sends intent. Networking transports intent and authoritative state. Gameplay validates transitions. Presentation reacts to confirmed state. Avoid circular dependencies and global mutable state; introduce autoloads only for true application-lifetime services.

## Performance posture

Target modest Windows PCs first. Use simple collision, measured physics rates and bounded spawned objects. Desktop rendering uses Forward+ for studio lighting; Mobile and Compatibility are reduced-feature options (see `decisions/ADR-002-studio-rendering.md`). Profile before optimizing and record the tested hardware alongside performance claims.

`scenes/main.tscn` is a compatibility entry point that instances the playable
greybox room. Running it with F6 uses the same player/session setup as F5;
it no longer composes the obsolete player and unconnected connection menu.
Shared guard navigation parses after a frame boundary and bakes asynchronously,
keeping startup out of deferred progress-dialog callbacks.
