# Cartoon revolver

Find the revolver on the stand beside the pistol in Test Room or west of the
front entrance in Auirel. Press **E** to collect it, **4** to draw it, and **0**
to holster it. The mouse wheel includes it when owned. Hold the right mouse
button to aim, click the left one to fire, press **F** to cock the hammer, and
press **R** to reload. The quick bar shows the loaded round count.

The supplied `Idle`, `Shoot`, `DryFire`, `Cock`, and `Reload` clips play on the
original rig. A trigger pull advances one chamber. A cocked shot uses the
already selected chamber. Spent cases remain for the authored ejection during
reload. The left hand follows the cylinder, ejector, and speedloader targets.
The held model is 25% larger than the display model. The two views share the
same fitted wrist points so the trigger hand stays on the grip as it rotates
and the support hand stays within reach during reload.
Reload completes when the cylinder closes. Holstering interrupts the active
clip and keeps the current load. Travel also preserves each loaded chamber
and the cylinder's position. Test Room restart returns the revolver to its stand.

`RevolverWeapon` uses the shared hit detection, glass, aiming, and pickup paths.
Both torso hitboxes take 35 HP per hit, enough to defeat a 100 HP NPC in
three torso hits. Each shot kicks the weapon and adds up to 3.2 degrees of
upward aim offset. That offset lingers between fast shots and settles after a
pause. The host owns inventory and chamber changes. Guests receive the
equipped view, loaded chambers, and presentation poses. Guest fire input
remains outside the current co-op weapon prototype.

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
