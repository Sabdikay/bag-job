# Quick bar

Test Room and Auirel show the same horizontal quick bar at the lower left of
the local player’s view. Owned items have white silhouettes. Amber marks the
drawn weapon and any lit purchased smoke. Empty slots are dimmed.

| Key | Item |
| --- | --- |
| **1** | AR-15 |
| **2** | Pistol |
| **3** | Grenades. Reserved until playable grenades are added. |
| **Q** | Light a purchased joint or cigar. Tap again to move it between hand and mouth, or double-tap to pin it. |

Pick up both weapons with E. Each pickup draws the new weapon and holsters the
previous one. Switching preserves each magazine and fire mode. An unfinished
reload is canceled when the weapon is holstered.

In Auirel, pocket the $100 banknote beside the pistol stand. Aim at the street
dealer and press E for a $20 joint or Shift+E for a $35 cigar. The prompt lists
both prices. A successful handoff spends pocket cash and adds one item to Q.
Q lights the latest purchased type first, then uses the other type if that
stock runs out. Continued taps operate the lit item. The existing F gestures
remain available through Settings.

Both weapons, their magazine and fire-mode settings, the selected weapon, and
unused smoke stock travel with the player between levels. Round restart
returns the weapons and clears stock. The host owns pickup, selection and
consumption. Auirel shopping runs in the offline level.

Run the host and guest versions of `tests/quick_bar_network_smoke.gd` in two
local Godot processes with `-- --quick-host` and `-- --quick-client`. For a
packaged co-op check, join a private test session, have the guest collect both
weapons, switch with 1 and 2, and confirm both players see the weapon change.
Have the host restart and verify the guest’s slots clear and both stands are
available again.
