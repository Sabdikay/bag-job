# Remington 870

In Safehouse, find **SHOTGUN RACK** beside the SMG rack on the start side of the
Route B divider. Press **E** at the upper mount and use **1** to cycle to the
shotgun. The AA-12 occupies the lower mount.

- Left click fires once and starts the pump cycle. Hold right click for ADS.
- **R** loads shells one at a time. Press **R** again or select another weapon
  to stop. Left click interrupts the reload, returns the support hand, then
  fires if there is ammunition. A seated shell stays loaded when interrupted.
- Switching away waits for a pending pump cycle and lowers the shotgun before
  the next weapon draws. The quick bar and offline travel retain ammunition.
- Equip **T → Цевьё → MOE 870** to shorten the pump cycle after each shot by
  10% (0.560 s to 0.504 s with the stock profile). The selected fore-end travels
  with the shotgun and appears on the co-op body and view models.
- **T → Держатель патронов → Боковой держатель** shortens each shell insertion by
  15% (0.760 s to 0.646 s). **T → Прицел → Коллиматор** equips the open 1× red dot.
  Both modules can be combined with the MOE fore-end.

## Assets and balance

A shell fires seven pellets. At up to 6 m, each pellet deals 20 HP to an
exposed torso, for up to 140 HP if all seven land. Damage tapers to 9 HP
per pellet by 28 m. The pump cycle still takes 0.56 s with the stock fore-end.

The exterior was modeled from the supplied side reference. `build_model.py`
in `assets/weapons/remington_870/source/` regenerates the weapon, shell and
MOE fore-end and carrier GLBs in Blender. `build_audio.py` synthesizes the seven cues with Python 3.
The audio timing follows the draw, shot, rear stroke, ejection, forward stroke,
insertion and empty trigger events.

`source/Remington 870 - Character Pose.blend` contains the editable shouldered
stance. Its upper-body pose is used by idle and walk in `locomotion.tres`, and
the same finger poses are used in first person. The support hand follows the
fore-end as it moves.

Tune capacity, pellet count, spread, range, damage and action durations in
`assets/weapons/profiles/remington_870.tres`. Spring, recoil and handling values
live on `Recoil` in `scenes/objects/remington_870_weapon.tscn`. The host uses the
shared hit, armor, cover and pickup paths. Co-op synchronizes the pickup,
equipped weapon and shotgun pose. Firing and reloading follow the existing
host-side weapon rules.

## Verification

Run with Godot 4.7.2 from the project root.

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/remington_870_smoke.gd
godot --path . --fixed-fps 60 --script res://tests/remington_870_smoke.gd -- --capture
```

For local ENet, run `tests/remington_870_network_smoke.gd` in two processes
with `-- --shotgun-host` and `-- --shotgun-client`. In a packaged co-op build,
have the guest collect the shotgun and a sidearm, then switch with **1** and
**2**. Check the empty rack, the view and body models, and the stow transition
on both peers. Restart the round and confirm the rack is stocked again.
