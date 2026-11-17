# Guard combat laboratory

## Current entry point — 2026-11-13

### Patrol, drawing and grip stability

Patrol and unconfirmed investigation use each persona's native unarmed
Idle/Walk clips with the pistol hidden. Confirmed combat blends into the
existing armed clips over a 0.6-second draw; the pistol appears near the
end and cannot fire until the draw completes. Confirmed SEARCH retains the
weapon; returning to patrol blends back and holsters. This is a procedural
transition using existing clips, not a new authored holster-grab animation.

The guard AnimationPlayer now uses a manual clock: reset, select/blend,
and advance happen together on a physics tick, followed by skeletal aiming.
Previously the reset and idle animation sampling could expose different poses
between frames. Aim direction uses a stable body anchor with smoothing rather
than feeding the previous hand/muzzle position back into itself. A crouch
blocked by the wall is not retried at the same position every stance timer.

`guard_weapon_smoke.gd` checks native clips, hidden patrol weapon, timed draw,
no early fire, combat/search persistence, return to unarmed patrol and sampled
stationary hand displacement. It can run graphically and captures patrol and
armed views to /tmp. AI, crouch, pursuit and death regressions also pass on
the 4.4.1 fallback; target-version/Steam enemy replication remain unverified.

### Pursuit and annex seam correction

The annex formerly baked navigation only for itself. The integrated version
now bakes one world-space region from the static colliders in both rooms,
including the doorway. Guards can physically follow a last-seen position
into the showroom instead of stopping at the annex navigation boundary.

Confirmed combat retains awareness for 18 seconds after losing sight.
Guards stand to pursue, approach the last witnessed location, then pause,
turn and inspect neighbouring navmesh points. Brief occlusion does not drain
confirmed suspicion or require the initial reaction delay again. Alerted
vision is wider, but remains range/FOV/occlusion checked. Hidden player
transforms do not update last_known or body aim; an audible shot may update
the search location. Losing sight never authorizes shooting through a wall.

The shared wall now belongs only to the showroom. The annex has the same
floor elevation, wall height and north/south boundary as the original room,
and its floor starts at the original floor edge rather than overlapping it.
This removes coplanar wall/floor fighting. The doorway label is one-sided.

`guard_pursuit_smoke.gd` scripts acquisition, occlusion, hidden-player
movement, physical pursuit through the doorway and reacquisition. It does
not claim manual keyboard playtesting. `guard_room_smoke.gd` also checks
that a shared-wall probe finds exactly one collider and navigation reaches
the showroom. Two rendered seam views are captured by
`guard_annex_visual_review.gd` into /tmp and were inspected for z-fighting.

Run the normal showroom. The eastern wall now has a 3 m walk-through opening
at z=-3 into `Props/GuardRoom`, centred at x=24.2. The opening is offset from
the existing z=1 showroom divider so that its end does not split the passage.
It reuses the lab composition
without a second player, environment or HUD. Pick up the normal showroom
weapon before entering. Settings → Start again rebuilds both guards and their
navigation with Props. The standalone scene remains a test harness, not the
required playtest entry point. Its F6 restarts; R reloads the pistol.

Enemy gameplay remains offline-only. The annex geometry is present online,
but guards are removed on entering an online session; enemy AI/state/health
replication and guest firing are not implemented by this change.

Combat animation now restores bone poses before sampling the rotation-only
retargeted clips. Death prevents further guard modifiers and restores segment
translations before physics takes over, avoiding persistent shoulder offsets
and accumulating pelvis translations. Corpse labels disappear on death.

Shooting requires a clear muzzle-to-target ray, separate from eye visibility.
Blocked crouched guards stand; blocked standing guards look for a nearby
navigable lateral firing position at a bounded cadence. Cover markers must
offer a firing lane, not merely hide the guard. Bullets never bypass walls.
This remains basic positioning, not coordinated squad tactics.

Verification on Godot 4.4.1 Catalina fallback, isolated copy:
`guard_ai_smoke`, `guard_pose_smoke`, `guard_death_smoke`, `guard_room_smoke`
and `npc_ragdoll_smoke` pass. The death test also ran graphically; both corpse
captures were inspected without the stretched arms shown in the report.
Fallback graphics report unsupported SSAO/SSIL; some headless runs retain the
previous ObjectDB/resource cleanup diagnostic. Godot 4.7.2, two-machine Steam,
and extended manual combat acceptance remain unverified.

## Earlier experiment notes (superseded where noted above)

