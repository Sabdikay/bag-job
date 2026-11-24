# NPC hits, death and dragging

The officer and security guard use the same reusable hit/death system. The
2026-11-11 requested slice adds physical NPC corpses; player death, guest
weapon firing and general combat replication remain separate work.

## Behavior

- Fatal damage pauses the current animation, including eye animation, and
  hands the pose to sixteen constrained physical bones. Gravity and the shot
  impulse collapse the body; there is no whole-model death rotation tween.
- Look at a corpse within interaction reach and press **E** to drag the
  selected body part. Walk to pull the connected body; press **E** again to
  release, including while looking away. Carrying loot/a safe prevents a new
  drag. Death, excessive separation, disconnect and round reset release it.
- Only the host simulates corpses and grants drag ownership. Guests receive
  poses and confirmed ownership at 20 Hz through the existing session. The
  room generation rejects old pose packets after restart, including late joins.
- Restart stops physics, removes body interaction collision, clears wounds,
  restores the authored NPC transform/health and resumes animation/patrol.
- While walking, both NPCs play the imported Idle eye keys over the Walk clip's
  static eye keys. Eyes stop on death and resume after restart.

## Bullet injuries

The player's pistol and AR-15 share these values for each registered hit.

| Region | Damage |
| --- | ---: |
| Head | 100 HP |
| Neck | 70 HP immediately with delayed bleeding |
| Chest | 27 HP |
| Lower torso | 20 HP |
| Arms, hands, legs and feet | 15 HP |

Player and NPC damage now share `BulletInjuries`. A damaging neck hit starts a
host-owned random 10–15 second bleed clock, keeps health at least 1 for that
hit, and causes death at expiry. While bleeding, follow-up neck hits apply
normal damage and can kill immediately without restarting the clock.
Other lethal hits still kill immediately. Death stops droplet emission; round
restart clears all wound nodes and the clock. NPC recovery also clears them.
This is a game rule, not a physiological simulation or a treatment mechanic.

`BulletWound` emits short gravity-driven blood droplets at the impact.
On fitted humanoids the persistent stain clips to the struck skin triangle
and follows its vertex weights through animation and ragdoll motion.
Neck wounds pulse until death. Each actor
keeps at most 16 wounds. The local player receives a red screen-edge hit flash lasting about 1.3 seconds;
repeat shots strengthen/refresh it, the aiming center stays clear, and restart
clears it immediately. `damage_feedback_smoke.gd` checks its lifecycle.
The player now instances `humanoid_damage_hitboxes.tscn` with the same fitted,
skeleton-following anatomical regions as the NPCs, including a separate neck.
Guard shots classify the struck skin region instead of always reporting torso.

Damage remains host-owned. Existing limitations on guest firing and replicated
player health, death and wound cosmetics remain; this slice does not add them.

Verification: `tests/bullet_injuries_smoke.gd` checks every persona and the player,
neck survival, delayed death, repeat hits, reset cancellation and other lethal hits.

## Implementation

`humanoid_mesh_profile.gd` derives cached bone-local convex volumes and triangle
surfaces from the imported skin. Fingers/eyes follow their enclosing region.
Weapons exclude their shooter from both physics raycasts and custom triangle
surface queries. Close downward shots at corpses cannot hit the shooter’s own
skin or start self-injuries. `corpse_shooting_smoke.gd` covers both pistol and
AR-15 angles that cross the shooter’s skin before reaching a corpse.
Player-mounted weapons use the camera aim point at all ranges. Hip fire hides
the crosshair. Rifle spray uses the same pattern in hip fire and ADS.
Cover can block the sight ray or the portion of the barrel before the target.
The rendered gun still sways, transitions into ADS, and kicks on a shot.
Weapons query fitted triangle surfaces in the current bone pose. The impact
mark follows the struck bone, with a small surface offset and a higher-contrast
rim for visibility on dark clothing. Head and neck marks are smaller. The
existing brief droplets and neck-bleeding behavior remain.

Triangles follow their dominant anatomical region. Blended shoulder/elbow
seams are an approximation, not per-frame CPU skinning of every mesh vertex.
New humanoid rigs need mapped bones and a surface/pose regression check.
`tests/npc_view_shot_smoke.gd` checks fitted head, torso, arm and leg surfaces
across the ten cast prefabs. It also fires both weapons at close range in hip
fire and ADS and checks actual health loss and surface attachment on the
officer and security guard.

