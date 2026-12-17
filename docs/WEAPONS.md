# Weapons & combat documentation index

## Weapon guides and smoke tests

| Topic | Documentation | Smoke test(s) |
|---|---|---|
| AA-12 shotgun | [aa12.md](aa12.md) | `tests/aa12_smoke.gd`, `tests/aa12_network_smoke.gd` |
| MP5 SMG | [mp5.md](mp5.md) | `tests/mp5_smoke.gd`, `tests/mp5_network_smoke.gd` |
| Pistols (Beretta 92FS, Colt M1911, Glock, Desert Eagle) | [pistol_weapon.md](pistol_weapon.md) | `tests/pistol_smoke.gd`, `tests/glock_smoke.gd`, `tests/desert_eagle_smoke.gd`, `tests/m1911_modules_smoke.gd` |
| Remington 870 shotgun | [remington_870.md](remington_870.md) | `tests/remington_870_smoke.gd`, `tests/remington_870_network_smoke.gd` |
| Revolver | [revolver_weapon.md](revolver_weapon.md) | `tests/revolver_smoke.gd` |
| KRISS Vector SMG | [vector_smg.md](vector_smg.md) | `tests/vector_smoke.gd`, `tests/vector_network_smoke.gd` |
| Rifles (AR-15, HK416, SCAR-L, AK-103) | [QUICK_BAR.md](QUICK_BAR.md) | `tests/ar15_smoke.gd`, `tests/hk416_smoke.gd`, `tests/scar_l_smoke.gd`, `tests/ak103_smoke.gd` |
| Grenades (frag, flash, smoke) | [GRENADES.md](GRENADES.md) | `tests/grenades_smoke.gd`, `tests/grenades_network_smoke.gd` |
| Weapon armor & damage | [weapon_armor.md](weapon_armor.md) | `tests/weapon_armor_smoke.gd` |

## Running a weapon smoke test

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/<name>.gd
```
