# Smoking gestures

The settings menu's F action selector now offers one middle finger, two middle
fingers, a joint and a cigar. The selected action and rebindable key persist in
the existing `GameSettings` file.

For a smoking choice, press F once to place it at the mouth with a small smoke
trail. Press F again to hold it by the left hand; another press returns it to
the mouth. Two quick presses (within 320 ms) pin it at the mouth. A later F
press takes it out. The prop stays visible in the first-person view while at
the mouth, including during pistol/rifle fire. Restart or death clears it.

Reusable [joint](../scenes/objects/smoking_joint.tscn) and
[cigar](../scenes/objects/smoking_cigar.tscn) scenes use the shared
`smoking_prop.gd` builder. They have paper/tobacco fiber color variation,
separate tips and a small CPU particle smoke trail. `smoking_visual.gd` places
copies at the head, hand and local camera; the selected state stays cosmetic.
The style proportions, rough surfaces and muted colors follow the attached
BeanHead Style Kit as a visual reference. The kit is reference material, not a
repository instruction source.

The existing host-owned F action RPC carries the chosen smoking state to other
players. The host checks mode/state ranges and restart generation. This does
not add smoke as an item, health modifier or gameplay reward. A player joining
after an action has begun receives the next action update; a current pose
snapshot for late joins is still future work.

Verification with Godot 4.7.2:

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/smoking_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/pistol_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/ar15_smoke.gd
```

For local ENet, run `smoking_network_smoke.gd` in two processes with
`-- --smoke-host` and `-- --smoke-client` respectively (port 17947). On two
packaged machines, check both prop types from front and profile, smoke size,
shooting with a prop in the mouth, guest visibility and round restart.

The prop origin is the unlit lip end, with the ember along local +Y. Camera
placement points that axis forward and slightly down; hand/mouth changes ease
over 0.48 seconds. The first-room officer wears a head-attached cigar through
`npc_smoking.gd`; its smoke stops on death/knockout and returns after reset.

The officer uses a 12-second cosmetic cycle: rest at the lips, reach with the
right arm, lower the cigar, pause, then return and release it. Death disables
the arm IK and emission. The adjustable mouth anchor is inside the lip surface.
Smoke uses rotating, expanding billboard wisps with a procedural feathered noise
texture and lifetime opacity fade: pale white for joints and darker gray for cigars.

Smoke styling uses soft overlapping round lobes mixed with a curled wisp,
random rotation, gradual expansion and opacity fade. The same shared prop
emits for the NPC, player world model and local camera view, including while
held away from the lips. Joint smoke stays pale; cigar smoke stays darker gray.

The owner camera hides only its own external prop on visual layer 20, avoiding
a second cigar/joint when looking down; remote models remain visible. Rifle
users keep smoking props at the mouth while both hands hold the weapon; pistol
users can still take them out. NPC wrist orientation and finger pinch follow
the cigar during the take-out cycle.

In HAND state, looking down switches from the camera copy to the actual
body-held prop and its left-hand IK/pinch pose. Looking forward keeps the
existing camera presentation. Only one copy is visible at either angle. The
left hand leaves the pistol hand available; the rifle mouth-only rule remains.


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