`humanoid_ragdoll.gd` owns physical bones, bounded drag impulses and authoritative
snapshots. `corpse_bone.gd` exposes interaction through the existing player
ray/host request route. Layer 4 (bit value 8) is used for corpse interaction;
standing damage areas retain layer 2. Corpse bones ignore other corpse bones
and keep floor, wall and prop contact. They are connected from the death pose.
The body clears solid walls before the fall, and any movable furniture or
walking capsule that already intersects the death pose is excluded until
the body separates from it. `corpse_bone.gd` caps velocity and per-step turn
so a sharp contact correction cannot produce a visible limb flip. The lethal
hit enters the normal fall, and a later hit can nudge a body that is still
settling. A parked corpse keeps its hit surfaces and only wakes for an
explicit push or drag.

After settling, the bones become static and the hitbox controller keeps its
last pose without per-frame updates. Host snapshots slow from 20 Hz to 2 Hz
for parked bodies and go back to 20 Hz when a body wakes. An offline room
skips snapshot work.

`npc_eye_motion.gd` is a skeleton modifier that applies only the imported Idle
eye tracks during Walk. It leaves other bone animation and ragdoll poses alone.

Godot restores animation poses outside its skeleton-modifier pass. Hit queries
and snapshots therefore read the physical bone transforms directly during
death. `corpse_pose.gd` applies guest poses during skinning, after animation.
Guest corpses are pose followers, not a competing physics simulation. After
disconnect they retain their last pose until the room is restarted.

Unarmed sprint resolves a real Run clip when present, otherwise plays the
existing Walk clip at the sprint/walk speed ratio. This fixes the missing
`Run_loop` warning without fabricating an animation asset.

## Verification

Run with Godot 4.7.2:

```sh
godot --headless --editor --path . --import --quit
godot --headless --path . --fixed-fps 60 --script res://tests/npc_hitbox_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/auirel_ragdoll_stability_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/npc_eye_motion_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/npc_ragdoll_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/pistol_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/ar15_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/round_restart_smoke.gd
```

Two terminals, host first (localhost UDP port 17946):

```sh
godot --headless --path . --script res://tests/npc_ragdoll_network_smoke.gd -- --npc-host
godot --headless --path . --script res://tests/npc_ragdoll_network_smoke.gd -- --npc-client
```

The corpse tests check both personas, surface head hits/near-head misses,
physical settling, independent joint orientation, accurate fallen damage
regions, real interaction-ray dragging/release, reset and same-frame
death/reset. The ENet test checks guest pose reception, host-validated guest
dragging, rejected client ownership, shared restart and stale snapshot rejection.
The Auirel stability test checks all 14 cast members across the seated,
standing and moving poses that reproduce the launch. It measures pelvic rise,
sideways travel and per-step rotation, and verifies that settled bodies keep
their hit surfaces without dynamic simulation or hitbox updates.

For packaged two-machine validation: host a private session, join as guest,
shoot each NPC while walking/turning, and compare collapse and head wounds.
Have the guest drag/release each body around a corner; check walls, invalid
reach and competing pickup attempts. Disconnect a dragging guest. Rejoin
after a restart, kill an NPC again, then restart while dragging. Verify both
peers see standing clean NPCs and can interact again. Record latency, engine,
revision and results in `playtest_log.md`. Guest firing and replicated wound
cosmetics are not added by this change; host/client corpse poses are.

Local automated ENet is not a packaged Steam/two-machine certification.

Verified locally on 2026-11-11 with Godot 4.7.2: editor import, both NPC tests,
pistol, AR-15, footsteps, crouch pose regression, five-round restart, both
corpse ENet processes and both existing restart ENet processes passed their
assertions. The corpse ENet test starts at room generation 3 to exercise late
joining and checks the guest's actual skeleton skinning pass. Forward+ visual
inspection confirmed both collapsed models have independently posed limbs.
Sandboxed runs emit a macOS certificate-access diagnostic; the AR-15 fast
headless shutdown also reports retained audio resources. The final editor
import and ENet runs outside the sandbox had no script errors or warnings.
