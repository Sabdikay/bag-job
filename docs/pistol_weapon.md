# Pistol prototype

Look at the pistol stand near the jewelry display and press **E** to equip
the pistol. Small mouse movements aim the barrel while the camera stays still
within roughly 1.25 degrees horizontally and 0.85 degrees vertically.
As the barrel moves farther from center, the camera follows it faster. A sharp
flick can send the muzzle to either side of the frame while the camera picks
up speed behind it. Wide hip turns ease around the gripping hand to restrain
the visible yaw and keep the rifle stock clear of the camera.
The barrel eases back toward center as the camera finishes
the turn. A short flick turns the barrel around the right-hand grip, then the
grip eases toward the new aim. The AR-15 settles more slowly than the pistol.
With the right mouse button held, the barrel and sights trail quick camera
turns and ease back to center when the mouse stops. The interaction crosshair
is hidden while the pistol is drawn.

The first-person view uses CoolGuy's hands and sleeves. The finger pose and
wrist targets come from the Blender grip and use the model's original scale.
The right hand grips the pistol and the left supports it through free aim,
aiming down sights and recoil. During the supplied reload animation both hands
follow the frame while the magazine animates. Carrying the diamond or safe
stows the pistol and frees both hands. The pistol returns when the carry ends.

The full body plays the Blender `Walk_pistol` cycle while armed. The pistol
uses the authored right-hand attachment on the full body. That model casts the
local shadow and is visible to other players. The camera weapon supplies the
first-person view, with shadows coming from the hand-mounted weapon.
Free aim and camera pitch turn both arms together over the full-body pose.
The hand-mounted pistol and its shadow follow the resulting aim direction.
The full-body arms stop short of vertical to keep the grip clear of the model.

The host shares the drawn state, movement animation, aim and stand availability.
A guest who picks up the pistol sees the first-person grip and can aim. The
stand gets its pistol back if the holder leaves the session.

- **Left mouse** — fire one shot in semi or one three-round burst in burst mode
- **Right mouse** — hold to line up the iron sights with a slight zoom, then
  release to return to free aim
- **R** — reload with the pistol drawn, otherwise reset
- **F** — toggle between **SEMI** and **BURST** with the pistol drawn

The host's pistol uses the supplied `Idle`, `Shoot`, `ShootRapid`, `Reload`,
and `DryFire` clips, muzzle flash and shell ejection. Firing performs
a local host-authoritative raycast against the existing character damage
hitboxes and displays the hit body part. Guest firing, ammo and damage
replication are separate work.

