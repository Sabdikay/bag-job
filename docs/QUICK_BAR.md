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
| **1** | Primary weapon. Press again to cycle through owned rifles, SMGs and shotguns. |
| **2** | Sidearm. Press again to cycle through the Beretta 92FS, Colt M1911, Desert Eagle, and revolver. |
| **3** | Holster the weapon and free your hands. |
| **4** | Equip a stocked HE, smoke or flash grenade. Press again to cycle. Hold left click to pull the pin, then release to throw. |
| **Q** | Light a purchased joint or cigar. Tap again to move it between hand and mouth, or double-tap to pin it. |
| **Mouse wheel** | Cycle through owned primaries and sidearms, bare hands, and each stocked grenade. Scroll down to go back. |

Aim at a weapon on the divider rack and press E to take it from its mount.
Each pickup draws the new weapon and holsters the
previous one. Switching preserves each magazine and the selected rifle mode. An unfinished
reload is canceled when the weapon is holstered.

Run `godot --headless --path . --script res://tests/weapon_wall_smoke.gd`
to check all seven interactions and the rack reset in Test Room.

In Auirel, pocket the $100 banknote beside the pistol stand. Aim at the street
dealer and press E for a $20 joint or Shift+E for a $35 cigar. The prompt lists
both prices. A successful handoff spends pocket cash and adds one item to Q.
Q lights the latest purchased type first, then uses the other type if that
stock runs out. Continued taps operate the lit item. The existing F gestures
remain available through Settings.

Press E on the Arms Dealer in Auirel’s rear alley to open his menu. Choose a
$50 grenade from his coat, or select the $500 pistol or $1,000 AR-15 to open his
guitar case. The Test Room rack on the west crate supplies grenades for free.
The grenade group shows each stocked type with its own remaining count.
See [Grenades](GRENADES.md) for effects and multiplayer verification.

Owned weapons, their ammo and fire-mode settings, the selected slot and preferred weapons, and unused
grenade, joint, and cigar stock travel with the player between levels.
The revolver carries its cylinder position and individual loaded chambers.
Round restart returns the weapons and clears stock. The host owns pickup,
selection, and consumption. Auirel shopping runs in the offline level.

### Rifle models and modules

The AK-103 sits on the top rifle mount in Test Room. Press **E** to equip it
and **1** to cycle back to it after using another primary. Its 7.62×39 mm profile
holds 30 rounds and uses a sharper kick and heavier turn inertia. Press **T**
to select an optic, muzzle device or magazine. The four optics
mount on a toothed rail above the receiver. **Механический** removes the rail
and returns to the stock sights. **Магазин → Увеличенный (40)** fits a longer
magazine with the same curved shell and ribbing. It keeps the loaded rounds
until you reload with **R**.
The AK-103 keeps its loadout when switching weapons and traveling to Auirel.

To check co-op in a packaged build, join a host's Test Room lobby. On the guest,
equip the Beretta and then the AK-103 with **E**. Press **T** and fit a scope,
suppressor and extended magazine. Press **R** to load 40 rounds,
then **2** and **1**. Verify that the guest sees the same loadout in first person
and the host sees it on the guest's rifle. Restart as host and confirm the
AK-103 returns to the top mount with iron sights and the 30-round magazine.

The FN SCAR-H sits below the AR-15 on the main rack. Its 7.62×51 mm NATO (.308)
profile uses a 20-round magazine, 600 rounds per minute in automatic fire and
a heavier recoil impulse. It starts with iron sights.
With it drawn, press **T** for the HK416 optics, muzzle devices, foregrips and
side attachments. Each slot holds one choice.

To check the packaged game, have a host and guest open the same build and join
the host's Test Room lobby. On the guest, pick up the Beretta and then the SCAR-H
with **E**. Use **T** to add a scope and a grip. Press **2**, then **1**, and check
that both players see the attachments after the weapon switch. Restart the room
as host and confirm the rifle returns to the bottom mount with iron sights on
both screens.

