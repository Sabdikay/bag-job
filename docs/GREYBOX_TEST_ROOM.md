# Greybox test room 01

Open `project.godot` with Godot 4.7.2,
then press **F6** with `scenes/greybox_test_room.tscn` open, or **F5** to run
the configured main scene.

This is a local level, scale and physical-item test. The diamond can be picked
up, carried, dropped and thrown. The safe supports a host-owned two-carrier
movement prototype; depositing, scoring and multiplayer transport remain later
tasks.

A wooden jewelry stand on `Props/NearDisplay`, to the left after Route B,
fills twelve measured slits with random decorative rings on each room creation.
See [Jewelry stand](JEWELRY_STAND.md) for placement, configuration and checks.

The weapon rack is on the start side of the divider between Route A and Route B.
Aim at a weapon and press **E** to equip it. The FN SCAR-H is on the bottom
rifle mount below the AR-15.
The adjacent shotgun rack holds the Remington 870 and has one free mount.
See [Remington 870](remington_870.md) for its controls, tuning and checks.

The eastern display, to the right after Route B, spawns one random decorative
necklace: emerald, diamond, ruby or sapphire. Each room creation draws again
with equal weights. See [Necklace display](NECKLACE_DISPLAY.md) for scale,
placement and checks.

## Layout and scale

- One Godot unit represents one metre.
- Interior: 24 m wide, 20 m deep; walls are 3.6 m tall.
- Start bay is in the south; the showroom and safe are in the north.
- Route A on the west is a 3.0 m wide doorway and a longer clear approach.
- Route B on the east is a 1.4 m wide doorway and a short approach.
- Both doorways are 2.4 m high.
- The carryable safe body is 1.8 m wide, about 1.42 m high and 1.8 m deep.
  Aim at the middle of either side wall to grab it.
- The marked extraction pad is 4 m by 3 m.
- Player capsule: 0.6 m diameter, 1.8 m tall; eye height: 1.6 m.
- The floor grid marks 1 m intervals. Coloured strips are route guides.

All level geometry is saved as ordinary scene nodes with box meshes and
matching box collision shapes. Edit the `Geometry`, `Props` and `Wayfinding`
groups in the scene tree. The room has an open ceiling for inspection.
`OverviewCamera` provides an optional editor preview of the whole layout;
the player camera is active when running the scene.
The player uses the opaque CoolGuy character model. The first-person camera
is positioned inside the character so the imported body, arms and legs are
visible while looking down.

## Character cast

The imported runtime characters are stored under
`assets/characters/`. The playable `TestPlayer` uses the CoolGuy model and
plays its original `Idle`, `Walk`, and `Run` animations. An Officer patrols the
south half of the room, and a Security Guard patrols the north half around the
safe using their original walk animations. Patrol movement is slowed and turns
at collision-layer-1 obstacles instead of passing through them. The patrol
script accepts both the raw `Walk_loop` name and the Godot-facing `Walk` name.
It also repairs stale imported bone-track paths to the NPC's own skeleton.
Officers and security guards in Test Room have no armor, including the two
guards in the eastern combat annex.

The safe contains the carryable diamond and a carryable money bag, with the
diamond positioned above the bag. A separate stand in the security room holds
a carryable banknote stack and a single carryable banknote. All three money
props use the same host-authoritative pickup and drop flow as the diamond.

## Physical diamond

The large diamond uses `scenes/objects/brilliant.tscn` and starts inside
the showroom safe. Take Route A through the wide doorway and head
to the north side of the room. Aim at the safe's front lock and press **E**.
The handwheel turns before the door swings open. Step back if you are in its
path. The side grab zones let players move the safe with the diamond
loose inside.

## AR-15

The rifle shares the pistol controls. Press **1** to draw or cycle the rifles
and **2** to draw or cycle the sidearms after picking them up.
Left click fires, right click aims down sights, **R** changes the magazine,
and **F** toggles semi-automatic and automatic fire. Automatic fire cycles at
800 rounds per minute. The magazine holds 30 rounds.
Carrying the diamond or safe stows the equipped weapon until it is released.

The AR-15 starts with its iron sights and 30-round magazine. Press **T** with either rifle drawn
to choose optics, a foregrip, a muzzle attachment, or a 40-round magazine. Each
rifle keeps its selection when you switch. The HK416 also has a laser on its
side rail.

The full-body stance and 1.2-second walk come from the adjusted Blender rig.
The first-person hands use the same grip points and follow the recoil pivot.
The rifle kicks back and lifts its sights. Rapid shots climb and sweep sideways
in the same repeatable pattern from the hip and down sights. The weapon model
visually kicks more from the hip.
The pattern settles back to the starting point after a short pause.
The flash, light, tracer, casing and impact play locally on host shots.
The AR-15 plays `assets/audio/ar15/ar15_shot.wav` and uses the pistol clips for
reload and cocking sounds.

In packaged LAN builds, host a session on one PC and join on the other.
Have each peer take a weapon off the rack with **E**. Check the empty mounts and
armed walk from the other PC. Check that the departing player's weapon returns
to its mount, and that restarting restores all five weapons.
Equip different modules on each rifle with **T**, then cycle them with **1**.
Check that the other PC sees the selected attachments for each rifle.
Fire on the host to check the muzzle flash and damage. Guest firing is outside
the current weapon prototype.

The offline pickup, grips, shot, cover, reload and return path can be checked
with `godot --headless --path . --fixed-fps 60 --script res://tests/ar15_smoke.gd`.

For the packaged two-player wall-pose check, host a room and join it from a
second instance of the same build. Equip the rifle and pistol, then take turns
approaching a wall from the hip and while aiming. The holder should still see
the gun and both grips. The observer should see both hands draw the weapon
across the chest and the elbows fold alongside the ribs. Step back to verify
that both views return to the ready pose.