## Crouch correction and acceptance evidence

Fixed-angle leg rotations were replaced with a two-bone analytic solve using
each skeleton's thigh/shin lengths and animation-derived foot transforms.
Both feet retain their position and orientation as the pelvis lowers. The
`guard_pose_smoke.gd` test checks 12 repeated cycles on both skins with a
1 cm foot-position tolerance. Crouch now selects armed idle and requires low
movement speed. Death disables the pose modifier before ongoing ragdoll
simulation. A rendered close-up was inspected; the isolated run reported 54 FPS.
This single sample does not certify sustained combat performance.

Remaining production acceptance: multi-angle motion review of both skins,
sustained frame-time profiling, cover peeking/coordination, and guest-side
networked enemy replication. This lab remains offline. Do not describe the
entire enemy system as equivalent to Payday based on these smoke tests.

The latest visual comparison uses the existing armed Idle/Walk library,
retargeted by bone name and stripped of translation tracks to preserve each
guard's proportions. This replaces the unarmed base pose that made shoulder
steering visibly distort the grip. Velocity now accelerates/decelerates;
authored cover markers are ranked by travel distance after visibility and
occupancy checks. Cover behavior is still an initial implementation, not
Payday-equivalent tactical acceptance. Graphic review measured 12–53 FPS
across runs on this iMac; performance is not certified. The comparison capture
is generated by `tests/guard_visual_review.gd` to /tmp, outside Git assets.

Latest corrections: the outer AI capsule now delegates damage to its persona,
so the shared player weapon trace ignores movement collision and reaches skin
surfaces. The test fires through PistolWeapon._on_fired at the posed head and
verifies actual death. A guard-specific SkeletonModifier callback adapter
supports 4.4 and newer callback forms. Close-range confirmed combat uses a
blended skeletal crouch with a shortened movement capsule. The crouch rule is
basic engagement positioning, not a complete cover planner.
The expanded suite also checks real patrol displacement and combat crouch.
Behavior assertions pass; shutdown still reports a resource cleanup warning.
Visual acceptance and performance measurements remain open.

Open `scenes/guard_combat_lab.tscn` and run the current scene (F6).
This separate offline level equips the existing pistol and spawns the security
guard and officer personas. R restarts the room; RMB aims and LMB fires.
R is reserved for laboratory restart rather than manual reload in this scene.

## Implementation and acceptance

The first bounded combat slice uses typed GDScript and built-in navigation.
No new binary addon is required. A future behavior-tree adapter can replace
decision selection without replacing existing damage/ragdoll personas.
Guards patrol, accumulate visual confirmation, investigate nearby shots,
remember the last seen location, pursue through baked navigation, shoot with
reaction delay and spread, reload, damage the player, and stop on death.
The central wall blocks vision and bullets. HUD exposes health and guard state.
This is an offline test scene, not networked enemy replication or a complete
Payday-style squad director. Weapon grip/locomotion polish, cover selection,
friendly coordination and hearing footsteps are subsequent work.

The pistol attaches to the existing RightHand bone and the shared body-aim
modifier steers the arms toward the target. Character locomotion switches
between idle and walk; shots play the existing SFX. Path updates are throttled
to avoid recomputing moving-target routes every physics frame. Vision retains
a separate 0.15-second scan cadence. The expanded smoke test additionally
checks noise investigation, ballistic occlusion and a route around the wall.

Run `godot --headless --path . --fixed-fps 60 --script res://tests/guard_ai_smoke.gd`.
The test checks two skins, frontal/rear/occluded visibility, shooting, damage
and fatal-damage AI shutdown. Target engine remains Godot 4.7.2.
The iMac runs Godot 4.4.1 with OpenGL Compatibility. Triangle surfaces now use
ArrayMesh.generate_triangle_mesh, and engines lacking TriangleMesh's segment
query use Geometry3D segment/triangle intersection over the same mesh faces.
The modern accelerated segment query remains in use where available.

The LIES archive supplied by the user is a Payday-specific Lua mod, used as
design reference only. Its code and assets are not incorporated.

## Recorded verification

On the iMac (macOS 10.15.8, Godot 4.4.1), all seven AI assertions and the
existing NPC ragdoll regression pass after the mesh API compatibility fix.
No target-engine or manual visual acceptance is claimed. Import metadata
changed by the fallback import was restored to its original tracked state.
Steam's installed 4.7.2 binary fails during dyld Metal symbol resolution on
this machine. The saved regular runtime log identifies 4.4.1/OpenGL.