The HK416 sits at the upper left of the weapon rack in Test Room. It and the
AR-15 use 5.56×45 mm NATO and start with 30-round magazines. Automatic fire for
the HK416 runs at 850 rounds per minute
using the published [Heckler & Koch specification](https://www.heckler-koch.com/en/Products/Military%20and%20Law%20Enforcement/Assault%20rifles/HK416).
See [combat armor balance](weapon_armor.md#balance) for penetration and vest wear.

The AR-15 supports the HK416 attachments on its original model and starts with
iron sights. With either rifle drawn, press **T** to bring it up for inspection. The support
hand drops out of view. Click a mounting slot to open its list
of options. The optic slot offers mechanical sights, a holographic sight, an
open reflex sight with a red dot, an ACOG with a red chevron and 4× zoom, and
**2x прицел** with a red crosshair and 2× zoom. Both scopes magnify the view
inside their lenses. **1** cycles between the five options while inspecting.
**2** cycles the grip independently. **Esc** backs out of the
option list first. Press **T** or **Готово** to leave inspection.

The HK416 has a vertical side laser under **Боковое крепление → Лазер**.
The green beam follows the barrel during weapon movement and recoil. It runs
parallel to the barrel for up to 24 meters and leaves a glow on surfaces it hits.
Choose **Боковое крепление → Фонарь** for a white beam that lights the area
ahead and casts shadows. **Без модуля** clears the side slot.
The AR-15 menu offers optics, grips, muzzle attachments and magazines.

With a sidearm drawn, press **T** to inspect it in the
same menu. The sidearm layout has slots for a sight, an extended magazine, a
muzzle attachment, and a flashlight or laser. The options are disabled until
their models are available. **Esc**, **T**, and **Готово** use the same controls
as rifle inspection.

The Desert Eagle occupies the middle sidearm mount on the Test Room rack. Its
separate .50 AE profile holds seven rounds and uses a heavier recoil impulse.
Reloading with an empty magazine adds a slide cycle after insertion.

Choose **Дульная насадка → Глушитель** to equip the suppressor. It muffles the
shot, removes the flash and cuts the NPC hearing radius for gunfire to 40%.
Damage and fire rate stay the same. **Штатная** restores the original muzzle
device. The muzzle module travels with the rifle and works with any optic.

Choose **Дульная насадка → Дульный тормоз** for 20% less recoil on all axes,
a brighter flash and a shot 4 dB louder. NPCs hear the shot from 30% farther
away. **Компенсатор** reduces vertical recoil by 30% and uses the stock flash
and sound. **Пламегаситель** removes the muzzle flash and reduces recoil on
all axes by 10%. The muzzle slot holds one attachment at a time.

The vertical foregrip reduces vertical recoil by 30%. The angled foregrip
reduces horizontal recoil by 20%. Grip and muzzle recoil multipliers combine
per axis. **Рукоятка → Упор** shortens ADS entry by 20% and the HK416's
sprint-to-fire time by 15% (from about 333 ms to 283 ms). The slot holds one
attachment and sets the support wrist in both
views. Removing it returns the hand to the handguard. During reloads the
first-person hand follows the magazine.

With either rifle drawn, choose **Магазин → Увеличенный (40)** to fit the longer
magazine. The selection keeps the loaded rounds and **R** reloads to 40.
Returning to **Штатный** limits the ammo to 30. The AR-15 has a curved stock
magazine with a low baseplate. Each rifle keeps its magazine and loaded ammo
when switching weapons or traveling to Auirel.

| Area | Project files |
| --- | --- |
| HK416 geometry, materials and polymer normal map | `assets/weapons/hk416/build_model.py`, `hk416.glb`, `hk416_polymer_grain.png` |
| Reflex sight geometry and lens | `assets/weapons/hk416/build_reflex_sight.py`, `reflex_sight.tscn`, `lens.gdshader` |
| Magnified optics | `assets/weapons/hk416/build_acog.py`, `build_scope_2x.py`, `acog.tscn`, `scope_2x.tscn`, `scope_lens.gdshader` |
| Suppressor geometry and audio filter | `assets/weapons/hk416/suppressor.tscn`, `default_bus_layout.tres` |
| Muzzle brake art | `assets/weapons/hk416/build_muzzle_brake.py`, `muzzle_brake.tscn` |
| Compensator art | `assets/weapons/hk416/build_compensator.py`, `compensator.tscn` |
| Flash hider art | `assets/weapons/hk416/build_flash_hider.py`, `flash_hider.tscn` |
| Angled foregrip art | `assets/weapons/hk416/build_angled_grip.py`, `angled_grip.glb` |
| Hand stop art | `assets/weapons/hk416/build_hand_stop.py`, `hand_stop.glb` |
| Side laser art and projection | `assets/weapons/hk416/build_side_laser.py`, `side_laser.tscn`, `scripts/presentation/weapon_laser.gd` |
| Side flashlight art and lighting | `assets/weapons/hk416/build_side_flashlight.py`, `side_flashlight.tscn`, `scripts/presentation/weapon_flashlight.gd` |
| Extended magazine art | `assets/weapons/hk416/build_extended_magazine.py`, `extended_magazine.glb` |
| AR-15 stock magazine art | `assets/weapons/cartoon_ar15/build_magazine.py`, `stock_magazine.glb` |
| HK416 shot sound | `assets/audio/hk416/hk416_shot.wav`, `scenes/objects/hk416_weapon.tscn` |
| Hand grips, sight, muzzle and magazine presentation | `assets/weapons/hk416/hk416.tscn`, `magazine_visual.gd` |
| Authored HK416 poses and runtime joint data | `assets/weapons/hk416/source/HK416 - Character Pose.blend`, `assets/weapons/hk416/source/HK416 - Hand Stop Pose.blend`, `assets/weapons/hk416/grip_pose.gd` |
| Playable weapon, pickup and balance | `scenes/objects/hk416_weapon.tscn`, `hk416_pickup.tscn`, `assets/weapons/profiles/hk416.tres` |
| Shared rifle motion and sound | `scenes/objects/rifle_base.tscn`, `ar15_weapon.tscn`, `scripts/gameplay/ar15_weapon.gd` |
| Pickup, inventory, full-body view and quick bar | `scenes/greybox_test_room.tscn`, `scripts/test_player.gd`, `scripts/networking/network_world.gd`, `scripts/ui/quick_bar.gd` |
| Rifle handling and first-person pose | `scripts/gameplay/pistol_weapon.gd`, `pistol_pickup.gd`, `smoking_session.gd`, `scripts/presentation/pistol_aim.gd`, `pistol_hands.gd` |
| Regression checks | `tests/hk416_smoke.gd`, `tests/auirel_weapon_travel_smoke.gd`, `tests/quick_bar_network_smoke.gd` |

The model exports fifteen meshes including the foregrip, holographic sight and
magazine follower. Removing the optic reveals the raised front and rear sights.
The same GLB supplies the pickup, first-person weapon and full-body attachment.

From the repository root, rebuild the asset with
`blender --background --factory-startup --python-exit-code 1 --python assets/weapons/hk416/build_model.py`.
Use `assets/weapons/hk416/build_reflex_sight.py` with the same command to rebuild
the reflex sight GLB.
Run the Godot 4.7.2 editor import, then run
`godot --path . --fixed-fps 60 --script res://tests/hk416_smoke.gd -- --capture`
to save the side, three-quarter, hip, ADS, firing and reload views under
`reports/hk416/`. The same test runs headless for gameplay and grip checks.

Run the host and guest versions of `tests/quick_bar_network_smoke.gd` in two
local Godot processes with `-- --quick-host` and `-- --quick-client`. For a
packaged co-op check, join a private test session, have the guest collect all
five weapons from the rack with E, switch with 1 and 2, and confirm both players
see the empty mounts and weapon changes. With the HK416 drawn, have the guest
choose **2x прицел**, **Пламегаситель**, **Упор**, **Лазер** and **Увеличенный (40)**
in the T menu and verify the host sees all five modules. Switch the side
module to **Фонарь** and verify the beam appears for both players. Cycle to the AR-15 with **1**,
equip its extended magazine, then switch between the rifles and confirm both
players see the selected magazines.
Have the host restart and verify that the guest’s slots clear and the rack
refills for both players.
