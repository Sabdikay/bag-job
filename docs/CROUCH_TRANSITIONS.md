# Player crouch presentation

The movement capsule still changes immediately under host authority, with the
existing standing-clearance check. This correction changes presentation, not
input bindings, movement speed or the replication contract.

Camera and body now use one 0.2-second phase with smoothstep easing in both
directions. Previously the camera moved at 8 metres/second, while the pelvis
used an independent 8-per-second weight: camera movement ended twice as fast.
That created a relative hand jump during gestures. Both reset paths clear the
new phase as well as the visual weight.

First-person pistol/AR-15 presentation now runs after camera height is final.
Their world-space wrist IK targets previously used the previous camera pose,
then the camera moved afterwards. Do not move the camera after caching those
targets, or compensate by adding a second independent smoothing layer to each
weapon: that would recreate lag between the weapon and the hands.

Verification on the isolated Godot 4.4.1 Catalina fallback:

- `crouch_hands_transition_smoke.gd`: repeated gesture, pistol and rifle
  transitions at 30/60/144 simulated FPS, matched camera/body phases,
  same-frame wrist targets and reset. The old code reproduces up to 0.267 m
  wrist target lag; the corrected code measures zero in the same check.
- `crouch_smoke.gd`: capsule, clearance, movement and reset.
- `crouch_pose_regression.gd`: repeated moving/turning leg poses.
- `crouch_fire_smoke.gd` and `weapon_motion_smoke.gd`: firing and weapon motion.

The transition test also supports graphical snapshots in /tmp. The fallback
may emit the existing PagedAllocator cleanup diagnostic after assertions pass.
Godot 4.7.2 and two-machine multiplayer visual acceptance remain unverified.
