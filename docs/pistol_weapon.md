# Offline pistol prototype

The showroom now contains a small pistol stand near the jewelry display. The
local player can look at it, press **E** to take the pistol, and the weapon is
reparented to the first-person camera mount so it appears in the player's
hands. It is enlarged for first-person readability, and its documented `-Z`
muzzle axis follows the camera aim. The player can then use the provided pistol
animations and effects:

- **Left mouse** — fire; hold for automatic fire after toggling the mode
- **R** — reload while armed, reset while unarmed
- **F** — toggle semi-automatic/automatic mode

The pistol uses the supplied `Idle`, `Shoot`, `ShootRapid`, `Reload`, and
`DryFire` clips, muzzle flash, recoil, and shell ejection. Firing performs a
local host-authoritative raycast against the existing character damage
hitboxes and displays the hit body part. This prototype does not add health,
death, or multiplayer weapon replication.

Audio uses the supplied clips in [assets/audio/pistol](../assets/audio/pistol):
the shot plays on firing, reload starts with the cocking sound and follows with
the loading sound, and changing semi/automatic mode plays the cocking sound.
Each shot also shows a short visible tracer, leaves a dark impact mark on
non-character collision surfaces, and spawns the supplied animation's ejected
shell casing as a falling brass physics object. Impact marks are capped at 24
and casings are capped at 8 active objects and removed after 12 seconds.

Character targets have 100 health: torso and leg hits deal 20 damage, while a
headshot deals 100 damage. A defeated character's hitboxes and movement
collision are disabled and its body plays the available death animation before
falling to the ground.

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

## Verification boundary

The pistol is intentionally offline-only. Two-machine shooting, replicated
ammo, and replicated hit results remain outside this slice and require an
approved host-authoritative weapon task.
