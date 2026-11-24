# Quick bar

Test Room and Auirel show translucent equipment icons at the lower left.
Amber marks the current selection and the lit joint or cigar. Each owned
grenade type and smoking item shows its count.

The health readout has its own space on the left of the equipment row. The
number and meter follow the local player's health, turn red at 25% or below,
and show zero on death. Restart restores the full amount. While driving, the
health readout sits above the driving controls.

| Key | Item |
| --- | --- |
| **1** | AR-15 |
| **2** | Draw the last used sidearm. Tap again to swap between the pistol and revolver when you own both. |
| **3** | Holster the weapon and free your hands. |
| **4** | Equip a stocked HE, smoke or flash grenade. Press again to cycle. Hold left click to pull the pin, then release to throw. |
| **Q** | Light a purchased joint or cigar. Tap again to move it between hand and mouth, or double-tap to pin it. |
| **Mouse wheel** | Cycle through the rifle, each owned sidearm, bare hands, and each stocked grenade. Scroll down to go back. |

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

During a reload, the weapon moves out of the sightline to show the cylinder
or magazine. The support hand reaches around the weapon and returns to its
grip. Keep holding right mouse to return to the sights after the reload.

The body rig uses the same reload timeline to move the support hand and
magazine or cylinder. This is the view used by mirrors and other players.
The full-body grip raises when aiming and follows shot recoil. The host owns
reload eligibility and sends the visual timing to both peers. Armed guards
share the pistol support pose, and the detective shares the revolver pose.

While sprinting, the pistol rides close to the body and the AR-15 angles
across the chest. The weapon comes back up when you stop sprinting or aim,
fire, or reload.

When holding right mouse near cover, the weapon can move straight back to keep
the sights centered and the wrists on their grips. If the wall leaves too little
room for the sights, the weapon lowers and the camera eases out of zoom. Move
away while still holding right mouse to bring the sights back up.

When adding a firearm, fit its `RightHandGrip` and `LeftHandGrip` wrist markers
to the mesh and place `IronSight` and `Muzzle` on the sightline and barrel.
The shared arm rig follows those grip targets on both avatars during aim,
recoil and obstruction. Check the contact in hip and iron-sight poses on both
avatars, and provide a support-hand target for any authored reload.

Auirel starts with $1,000 in pocket cash. Aim at the Street Dealer and press E
to open his menu for a $20 joint or $35 cigar. A successful purchase adds one
item to the HUD and plays the handoff.
Q lights the latest purchased type first, then uses the other type if that
stock runs out. Continued taps operate the lit item. The existing F gestures
remain available through Settings.

Press E on the Arms Dealer in Auirel’s rear alley to open his menu. Choose a
$50 grenade from his coat, or select the $500 pistol or $1,000 AR-15 to open his
guitar case. The Test Room rack on the west crate supplies grenades for free.
The grenade group shows each stocked type with its own remaining count.
See [Grenades](GRENADES.md) for effects and multiplayer verification.

Owned weapons, their ammo and fire-mode settings, the selected slot and sidearm, and unused
grenade, joint, and cigar stock travel with the player between levels.
The revolver carries its cylinder position and individual loaded chambers.
Round restart returns the weapons and clears stock. The host owns pickup,
selection, and consumption. Auirel shopping runs in the offline level.

Run the host and guest versions of `tests/quick_bar_network_smoke.gd` in two
local Godot processes with `-- --quick-host` and `-- --quick-client`. For a
packaged co-op check, join a private test session and have the guest collect all
three weapons. Switch with 1 and 2, press 2 again for the other sidearm, and
confirm both players see the lowering and drawing phases. Collect two grenade
types, press 4 and scroll through them. Press 3 to go unarmed.
Have the host restart and verify the guest’s slots clear and the stands become
available.

For a packaged third-person check, equip and fire the pistol or rifle as the
host, then press R while the guest watches from the side. Check that the
support hand reaches the magazine before it moves, stays with it, and returns
to its grip after insertion. Repeat aiming and reloading with CoolGuy and
Heist Robber. In Auirel, repeat at the restroom mirror.
