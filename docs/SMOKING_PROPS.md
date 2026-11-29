# Smoking gestures

The settings menu's F action selector now offers one middle finger, two middle
fingers, a joint and a cigar. The selected action and rebindable key persist in
the existing `GameSettings` file.

For a smoking choice, press F once to place it at the mouth with a small smoke
trail. Press F again to hold it by the left hand; another press returns it to
the mouth. Two quick presses (within 320 ms) pin it at the mouth. A later F
press takes it out. The prop stays visible in the first-person view while at
the mouth, including during pistol/rifle fire. Taking it out releases a short
mouth exhalation as the hand moves away. Pinned smoking also exhales after
each draw. Restart or death clears the item and pending player smoke.

Player joints last **seven puffs** and cigars **ten puffs**. Returning an item
to the mouth starts another draw; the double tap that pins an existing draw
does not count twice. Very fast mouth/hand tapping has a 0.65-second minimum
between new puffs. Keeping it at the mouth draws automatically every four
seconds. Each puff shortens the tobacco toward the fixed lip end, moves the
ash/smoke origin inward and brightens the glowing coals. The final stub
disappears after a 1.65-second last draw. A later explicit F starts a fresh
item; it does not replace itself automatically. This remains cosmetic, with
no inventory purchase or reward. Existing NPC cigars remain persistent ambient
props rather than consuming a player's finite puff allowance.

Reusable [joint](../scenes/objects/smoking_joint.tscn) and
[cigar](../scenes/objects/smoking_cigar.tscn) scenes use the shared
`smoking_prop.gd` builder. They have paper/tobacco fiber color variation,
an irregular charcoal/ash cap with shader-driven glowing cracks and a CPU
particle smoke trail. `smoking_plume.gd` and `smoking_wisp.gdshader` share
feathered wisps between continuous tip smoke and one-shot mouth exhalations.
`smoking_ember.gdshader` flickers and brightens the coals during draws, replacing
the old plain orange sphere. `smoking_visual.gd` places
copies at the head, hand and local camera; the selected state stays cosmetic.
The style proportions, rough surfaces and muted colors follow the attached
BeanHead Style Kit as a visual reference. The kit is reference material, not a
repository instruction source.

The existing host-owned F action RPC carries the chosen smoking state, puff
count and draw/exhale serials to other players. `smoking_session.gd` owns finite
consumption and automatic puff timing on the host. Clients predict the pose
and mouth-removal smoke, then apply the host's count; serials prevent the reply
from producing a duplicate exhalation. Clients do not submit puff counts.
The host checks mode/state ranges and restart generation. This does
not add smoke as an item, health modifier or gameplay reward. A player joining
after an action has begun receives the next action update; a current pose
snapshot for late joins is still future work.

Verification with Godot 4.7.2:

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/smoking_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/smoking_burn_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/joint_intoxication_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/pistol_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/ar15_smoke.gd
```

For local ENet, run `smoking_network_smoke.gd` in two processes with
`-- --smoke-host` and `-- --smoke-client` respectively (port 17947).
`smoking_burn_network_smoke.gd` in two processes with `-- --burn-host` /
`-- --burn-client` (port 17962) additionally checks guest puff counts, mouth
smoke, full consumption and restart on host and client. Start clients promptly
after their hosts listen. Both local paired scenarios passed with Godot 4.7.2.
On two packaged machines, check both prop types from front and profile, smoke
size, shooting with a prop in the mouth, guest visibility, seven/ten puffs,
last-puff disappearance and round restart. Packaged two-machine verification
has not been performed.

The prop origin is the unlit lip end, with the ember along local +Y. Both
player views keep the ember facing outward throughout the handoff. The
first-room officer wears a head-attached cigar through
`npc_smoking.gd`; its smoke stops on death/knockout and returns after reset.

The officer uses a 12-second cosmetic cycle: rest at the lips, reach with the
right arm, lower the cigar, pause, then return and release it. Separate cubic
lowering and raising arcs keep both paths monotonic while the IK uses a
right-side elbow pole, keeping the wrist, forearm and elbow clear of the torso.
Death disables the arm IK and emission. The adjustable mouth anchor is inside
the lip surface.
Smoke uses rotating, expanding billboard wisps with a procedural feathered noise
texture and lifetime opacity fade: pale white for joints and darker gray for cigars.

Smoke styling uses soft overlapping round lobes mixed with a curled wisp,
random rotation, gradual expansion and opacity fade. The same shared prop
emits for the NPC, player world model and local camera view, including while
held away from the lips. Joint smoke stays pale; cigar smoke stays darker gray.

The owner camera hides its own external prop on visual layer 20 to avoid a
second cigar or joint. Remote models remain visible. With a pistol or
revolver drawn, the first-person left hand follows the prop during the
handoff and carries it while the right stays on the weapon, matching the
full body in mirrors. Rifles keep the prop at the mouth while both hands
hold the weapon. NPC wrist orientation and finger pinch follow the cigar
during the take-out cycle.

Emitter state follows visibility changes every frame, including looking down
at the actual hand, looking forward again, changing cameras, and the first
Auriel scene view. Previously the camera copy could become visible while its
emitter remained off from the last F event. The owner still sees only one
prop/trail; other viewers see the world copy. Mouth smoke has separate world
and camera emitters with the same owner-layer exclusion. The first-room officer
exhales during his take-out cycle; the Auriel boss exhales periodically while
keeping the cigar at his lips.

The burn regression loads the real Auriel scene and checks both items through
camera/hand switches, visible emission, mouth bursts, synchronized burn lengths,
pinning, all puffs, fresh-item selection, automatic consumption and reset.
Joint/cigar tip smoke and mouth exhalations were also rendered and inspected
in Auriel with desktop Forward+. The existing pistol/rifle checks pass, with
their pre-existing headless resource-cleanup warnings.

In HAND state, looking down switches from the camera copy to the actual
body-held prop and its left-hand IK/pinch pose. Looking forward keeps the
existing camera presentation. Only one copy is visible at either angle. The
left hand leaves the pistol hand available; the rifle mouth-only rule remains.

On the world model, the wrist reaches the lips before taking the joint or
cigar away. The prop follows the rendered pinch while the hand carries it.
On return, it seats at the lips before the fingers open and the arm lowers.
Both player avatars use this handoff in the mirror and in peer views.


## Joint visual effect

A joint at the mouth builds a local visual effect after holding a draw for
1.2 seconds. Further draws occur every 4 seconds while it remains in the mouth,
including when pinned. Each adds 0.16 intensity, capped at 1.0. Intensity wears
off at 0.0125 per second; holding it in the hand or switching to a cigar stops
new draws and lets the current effect fade. Repeated F taps do not bypass the
4-second spacing. A full effect wears off in about 80 seconds after stopping.

The reusable `joint_intoxication.gd` / `.gdshader` add soft peripheral blur,
gentle waviness, warmer/saturated colors and slight color separation. The center
stays clear and the HUD, menus and damage flash render above it. This is a
cosmetic game effect; movement, health and ballistic aim are unchanged. Cigars
and other players' smoking do not add intensity to the local view. Death,
position reset and round restart clear the effect; it is not saved or carried
through map travel. See `joint_intoxication_smoke.gd` and the extended two-process
`smoking_network_smoke.gd` for stacking, recovery and local-view isolation checks.
