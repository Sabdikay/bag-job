# Third-party notices

## GodotSteam GDExtension

- Version: 4.23.2
- Source: <https://codeberg.org/godotsteam/godotsteam>
- Release artifact: `godotsteam-4.23.2-gdextension-plugin-4.4.zip`
- License: MIT; see `addons/godotsteam/LICENSE.md`
- Included targets: Windows x86_64 and macOS universal only
- Steamworks SDK runtime libraries are redistributed under the applicable
  Steamworks SDK terms and are used only to integrate Steam functionality.

The dependency is pinned deliberately. Upgrade it in a dedicated change with
two-account lobby, connection, export and disconnect regression testing.

## Verified CC0 1.0 assets

The following third-party packs are distributed under **CC0 1.0 Universal (Public Domain)**
(commercial use permitted, no mandatory attribution):

- **KayKit Furniture Bits** (FREE 1.0) — <https://kaylousberg.itch.io/furniture-bits> (`assets/third_party/kaykit_furniture/LICENSE.txt`)
- **KayKit Prototype Bits** (FREE 1.1) — <https://kaylousberg.itch.io/prototype-bits> (`assets/third_party/kaykit_prototype/LICENSE.txt`)
- **8 Free Blocky Characters** (v1.1.1) — <https://vuena.itch.io/blocky-characters-free-sample> (`assets/third_party/blocky_characters/LICENSE.txt`)
- **Zombie Mode Audio** (`assets/audio/zombie/README.md`) — CC0 1.0 packs from OpenGameArt.org (including *Zombies Sound Pack* by artisticdude and *Zombie noises and moans* by ianzazz)

## Assets requiring license verification before Steam release

The following files currently lack recorded creator/license provenance (see
`docs/asset_register.md` and `assets/audio/glass/README.md`) and must be confirmed
or replaced prior to commercial distribution on Steam:

- `assets/models/jewelry/necklaces/` (`chain_emerald.glb`, `chain_diamond.glb`, `chain_rubin.glb`, `chain_sapphire.glb`)
- `assets/models/jewelry/` (`stand.glb`, `ring.glb`, `silver ring.glb`, `ring with saphire.glb`, `ring with rubin.glb`, `ring with emerald.glb`)
- `assets/models/loot/brilliant.glb`
- `assets/models/loot/money/` (`money_bag.glb`, `banknote_stack.glb`, `banknote_single.glb`)
- `assets/audio/glass/glass_break.mp3`
