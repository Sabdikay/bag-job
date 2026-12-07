# Dex

Select **Dex** in **Esc → Персонаж (Character)**. The choice is saved locally.
It applies to the existing Bag Job player, including the Safehouse, Test Room,
and Auirel. Switching characters retains the current player's inventory and
rebinds the body hitboxes, hand rig, and smoking props.

The supplied `Dex_Godot.zip` exports one self-contained GLB with 39 clips and
embedded materials. Dex uses low-gloss copies of the original hoodie and skin
materials in first person and on the full model.
The look-down view combines the hoodie and vest, with the original pants and
shoes on the body rig. Mirrors and other players use the full model.

Dex uses Bag Job's regular controls for movement, weapons, carrying, smoking,
and vehicles. Authored locomotion covers directional movement, crouching, and
jumping. Dex uses the shared weapon grip poses fitted to his own wrist and
finger joints. His camera rig keeps the sleeve ends below the frame and fits
the shoulders and elbows to the wrist targets during holds and reloads. The
support wrist can relax while the old magazine is off and the new one is
still at the belt. The hand rigs handle the reload and grenade grips in both
views.
The parked sedan plays Dex's driver-side entry, driving,
and exit motions with the existing wheel grip and clearance checks. The demo
also supplies standalone clips for actions such as phone use, punching,
carjacking, and drive-by aiming. These clips remain in the imported library.

## Verification

- Run `tests/dex_smoke.gd` headless with `--fixed-fps 60` for character
  selection, movement, AR-15 and revolver handling, grenades, and restart.
- Run `tests/weapon_handoff_smoke.gd` and `tests/body_fire_pose_smoke.gd`
  for shared weapon and mirror poses. `tests/auirel_vehicle_smoke.gd` covers
  entry, steering grip, driving, and exit.
- In a packaged co-op session, use two builds with the same lobby protocol.
  Start in Test Room, have the guest select Dex, and confirm the host sees the
  new model while the guest can draw and reload a weapon. Repeat with the host
  selecting Dex and confirm the guest sees the host's character change.
