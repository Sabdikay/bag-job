# Quick bar

Test Room and Auirel show the same horizontal quick bar at the lower left of
the local player’s view. Owned items have white silhouettes. Amber marks the
selected slot and any lit purchased smoke. Empty slots are dimmed.

| Key | Item |
| --- | --- |
| **1** | AR-15 |
| **2** | Pistol |
| **3** | Equip a grenade. Tap again to cycle stocked frag, smoke, and flash grenades. Left click to throw. |
| **Q** | Light a purchased joint or cigar. Tap again to move it between hand and mouth, or double-tap to pin it. |
| **0** | Holster the weapon and go unarmed. |
| **Mouse wheel** | Cycle through bare hands, the rifle, the pistol, and grenades. Skips empty slots. |

Pick up both weapons with E. Each pickup draws the new weapon and holsters the
previous one. With the quick bar keys or mouse wheel, the outgoing weapon
lowers before the incoming one rises. The hands follow the weapon grip
throughout. Fire and reload become available again once the weapon is ready.
With the pistol drawn, **F** toggles **SEMI** and **BURST**. Each burst fires
three rounds about 120 ms apart per pull when the magazine has enough ammo.
Holstering preserves magazine ammo and fire mode and cancels an unfinished
reload. The interaction crosshair hides while a weapon is out.

In Auirel, pocket the $150 banknote beside the pistol stand. Aim at the street
dealer and press E for a $20 joint or Shift+E for a $35 cigar. The prompt lists
both prices. A successful handoff spends pocket cash and adds one item to Q.
Q lights the latest purchased type first, then uses the other type if that
stock runs out. Continued taps operate the lit item. The existing F gestures
remain available through Settings.

Aim at the Arms Dealer in Auirel’s rear alley and use Shift+E to cycle grenade
types. E purchases the selected grenade for $50 through a handoff. The Test
Room rack on the west crate supplies all three for free.
The grenade slot shows the selected type and how many of that type remain.
See [Grenades](GRENADES.md) for effects and multiplayer verification.

Both weapons, their magazine and fire-mode settings, the selected slot, and
unused grenade, joint, and cigar stock travel with the player between levels.
Round restart returns the weapons and clears stock. The host owns pickup,
selection, and consumption. Auirel shopping runs in the offline level.

Run the host and guest versions of `tests/quick_bar_network_smoke.gd` in two
local Godot processes with `-- --quick-host` and `-- --quick-client`. For a
packaged co-op check, join a private test session, have the guest collect both
weapons, switch with 1 and 2, and confirm both players see the lowering and
drawing phases. Press 0 to go unarmed and scroll up to draw the rifle again.
Have the host restart and verify the guest’s slots clear and both stands
become available.
