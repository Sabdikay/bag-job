# KRISS Vector in Bag Job

The SMG rack is next to the weapon rack on the Test Room divider. Aim at the
Vector and press **E** to take it. **1** cycles the primary weapons, **F**
switches between semi-automatic and automatic fire, **R** reloads, and right
click aims through the iron sights. **X** drops the drawn Vector onto a clear
surface in front of the player. Pick it up again with **E** to recover its
ammunition, fire mode and modules. **T** opens the module menu. The Vector
supports a holographic sight, an open red dot and a 2× scope, plus a flash
hider or suppressor and a vertical foregrip. Choose the stock option in a
slot to remove its module. The installed sight drives ADS, and the support
hand moves to the vertical foregrip when fitted.

The Vector's .45 ACP profile uses a 25-round magazine and 1,100 rounds per
minute. A close hit deals 40 HP to an exposed torso, with 45 penetration and
11 vest wear. HP damage tapers from 10 to 38 game metres and settles at
26.4 HP per hit. The maximum shot range is 48 game metres.

The game exterior was built from the supplied image. Its receiver, grip,
barrel, stock, bolt, trigger, sights and magazine are separate. The stock
has a hinge pivot and is presented unfolded. The view model has authored
wrist and accessory markers. The magazine travels along the shared reload
path and the bolt and trigger move on a shot. The Vector's standing pose,
wrist targets, first-person finger pose and right elbow guide come from the
edited Blender file. The view sleeves follow the wrists through the ADS
transition. Walking uses the existing rifle step cycle with the Vector's
authored arm and hand poses. Aiming uses the shared body and weapon controllers.

`scenes/objects/smg_weapon_wall.tscn` uses four instances of
`scenes/objects/smg_rack_slot.tscn`. To add another pickup, instance its
pickup scene under a slot's `PickupAnchor` and place the two supports clear
of its exterior. The Test Room host registers pickups in both racks. The
Vector uses the same pickup node when it is carried, dropped and recovered.
A round restart restores its authored rack position.

## Verification

Run `tests/vector_smoke.gd` headless at 60 FPS. In Forward+ add
`-- --capture` to save the rack, stance, module menu and ADS views. Run
`tests/vector_network_smoke.gd` in two local processes with
`-- --vector-host` and `-- --vector-client`.

For a packaged co-op check, have the guest take the Vector, open **T** and
install an optic, a suppressor and the vertical foregrip. Check that the
host sees the same modules on the guest's weapon. Have the guest drop it
with **X** and have the host pick it up with **E**. Verify that the modules
stay fitted and that a round restart returns a stock Vector to its bay.

## Files

Added

- `assets/weapons/kriss_vector/build_model.py`, `build_rack.py`,
  `kriss_vector.glb`, `smg_rack_panel.glb`, `smg_rack_hook.glb` and
  `vector_model.tscn`, `locomotion.tres` and the embedded rubber texture extracted by Godot
- `assets/weapons/profiles/vector.tres` and `scripts/gameplay/vector_weapon.gd`
- `scenes/objects/vector_weapon.tscn`, `vector_pickup.tscn`,
  `smg_weapon_wall.tscn` and `smg_rack_slot.tscn`
- `tests/vector_smoke.gd`, `tests/vector_network_smoke.gd`, and this guide

Changed

- `project.godot`, `scenes/greybox_test_room.tscn` and
  `scenes/objects/ar15_body.tscn`
- `scripts/gameplay/pistol_weapon.gd`, `ar15_weapon.gd`, `pistol_pickup.gd`
  and `smoking_session.gd`
- `scripts/test_player.gd`, `scripts/networking/network_world.gd` and
  `scripts/ui/quick_bar.gd`
- `scripts/presentation/pistol_aim.gd`, `pistol_hands.gd` and
  `pistol_body_aim.gd`
- `tests/weapon_armor_smoke.gd`, `auirel_weapon_travel_smoke.gd` and
  `quick_bar_network_smoke.gd`
