# Beretta 92FS

Look at the Beretta 92FS on the weapon rack and press **E** to equip it.
It holds 15 rounds of 9×19 mm ammunition.
Small mouse movements aim the barrel while the camera stays still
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
aiming down sights and recoil. During reload, the right hand follows the frame
and the left follows the magazine. An empty reload adds a slide cycle after
insertion. Carrying the diamond or safe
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

- **Left mouse** — fire one pistol shot per press
- **Right mouse** — hold to line up the equipped sight with a slight zoom, then
  release to return to free aim
- **T** — open the weapon modules menu
- **R** — reload with the pistol drawn, otherwise reset
- **F** — switch fire mode on a rifle or the Glock

### Glock burst mode

The Glock starts in **SEMI**. Press **F** to switch between **SEMI** and
**BURST**. If F is assigned to smoking, use **Shift+F**. A burst fires up to
three rounds per press, about 120 ms apart, with cumulative recoil. The mode
is retained when switching weapons or travelling between levels.
The optional suppressor follows the animated barrel during reloads in first
and third person.

### Beretta reflex sight

With the Beretta drawn, press **T** and choose **Прицел → Коллиматор**.
Choose **Механический** in the same menu to return to the original iron sights.
The choice is kept when changing weapons or travelling between Test Room and
Auirel. In co-op the host validates the choice and shares it with both views.

The reflex has its own housing, glass and adapter mesh. The adapter rides on
the animated slide in both views. The first-person ADS pose uses the sight's
position with the slide at rest. The shader draws the dot only through the
glass along the same direction as the game's first-person hit ray. The
existing recoil springs and muzzle-cover checks still apply.

### Beretta suppressor

With the Beretta drawn, press **T** and choose **Дульная насадка → Глушитель**.
The suppressor works with either sight. It uses the filtered shot audio bus,
removes the muzzle flash, and cuts the distance at which NPCs hear the shot
by 60%. Tracers and the wall checks use the attachment's tip. Choose
**Штатная** to restore the original muzzle behavior. The attachment is saved
with the weapon and synchronized in co-op.

### Beretta flashlight and laser

With the Beretta drawn, press **T** and choose **Подствольный модуль**.
**Фонарь** casts a white spotlight with shadows. **Лазер** projects a green
beam and a spot where it meets a surface. The effects follow the pistol and
stay on while the corresponding module is installed and the pistol is drawn.
The slot accepts one module at a time. **Без модуля** clears the slot. Either
module can be used with the suppressor and with either sight.

The host's pistol uses authored `Idle`, `Shoot`, `Reload`,
`ReloadEmpty` and `DryFire` clips, muzzle flash and shell ejection. Firing performs
a local host-authoritative raycast against the existing character damage
hitboxes and displays the hit body part. Guest firing, ammo and damage
replication are separate work.

Audio uses the supplied clips in [assets/audio/pistol](../assets/audio/pistol):
the shot plays on firing, reload starts with the cocking sound and follows with
the loading sound.
Each shot also shows a short visible tracer and leaves a dark impact mark on
non-character collision surfaces. The pistol's slide animation cues one
world-space casing, and the rifle ejects a casing on each shot. Impact marks
are capped at 24 and casings are capped at 8 active objects and removed after
12 seconds.

Standard NPCs have 100 HP. Firearm hits deal 40 HP to exposed torso, 22 to
arms, 26 to legs and 200 to the head. The combat guards' visible vests absorb
damage according to the firing profile and remaining durability. Fatal hits
activate the existing ragdoll. [Colt, armor and balance settings](weapon_armor.md)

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
| `recoil_position_limits`, `recoil_angle_limits_degrees` | Set the soft limits for weapon travel and rotation during recoil. |
| `recoil_stiffness`, `recoil_damping`, `recoil_recovery_speed` | Set the weapon's return force, rebound and overall recovery rate. |
| `camera_kick`, `camera_yaw_randomness` | Set the camera pitch and maximum random yaw impulse in degrees per second. |
| `camera_recoil_stiffness`, `camera_recoil_damping`, `camera_recoil_recovery_speed` | Tune how the camera settles separately from the gun. |

### ADS check in the greybox

1. Run `scenes/greybox_test_room.tscn` with **F6**. Take a pistol or rifle with
   **E** from the rack on the divider between Route A and Route B.
2. Face a wall and hold **right click** until the sights center. Tap **left
   click** and watch the front sight and the scene behind it. The weapon should
   rise and move toward you, the scenery should shift less, and the sight
   should settle back to center. Check that the casing clears to the right.
3. With a rifle drawn, press **F** for automatic fire. Hold **left click** for a short burst, then
   release and keep the mouse still. Repeat while releasing and re-entering ADS
   during the burst. Compare with a burst from the hip.

## Beretta 92FS and Colt M1911

Beretta uses the full-size 9×19 mm, 15-round configuration. Colt uses the
.45 ACP Government configuration with a 7-round magazine. [Beretta technical data](https://dam.beretta.com/content/dam/beretta/manuals/pistols/92-series/new/Serie%2090%20004%20ING%20A4.pdf) · [Colt specifications](https://www.colt.com/wp-content/uploads/2023/02/governmentmodelmkivseries70modelo.pdf)

Beretta has the lighter first-person recoil. Its reload clip plays for 1.05 s
with rounds remaining or 1.29 s empty. Colt kicks farther up and back, and
uses a 1.22 s reload clip in both cases. Completion is sampled on game frames.

With the Colt drawn, press **T** to choose its suppressor, underbarrel
flashlight or laser, and magazine. The suppressor uses the same shot effects
as Beretta's. The underbarrel slot takes one module at a time. Colt always
aims through its iron sights. Its extended magazine holds 10 rounds and uses
the existing reload animation. Press **R** after fitting it to fill the
additional capacity. Returning to the stock magazine caps the loaded count
at 7. The Beretta keeps its standard 15-round magazine.

## Desert Eagle

Desert Eagle uses a dedicated standing pose from `Desert_Eagle_free_pose.blend`.
Walking keeps the authored grip with the shared gait. The first-person view
uses the same finger pose and wrist targets relative to the Desert Eagle model.
Press **T** to inspect the Desert Eagle and **T** or **Esc** to close the view.
The Desert Eagle has no attachment slots.
Its first-person recoil drives both wrists sharply upward and back, with a
smaller camera kick and stronger weapon movement from the hip than in ADS.

## Asset provenance

The Beretta game mesh was built from the reference photo with
`assets/weapons/beretta_92fs/build_model.py` and exported to GLB. The pickup,
first-person view and body attachment share this model. The sidearms still use
the animation-timed action controller adapted from the user-provided
`Cartoon_Pistol_Godot.zip` package.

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
5. With both builds connected, have the guest take the Beretta, press **T**,
   and install the reflex and suppressor. Check that the guest sees the dot
   while aiming and the host sees both attachments. Have the guest remove the
   suppressor first and check that the reflex stays equipped, then switch
   back to the iron sights.
6. Have the guest equip the laser and point it at a wall. Check that the
   guest and host each see one beam ending at the surface. Switch to the
   flashlight and check that the beam disappears and the light follows the pistol.
7. Switch to the Colt, fit its extended magazine and flashlight, then switch
   back to the Beretta. Check that each sidearm keeps its own modules and
   that the Colt shows its extended magazine in both views when drawn again.
