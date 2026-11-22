# Quick bar

Test Room and Auirel show the same horizontal quick bar at the lower left of
the local player’s view. Owned items have white silhouettes. Amber marks the
selected slot and any lit purchased smoke. Empty slots are dimmed.

| Key | Item |
| --- | --- |
| **1** | AR-15 |
| **2** | Pistol |
| **3** | Equip a grenade. Tap again to cycle stocked frag, smoke, and flash grenades. Hold left mouse to pull the pin, then release to throw. |
| **4** | Revolver. The slot shows how many of its six chambers are loaded. |
| **Q** | Light a purchased joint or cigar. Tap again to move it between hand and mouth, or double-tap to pin it. |
| **0** | Holster the weapon and go unarmed. |
| **Mouse wheel** | Cycle through bare hands, the rifle, the pistol, grenades, and the revolver. Skips empty slots. |

Pick up weapons with E. Each pickup draws the new weapon and holsters the
previous one. With the quick bar keys or mouse wheel, the outgoing weapon
lowers before the incoming one rises. The hands follow the weapon grip
throughout. Fire and reload become available again once the weapon is ready.
With the pistol drawn, **F** toggles **SEMI** and **BURST**. Each burst fires
three rounds about 120 ms apart per pull when the magazine has enough ammo.
Holstering preserves magazine ammo and fire mode and cancels an unfinished
reload. The interaction crosshair hides while a weapon is out.
With the revolver drawn, **F** cocks the hammer for the next shot. **R** plays
the cylinder and speedloader reload. Left click fires one round and right
click holds iron-sight aim. The revolver stand is beside the pistol in Test
Room and on the pavement west of Auirel's front entrance.

While sprinting, the pistol rides close to the body and the AR-15 angles
across the chest. The weapon comes back up when you stop sprinting or aim,
fire, or reload.

Auirel starts with $1,000 in pocket cash. Aim at the Street Dealer and press E
to open his menu for a $20 joint or $35 cigar. A successful purchase adds one
item to Q and plays the handoff.
Q lights the latest purchased type first, then uses the other type if that
stock runs out. Continued taps operate the lit item. The existing F gestures
remain available through Settings.

Press E on the Arms Dealer in Auirel’s rear alley to open his menu. Choose a
$50 grenade from his coat, or select the $500 pistol or $1,000 AR-15 to open his
guitar case. The Test Room rack on the west crate supplies grenades for free.
The grenade slot shows the selected type and how many of that type remain.
See [Grenades](GRENADES.md) for effects and multiplayer verification.

Owned weapons, their ammo and fire-mode settings, the selected slot, and unused
grenade, joint, and cigar stock travel with the player between levels.
The revolver carries its cylinder position and individual loaded chambers.
Round restart returns the weapons and clears stock. The host owns pickup,
selection, and consumption. Auirel shopping runs in the offline level.

Run the host and guest versions of `tests/quick_bar_network_smoke.gd` in two
local Godot processes with `-- --quick-host` and `-- --quick-client`. For a
packaged co-op check, join a private test session, have the guest collect all
three weapons, switch with 1, 2, and 4, and confirm both players see the lowering
and drawing phases. Press 0 to go unarmed and scroll up to draw the rifle again.
Have the host restart and verify the guest’s slots clear and the stands become
available.
