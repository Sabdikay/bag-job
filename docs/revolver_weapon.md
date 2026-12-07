# Cartoon revolver

Find the revolver at the bottom of the sidearm section on Test Room's weapon
wall or on the stand west of the front entrance in Auirel.
Press **E** to collect it, **2** to draw or swap to it, and **3**
to holster it. The mouse wheel includes it when owned. Hold the right mouse
button to aim, click the left one to fire, press **F** to cock the hammer, and
press **R** to reload. The quick bar shows the loaded round count.

The supplied `Idle`, `Shoot`, `DryFire`, `Cock`, and `Reload` clips play on the
original rig. A trigger pull advances one chamber. A cocked shot uses the
already selected chamber. Each shot replaces the live cartridge with a dark,
empty case. During a partial reload, the remaining live rounds stay visible
until the ejector releases them. Intact cartridges and spent cases fall
separately and stay on the floor for up to eight seconds. Test Room restart
clears them. The spare ammunition moves with the speedloader and transfers to
the cylinder as it seats. The left hand
follows the cylinder, ejector, and speedloader through the reload. The support
wrist takes an outward path as the cylinder opens and closes, and follows the
back of the speedloader as it seats and withdraws. First-person and full-body
poses use the same fitted path.
The held model is 25% larger than the display model. Both views use the same
seated firing grip and fitted support fingers. The first-person aiming pose
aligns the front blade with the rear notch.
Reload completes when the cylinder closes. Holstering interrupts the active
clip and keeps the current load. Travel preserves the live and spent chambers
and the cylinder's position. Test Room restart returns the revolver to its wall mount.

The six-shot .357 Magnum, 6-inch barrel and double-action/single-action design
are inspired by the [Smith & Wesson Model 686](https://www.smith-wesson.com/product/l-frame-164224).
In the game, the revolver weighs 1.25 kg, uses fixed hardware and has a
2.8-second speedloader reload.

In-game balance gives the revolver 44 HP per close hit to an unarmored torso.
Damage starts falling at 12 m and reaches 31.68 HP at 50 m. Covered hits use
the shared armor rules with 50 penetration and 12 durability wear at close range.
Each shot kicks the weapon up and adds up to 3.2 degrees of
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

For a packaged co-op check, use lobby protocol v25 on both peers. Have the host
take the revolver from the wall, fire once, and reload next to the guest. Both
players should see one spent case and five intact rounds on the floor. Restart
the room and check that the revolver returns to the wall and the floor clears
on both screens.