## Offline pistol

Aim at the pistol on the weapon rack and press **E** to equip it.
Small mouse movements aim the barrel on screen. Keep moving
the mouse past the edge of that range to turn the camera. Hold **right click**
to line up the iron sights with a slight zoom, then release to return to free
aim. **Left click** fires along the barrel and **R** reloads. On the Glock,
**F** toggles between **SEMI** and **BURST**. Use **Shift+F** if F is assigned
to smoking. A burst fires up to three rounds about 120 ms apart.

To check free aim, face a wall, move the barrel off-center and fire. Confirm
the impact follows the barrel. Keep moving the mouse in the same direction
until the camera turns. Hold and release **right click** to check both aiming
transitions.

The wrapper scales the model to approximately 0.72 m wide and 0.30 m high.
It is a 0.75 kg `RigidBody3D` with a 17-point convex collision matching the
model, friction, bounce and continuous collision detection. It uses the
pale-blue materials from the updated GLB. Its origin is at the model centre.

Aim at the diamond within 3 m and press **E** to carry it in front of the
camera. **E** again drops it; **left click** throws it in the look direction.
It remains a physical body while carried, so walls and displays can block it.
If an obstruction separates it more than 2.5 m from the hold target, it drops.
Only one item can be held at a time; an occupied item rejects a second carrier.

**R** releases the diamond at its current location before resetting the player.
**Esc** releases the mouse; the first click recaptures it without throwing.
A diamond that falls below y = -5 m returns inside the safe, even after the
safe has moved.

For a packaged multiplayer check, launch the same build on both machines
and join the host. Have the guest open the safe and confirm both players
see the handwheel, door and diamond in the same positions. Have the guest
pick up and drop the diamond, then confirm both players see it land.

Acceptance criteria:

- F5 loads the diamond in the existing greybox room without missing resources.
- The updated pale-blue diamond displays under the Compatibility renderer.
- E picks up a visible diamond within 3 m; walls and distance reject pickup.
- Holding E does not repeatedly toggle pickup/drop.
- The carried diamond stays in front of the camera and collides with walls.
- Dropping or throwing restores gravity; the diamond lands and can be picked up again.
- R and lost-item recovery cannot leave the diamond permanently attached or lost.
- Interaction prompts appear only for supported actions.
- Both routes and the player reset still pass the greybox smoke check.

## Controls

| Input | Action |
| --- | --- |
| W / A / S / D | Walk |
| Mouse | Look, or aim the barrel and turn the camera while armed |
| Shift | Sprint |
| C | Crouch; release to stand when there is enough headroom |
| Space | Jump |
| R | Reload while armed, or drop a held diamond and return to the start |
| E | Interact with the aimed-at object or drop the held diamond |
| Esc | Release the mouse |
| Left click | Fire while armed, throw a held diamond, or capture the released mouse |
| Right click (hold) | Aim down the pistol sights |

Movement keys use physical key positions, so the same positions work with
Russian and English keyboard layouts. The local camera shows a pickup prompt
only for a reachable diamond, then drop/throw controls while carrying it.
The static safe and walls have no interaction prompt. Remote player instances
do not capture input or activate a camera.

## Manual walkthrough

1. Run the scene. Confirm that the player starts on the floor inside the
   extraction pad, with the two route signs ahead.
2. Follow the amber Route A through the 3 m doorway to the safe.
3. Return through the blue Route B. Confirm that the player fits through
   the 1.4 m doorway and cannot walk through its sides or lintel.
4. Walk against the perimeter walls, divider, display plinths and safe.
   Confirm that they block movement and that the floor has no holes.
5. Check the size of the safe and its handles from eye level.
6. With one approved player actor, interact with a handle. Verify both hands
   reach and grip that handle while pulling the safe alone.
7. With two approved player actors, interact with opposite handles. Verify the
   safe moves at its normal capped speed, keeps its orientation, and stops
   against blocked routes rather than passing through.
8. Release one carrier and verify the remaining player can continue moving the
   safe slowly, separate, and the released player recovers normal movement
   speed.
9. Walk a carrier more than 1.6 m from their handle. Verify only that handle
   releases, the player receives a release message, and the slowdown ends.
10. Push the safe into the Police Officer and Security Guard. Verify their
   solid bodies block the safe instead of allowing it to pass through.
11. Remove or disconnect one carrier and verify the host releases the safe
   state without leaving the other player speed-limited.
12. Press R, then Esc and left click. Confirm reset and mouse capture work.
13. Open the safe and pick up the diamond from inside. Walk, turn, jump and
    try carrying it against a wall to check that it remains physical.
14. Press E to drop it over clear floor. Pick it up from the floor and throw it
    with left click. Check falling, tumbling, bounce and floor/wall collisions.
15. Carry it and press R to leave it at the release location. Try Esc followed
    by left click to recapture the mouse. The next throw click releases it.

## Automated checks

Using your Godot executable in place of `godot` if it is not in PATH (see [setup/godot.md](setup/godot.md#putting-godot-on-path)):

```powershell
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/greybox_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/brilliant_interaction_smoke.gd
# A graphical run also exercises capture-dependent E/LMB input dispatch:
godot --path . --fixed-fps 60 --script res://tests/brilliant_interaction_smoke.gd
```

The smoke check loads the main scene, lets the player settle, checks input
bindings, checks both doorway clearances and lintels, verifies representative
solid obstacles, and checks that resetting restores the start transform.
The diamond check exercises valid/rejected pickup, an occupied carry slot,
follow motion, drop/throw trajectories, real floor/wall collisions, repeat
pickup, reset, recovery and authority rejection. Headless mouse capture is
unavailable, so input dispatch is additionally checked in the graphical run.
