# Open low-poly asset catalog

This catalog contains only CC0 or CC BY 4.0 sources that permit commercial games and modification. Prefer CC0 for the shared source repository. CC BY assets require a durable credit entry.

## Downloaded and license-verified locally

The five CC0 packs below are unpacked under `.asset-evaluation/`. Their archives contain license files, and their hashes are recorded in `docs/asset_register.md`.

### Primary style family

- **KayKit Furniture Bits — 50+ models:** chairs, tables, cabinets, shelves, sofas, lamps, beds, and small interior dressing. One gradient atlas and a consistent chunky silhouette.
- **KayKit Prototype Bits:** modular greybox pieces, gameplay markers, simple characters, and vehicles. Useful while mechanics are changing.
- **8 Free Blocky Characters — 8 characters × 10 animations:** idle, walk, run, jump, fall, wave, cheer, dance, punch, and death on a Mixamo-compatible skeleton.
- **Retro Office Pack — 10 models:** PC, television, radio, phone, desk, chair, flashlight, books, collectible, and scale mannequin.

### Secondary prop pool

- **Avramania Free Collection — 203 models:** furniture, containers, tools, food, fencing, vegetation, terrain, modular buildings, and miscellaneous valuables. Use selectively; its medieval pieces should not define the showroom.

The downloaded evaluation library currently contains 461 FBX, 219 GLB, 125 glTF, 150 OBJ, and 20 BBMODEL files. Counts include alternate formats of the same models and are not unique-asset totals.

## High-value CC0 sources to add after the first art test

### Kenney

Kenney states that assets on its asset pages are CC0, allowed in commercial projects, with no required attribution.

| Pack | Files | BAG JOB use |
| --- | ---: | --- |
| [Furniture Kit](https://kenney.nl/assets/furniture-kit) | 140 | Showroom, office, break room, storage dressing |
| [Prototype Kit](https://kenney.nl/assets/prototype-kit) | 145 | Mechanics, layout, scale, placeholder actors |
| [Retro Urban Kit](https://kenney.nl/assets/retro-urban-kit) | 120 | Exterior/loading route and urban backdrop |
| [Modular Buildings](https://kenney.nl/assets/modular-buildings) | 100 | Exterior shells and service buildings |
| [Building Kit](https://kenney.nl/assets/building-kit) | 80 | Modular architectural pieces |
| [City Kit: Commercial](https://kenney.nl/assets/city-kit-commercial) | 50 | Distant commercial district buildings |
| [City Kit: Suburban](https://kenney.nl/assets/city-kit-suburban) | 40 | Distant environment variation |
| [Blocky Characters](https://kenney.nl/assets/blocky-characters) | 20 | Animated character direction comparison |

These packs total roughly 695 files, including variations and supporting files rather than 695 unique hero models.

### Quaternius

Quaternius states its assets are CC0 and may be modified and used commercially without credit. Relevant packs:

- [Toon Shooter Game Kit](https://quaternius.com/packs/toonshootergamekit.html): 74 models, characters with 17 animations, props, and environment pieces.
- [Ultimate Modular Men](https://quaternius.com/packs/ultimatemodularcharacters.html): 11 swappable characters with 24 animations.
- [Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html): 120+ humanoid animations including directional locomotion, sprint, push, crawl, sit, emotes, and deaths; free edition contains about 60–70%.
- [Modular Sci-Fi Megakit](https://quaternius.com/packs/modularscifimegakit.html): 277-piece catalog with roughly 60–70% in the free edition. Select doors, panels, industrial modules, and props without turning BAG JOB into sci-fi.
- [Ultimate Nature Pack](https://quaternius.com/packs/ultimatenature.html): 150 models for exterior dressing.

### Other open candidates

- [Gobkit Character Pack Vol. 1](https://gobkit.itch.io/gobkit-free-character-pack-vol-1): 8 rigged animated GLB characters, CC0.
- [Voxel Office Pack](https://airdinghy.itch.io/voxel-office-pack): 40 office items, CC0. Use only if the voxel silhouette passes the art test.
- [PSX People Free](https://heyheythere.itch.io/psx-people-free): 2 people and 20 animations, CC BY 4.0. Commercial use is allowed, but attribution is mandatory.
- [PSX Factory Kit Free](https://heyheythere.itch.io/psx-factory-kit-free): 16 modular pieces with animated shutter and conveyor, CC BY 4.0.

## Recommended BAG JOB library

Do not import every pack. The coherent first-pass combination is:

1. KayKit Furniture for ordinary interior dressing.
2. KayKit Prototype for mechanics and temporary geometry.
3. Blocky Characters for multiplayer silhouettes and animation evaluation.
4. Kenney Furniture/Building pieces only where KayKit lacks coverage.
5. Quaternius Universal Animation Library for pushing, carrying, staggering, falling, and emotes after skeleton-retarget testing.
6. Custom team-made safe, handles, first-person hands, masks, hero valuables, extraction equipment, and signature tools.

## Import gate

Before copying any pack into `assets/third_party/`:

- Install and configure Git LFS for `*.glb`, `*.fbx`, `*.blend`, `*.wav`, and large textures.
- Copy the original license beside the imported source.
- Import only models used by an approved comparison scene, not whole archives.
- Standardize scale, axes, naming, material filtering, and collision.
- Record creator, source URL, version, hash, modifications, and AI disclosure.
- Keep one visible palette/material family per environment.

CC0 answers the legal question; it does not guarantee visual cohesion, clean topology, good pivots, correct collisions, or suitable gameplay dimensions.
