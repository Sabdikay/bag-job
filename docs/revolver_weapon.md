# Cartoon revolver

Find the revolver on the stand beside the pistol in Test Room or west of the
front entrance in Auirel. Press **E** to collect it, **2** to draw or swap to it, and **3**
to holster it. The mouse wheel includes it when owned. Hold the right mouse
button to aim, click the left one to fire, press **F** to cock the hammer, and
press **R** to reload. The quick bar shows the loaded round count.

The supplied `Idle`, `Shoot`, `DryFire`, `Cock`, and `Reload` clips play on the
original rig. A trigger pull advances one chamber. A cocked shot uses the
already selected chamber. Each shot replaces the live cartridge with a dark,
empty case. During a partial reload, unused rounds clear as the ejector moves,
and only spent cases fall and bounce on the floor. They stay for up to eight
seconds, and Test Room restart clears them. The left hand
follows the cylinder, ejector, and speedloader through the reload. The support
wrist takes an outward path as the cylinder opens and closes, and follows the
back of the speedloader as it seats and withdraws. First-person and full-body
poses use the same fitted path.
The held model is 25% larger than the display model. Both views use the same
seated firing grip and fitted support fingers. The first-person aiming pose
aligns the front blade with the rear notch.
Reload completes when the cylinder closes. Holstering interrupts the active
clip and keeps the current load. Travel preserves the live and spent chambers
and the cylinder's position. Test Room restart returns the revolver to its stand.

`RevolverWeapon` uses the shared hit detection, glass, aiming, and pickup paths.
Both torso hitboxes take 35 HP per hit, enough to defeat a 100 HP NPC in
three torso hits. Each shot kicks the weapon up and adds up to 3.2 degrees of
upward aim offset. Rapid shots build climb, while the camera gives a small
sideways nudge. The sights settle after a pause. The host owns inventory and
chamber changes. Guests receive the equipped view, chamber state, and world
ejection. Guest fire input remains outside the current co-op weapon prototype.

Each live shot releases a small gray puff at the muzzle. The smoke drifts up
and fades in about half a second.

The GLB and asset reference came from `Cartoon_Revolver_Godot.zip`. The GLB was
copied unchanged. Godot imports it at 60 FPS with embedded textures. The
package's demo scene and rebuild scripts are asset references.

The cues under `assets/audio/revolver/` come from user-supplied MP3s and play
through the SFX bus. The shot uses the original MP3 and starts at its report
to sync with firing. The reload recording is timed to the latch, ejection,
seating, and close, with a separate cylinder cue at the lock turn.
The cocking recording also supplies the shorter dry-fire click.

| Recording | In-game cues |
| --- | --- |
| `scottishperson-sound-effects-single-gun-shot-247124.mp3` | Shot |
| `freesound_community-clean-revolver-reload-6889.mp3` | Reload |
| `freesound_community-revolver-cocking-104722.mp3` | Cock, dry fire |
| `freesound_community-revolver-spin-96947.mp3` | Cylinder turn |

Run `tests/revolver_smoke.gd` and `tests/npc_view_shot_smoke.gd` with Godot 4.7.2
at a fixed 60 FPS. Run `tests/quick_bar_network_smoke.gd` with a local host and
guest as described in [Quick bar](QUICK_BAR.md).

For a packaged co-op check, use the same build on both peers. Have the host
fire and reload next to the guest. Both players should see the ejected cases
on the floor. Restart the room while the cases are still present and check
that they clear on both screens.