Audio uses the supplied clips in [assets/audio/pistol](../assets/audio/pistol):
the shot plays on firing, reload starts with the cocking sound and follows with
the loading sound, and switching fire modes plays the cocking sound.
One trigger pull fires a burst even if the player releases the button during
it. The first round fires on the next physics tick, the next two are spaced
50 ms apart, and the next burst can start 500 ms after the first round. Each
round applies recoil, raising the next impact. With fewer than three rounds
in the magazine, the burst fires the remaining rounds. The timing comes from
an archived [CS:GO game data export](https://gist.github.com/rmkane/5f0cf10606cf0099bde0).
Each shot also shows a short visible tracer and leaves a dark impact mark on
non-character collision surfaces. The pistol's slide animation cues one
world-space casing, and the rifle ejects a casing on each shot. Impact marks
are capped at 24 and casings are capped at 8 active objects and removed after
12 seconds.

Character targets have 100 health: torso and leg hits deal 20 damage, while a
headshot deals 100 damage. A defeated character's hitboxes and movement
collision are disabled and its body performs a controlled fall to the ground.

## Weapon motion

`WeaponMotionController` runs on the `Recoil` node in `pistol_weapon.tscn` and
`ar15_weapon.tscn`. Separate springs handle mouse sway, acceleration, stride
and recoil. The hands follow the grip markers through those offsets. At rest,
ADS centers the sight marker. A shot kicks the model and grips back and up
with a little yaw and roll. A gentler camera spring tilts the view. Each shot
adds velocity to both springs, so both build on any motion left from the
previous shot. The camera keeps its regular ADS zoom.

Hits and cover checks use the weapon root relative to the current camera.
The AR-15's existing burst pattern also affects the shot direction. The model
kick moves the sight relative to that line for a moment. Tracers start at the
visible muzzle.

The `Recoil` node exposes these settings in the Inspector.

| Setting | Effect |
| --- | --- |
| `weapon_mass` | Higher mass resists the same recoil impulse and increases the weight transfer from acceleration. Defaults are 1 for the pistol and 3 for the AR-15. |
| `position_spring_stiffness`, `rotation_spring_stiffness` | Higher stiffness brings translation or rotation back sooner. |
| `position_spring_damping`, `rotation_spring_damping` | Higher damping reduces rebound. The controller scales the coefficients with the square root of mass to retain the damping ratio. |
| `sway_amount`, `sway_response` | Scale camera lag and set how quickly sway reacts and settles. |
| `sway_position_limit`, `sway_angle_limit` | Set the soft limits for mouse sway in meters and degrees. |
| `inertia_position_limits`, `backward_inertia_limit` | Limit camera-space handling offsets along each axis. The toward-camera limit leaves the shot impulse its own travel. |
| `inertia_angle_limits`, `hip_visual_yaw_limit` | Limit added pitch, yaw and roll independently, then restrain the visible yaw of wide hip turns. |
| `stock_clearance`, `stock_rear_point`, `stock_half_width` | Set the preferred depth and measured back edge of the rifle stock for wide turns. |
| `movement_inertia` | Scales the response to measured acceleration and braking. |
| `bob_amplitude`, `bob_frequency`, `bob_response` | Set stride amplitude, steps per meter and the response of the stride spring. |
| `recoil_strength`, `hip_recoil_multiplier` | Recoil strength scales both impulses. The hip multiplier scales the weapon model's kick. |
| `recoil_impulse`, `recoil_lift_impulse` | Set backward and upward weapon kick in meters per second per unit of weapon mass. |
| `recoil_pitch_impulse`, `recoil_yaw_randomness`, `recoil_roll_impulse` | Set upward pitch and the maximum yaw and roll impulse in degrees per second per unit of weapon mass. |
| `recoil_stiffness`, `recoil_damping`, `recoil_recovery_speed` | Set the weapon's return force, rebound and overall recovery rate. |
| `camera_kick`, `camera_yaw_randomness` | Set the camera pitch and maximum random yaw impulse in degrees per second. |
| `camera_recoil_stiffness`, `camera_recoil_damping`, `camera_recoil_recovery_speed` | Tune how the camera settles separately from the gun. |

### ADS check in the greybox

1. Run `scenes/greybox_test_room.tscn` with **F6**. Press **E** at the pistol
   stand by the jewelry display or at the rifle plinth just past Route A.
2. Face a wall and hold **right click** until the sights center. Tap **left
   click** and watch the front sight and the scene behind it. The weapon should
   rise and move toward you, the scenery should shift less, and the sight
   should settle back to center. Check that the casing clears to the right.
3. With the pistol drawn, press **F** until the prompt shows **BURST**. Tap
   **left click** and check for three closely spaced kicks and wall marks.
   Hold the button for the next burst and confirm it stops after three rounds.
   Compare aimed and hip fire.

## Asset provenance

Runtime files were copied from the user-provided
`Cartoon_Pistol_Godot.zip` package on 2026-11-05. The package README identifies
the asset as a generic cartoon pistol and includes its Godot integration,
controller, animations, effects, and API documentation. The original package
was not committed; the copied runtime files are under
`assets/weapons/cartoon_pistol/`.

The three pistol sound clips were copied from the user-provided files on
2026-11-06 and renamed into the `assets/audio/pistol/` folder. The cocking and
loading WAV files were normalized to 16-bit PCM because the original 24-bit
files stalled Godot's audio import on the development machine. Confirm
redistribution rights before external release.

## LAN playtest

1. Run the same build on both PCs. Start the host with `-- --host 7777` and
   start the guest with `-- --join <host LAN address>:7777`.
2. Pick up the pistol on the host and walk. On the guest, check that the host
   holds the pistol with both hands and the stand is empty. Move the mouse
   within the free-aim zone and look up and down. Check that the arms follow
   the pistol from the guest's view.
3. Start a fresh session and pick up the pistol as the guest. Check the grip in
   first person and the walk on the host. Look down in the showroom to check
   the armed body shadow.
4. Disconnect the guest while armed. Check that the host can pick up the pistol
   from the stand again.
