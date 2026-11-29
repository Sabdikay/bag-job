# Colt M1911 and combat armor

In Test Room, take the Colt from the lower right mount on the weapon rack with **E**. **2** draws a sidearm and cycles through the Beretta 92FS, Colt M1911, and Desert Eagle as they are picked up. **1** draws or cycles the rifles. The Colt uses seven rounds, semi-automatic fire, RMB to aim and R to reload. Holstering during a reload cancels it. Each weapon keeps its own magazine on the return trip to Auirel.

Open `scenes/guard_combat_lab.tscn` and run it with F6 to test weapons against the two existing combat personas wearing fitted vests. F6 during play reloads the lab with fresh guards. In Test Room, officers and security guards wear their regular uniforms in the showroom and annex.

## Balance

| Profile in `assets/weapons/profiles/` | Close open torso, HP | Penetration | Close wear per vest hit | Close hit on a fresh vest, HP |
| --- | ---: | ---: | ---: | ---: |
| `pistol.tres` (Beretta 92FS, also used by the guard) | 34 | 42 | 8 | 3.74 |
| `mp5.tres` | 34 | 42 | 8 | 3.74 |
| `m1911.tres` | 40 | 45 | 11 | 6.31 |
| `vector.tres` | 40 | 45 | 11 | 6.31 |
| `desert_eagle.tres` | 48 | 55 | 14 | 18.76 |
| `ar15.tres` | 45 | 80 | 32 | 43.82 |
| `hk416.tres` | 45 | 70 | 22 | 35.86 |
| `ak103.tres` | 52 | 75 | 22 | 46.92 |
| `scar_l.tres` (FN SCAR-H) | 60 | 85 | 28 | 60.00 |
| `aa12.tres` (per pellet) | 20 | 32 | 6 | 1.20 |
| `remington_870.tres` (per pellet) | 20 | 32 | 6 | 1.20 |

The standard combat persona starts with 100 HP. Set vest rating and maximum durability in `scenes/characters/combat_armor.tscn` (defaults 60 and 100). Every wearer owns its remaining durability. The shot samples integrity before applying wear. At zero durability a vest hit deals full torso damage. Head hits deal 200 HP. Arms and legs take 55% and 65% of base damage. The existing neck injury and bleed clock still operate. NPCs emit `leg_hit(WeaponHit)` after applying leg damage.

The host measures distance from the muzzle to the hit. Vest wear eases from
the close value to 45% over 10–60 m by default. The pistol and SMG profiles
have their own falloff distances. The AA-12 uses 4–22 m for its falloff, with
exposed torso damage tapering from 20 to 8 HP per pellet. The Remington 870
uses 6–28 m, with damage tapering from 20 to 9 HP per pellet. Set these
distances and the far HP multiplier in each weapon's profile.

Set the penetration offset, span, minimum multiplier, far vest wear and zone
damage in `assets/weapons/profiles/damage_rules.tres`. Enable `debug_hits` to
log distance, vest wear, penetration and HP damage.

The close damage and penetration values match across weapons that use the same
pistol cartridge. The SMGs retain more damage at range than their sidearm
counterparts. Their magazine sizes, recoil and handling come from the weapon
scenes.

## Files and integration

| Area | Files |
| --- | --- |
| New Colt art | `assets/weapons/m1911/build_model.py`, `m1911.glb`, imported wood and steel textures, `action.tres`, `m1911_action.tscn` |
| New playable Colt | `scenes/objects/m1911_weapon.tscn`, `m1911_pickup.tscn`, `scripts/gameplay/m1911_weapon.gd` |
| New combat resources | The four profile and rule files above, `scripts/gameplay/weapon_profile.gd`, `weapon_hit.gd`, `damage_calculator.gd`, `combat_armor.gd`, `scenes/characters/combat_armor.tscn`, `assets/characters/combat_vest/carrier.obj` and `carrier.mtl` |
| Updated firing and reactions | `scripts/gameplay/pistol_weapon.gd`, `damage_hitbox.gd`, `humanoid_hitbox_controller.gd`, `bullet_injuries.gd`, `scripts/character_animation.gd`, `scripts/presentation/bullet_impact.gdshader`, `scenes/objects/ar15_weapon.tscn` |
| Updated play and presentation | `scenes/greybox_test_room.tscn`, `scripts/test_player.gd`, `scripts/ai/guard_controller.gd`, `guard_lab.gd`, `scripts/networking/network_world.gd`, `scripts/presentation/pistol_hands.gd`, `scripts/ui/quick_bar.gd` |
| Verification | New `tests/weapon_armor_smoke.gd`, updated `ar15_smoke.gd`, `guard_ai_smoke.gd`, `auirel_weapon_travel_smoke.gd` and `quick_bar_network_smoke.gd` |
| Documentation | This guide and updates to `docs/architecture.md`, `docs/pistol_weapon.md` and `docs/QUICK_BAR.md` |

Player and guard shots use the host's hit result and the same DamageCalculator. WeaponHit carries the profile and its stable ID, the intersected hitbox and body part, world position, direction, distance and vest coverage. The wearable's rendered mesh supplies its query triangles. Both the vest and the fitted skin are sampled at the current bone pose, including the ragdoll pose. The nearest visible surface wins. Shared skin and vest meshes carry geometry only. Independent NPC state owns HP, durability and death.

The original Colt mesh and textures are generated from the supplied visual reference. The six mesh nodes contain 13,370 triangles in total before Godot's imported LODs. Rebuild the GLB with `blender -b --factory-startup --python-exit-code 1 -P assets/weapons/m1911/build_model.py` from the project root. The Godot animation library drives the slide, hammer, trigger and magazine and reuses the existing pistol controller's shot and ejection events. The view scene sets the grip and sight markers. The full-body version uses the same GLB and existing sidearm pose.

The grip from `Colt M1911 - Pose.blend` is stored in `assets/weapons/m1911/grip.gd`. The first-person rigs track the authored wrist poses relative to the weapon, and the support hand blends to the magazine during reload. The full-body aim modifier layers the authored right forearm, wrist and index finger rotations onto the pistol locomotion. Both views use the same trigger hand attachment.

## Verification on Windows, Godot 4.7.2

The armor scenario passed with the shipped profiles, including the Colt pickup, slide, casing, flash, recoil, audio playback, sight alignment and reload. The two-process ENet scenario passed on loopback, and all three magazines and the equipped identity survived a real-time round trip through Auirel. The side view and first-person sights were inspected in Forward+.

The NPC hitbox suite passed at its documented real-time entry point. With the optional fixed 60 FPS simulation, the old security-guard fall assertion recorded a head height of 0.91 m at the sample time, above its 0.75 m limit. The same assertion and value reproduced using the pre-feature hitbox and weapon scripts with the workspace's existing ragdoll changes. Several legacy suites also report resources still live during engine shutdown after completing their assertions.

## Verification entry points

- Run `godot --headless --path . --fixed-fps 60 --script res://tests/weapon_armor_smoke.gd` for real mesh rays, per-zone HP, vest wear and reset, the Colt action and civilian compatibility.
- Run `tests/auirel_weapon_travel_smoke.gd` in real time for the three-weapon round trip. Its timeout uses game time while the level loads asynchronously.
- Run `tests/quick_bar_network_smoke.gd` in two processes, passing `-- --quick-host` and `-- --quick-client`. It checks the replicated Colt, remote selection, host-only damage and round restart.
- For a packaged two-machine check, have a guest pick up all three weapons, cycle sidearms with **2**, switch back to the rifle with **1**, then restart from the host. Check the model seen by the other player and that all three pickups return to their stands. Combat AI currently runs in offline sessions.
