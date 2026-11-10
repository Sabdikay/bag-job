# Pistol prototype

Look at the pistol stand near the jewelry display and press **E** to equip
the pistol. Small mouse movements aim the barrel while the camera stays still
within roughly 1.25 degrees horizontally and 0.85 degrees vertically.
As the barrel moves farther from center, the camera follows it faster. A sharp
flick can send the muzzle to either side of the frame while the camera picks
up speed behind it. The barrel eases back toward center as the camera finishes
the turn. A short flick turns the barrel around the right-hand grip, then the
grip eases toward the new aim. The AR-15 settles more slowly than the pistol.
With the right mouse button held, the barrel and sights trail quick camera
turns and ease back to center when the mouse stops. Shots follow the direction
of the muzzle in both aiming modes. The interaction crosshair is hidden while
the pistol is drawn.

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

- **Left mouse** — fire, or hold for automatic fire after toggling the mode
- **Right mouse** — hold to line up the iron sights with a slight zoom, then
  release to return to free aim
- **R** — reload with the pistol drawn, otherwise reset
- **F** — toggle semi-automatic/automatic mode with the pistol drawn

The host's pistol uses the supplied `Idle`, `Shoot`, `ShootRapid`, `Reload`,
and `DryFire` clips, muzzle flash, recoil, and shell ejection. Firing performs
a local host-authoritative raycast against the existing character damage
hitboxes and displays the hit body part. Guest firing, ammo and damage
replication are separate work.

Audio uses the supplied clips in [assets/audio/pistol](../assets/audio/pistol):
the shot plays on firing, reload starts with the cocking sound and follows with
the loading sound, and changing semi/automatic mode plays the cocking sound.
Each shot also shows a short visible tracer, leaves a dark impact mark on
non-character collision surfaces, and spawns the supplied animation's ejected
shell casing as a falling brass physics object. Impact marks are capped at 24
and casings are capped at 8 active objects and removed after 12 seconds.

Character targets have 100 health: torso and leg hits deal 20 damage, while a
headshot deals 100 damage. A defeated character's hitboxes and movement
collision are disabled and its body performs a controlled fall to the ground.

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
