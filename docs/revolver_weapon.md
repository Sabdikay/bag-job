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

`RevolverWeapon` uses the shared weapon damage, glass, aiming, recoil, and
pickup paths. The host owns inventory and chamber changes. Guests receive the
equipped view, loaded chambers, and presentation poses. Guest fire input
remains outside the current co-op weapon prototype.

The GLB and asset reference came from `Cartoon_Revolver_Godot.zip`. The GLB was
copied unchanged. Godot imports it at 60 FPS with embedded textures. The game
uses its own chamber controller and existing SFX with revolver-specific pitch
settings. The package's demo scene and rebuild scripts are asset references.

Run `tests/revolver_smoke.gd` and `tests/npc_view_shot_smoke.gd` with Godot 4.7.2
at a fixed 60 FPS. Run `tests/quick_bar_network_smoke.gd` with a local host and
guest as described in [Quick bar](QUICK_BAR.md).
