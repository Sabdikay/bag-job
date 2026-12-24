# Third-party asset register

Nothing in the shortlist is approved for production merely by appearing here. Downloads are evaluated locally under `.asset-evaluation/`, which is intentionally ignored by Git.

## User-supplied preview assets

- Necklaces — four files supplied by the user on 2026-11-03 from
  `D:\New Folder\`, copied unchanged to `assets/models/jewelry/necklaces/`:
  `chain_emerald.glb`, `chain_diamond.glb`, `chain_rubin.glb`,
  `chain_sapphire.glb`. Each has 15,256 triangles, two assigned embedded
  materials and no textures or animations. Wrapper scenes hide the exported
  20-triangle `Cutter` helper and calibrate the display scale and seating.
  Creator and license were not supplied; no third-party license is inferred.
  See `docs/NECKLACE_DISPLAY.md` for placement and verification.

- Jewelry display — six files supplied by the user on 2026-11-02 from
  `D:\New Folder\`, copied unchanged to `assets/models/jewelry/`: `stand.glb`,
  `ring.glb` (gold), `silver ring.glb`, `ring with saphire.glb`,
  `ring with rubin.glb`, `ring with emerald.glb`. Blender glTF exports with
  embedded PBR materials and no external textures or animations. The stand has
  212 triangles and twelve separate slit meshes; plain rings have 256 triangles
  each and gem rings 296 each. Scale and seating are adjusted only in wrapper
  scenes. Creator and license were not supplied; no third-party license is
  inferred. See `docs/JEWELRY_STAND.md` for geometry and verification.

- `brilliant.glb` — updated by the user on 2026-11-08 from
  `D:\New Folder\brilliant.glb`; copied unchanged to
  `assets/models/loot/brilliant.glb` for the F5 greybox preview.
  Blender glTF export, 30 triangles, three embedded pale-blue materials with
  roughness 0.08, no external textures or animations. The wrapper scene sets
  the in-game scale.
  Creator and license were not supplied; no third-party license is inferred.

- Money props — supplied by the user on 2026-11-09 in
  `Money_Props_Godot.zip`; copied unchanged to
  `assets/models/loot/money/`: `money_bag.glb`, `banknote_stack.glb`, and
  `banknote_single.glb`. The archive describes invented BEANLAND currency,
  embedded materials, and Godot-ready origins. Creator and license were not
  supplied; no third-party license is inferred.

## Verified open CC0 library

These archives include their own CC0 license text. They permit modification, commercial use, and repository distribution without mandatory attribution.

| Asset | Useful content | Formats | Local archive SHA-256 |
| --- | --- | --- | --- |
| [KayKit Furniture Bits](https://kaylousberg.itch.io/furniture-bits) FREE 1.0 | 50+ coherent furniture and interior props | GLTF, FBX, OBJ | `e6d75f34c5545486b5a8f45f86209dbd49092f3e77ae23011bdb87edab89e7e4` |
| [KayKit Prototype Bits](https://kaylousberg.itch.io/prototype-bits) FREE 1.1 | Greybox modules, characters, vehicles, and gameplay markers | GLTF, FBX, OBJ | `6dadbcd7dd13ba8582323cf3cfdec591340f83f74a959c212f8b83eb8dc42425` |
| [8 Free Blocky Characters](https://vuena.itch.io/blocky-characters-free-sample) v1.1.1 | 8 rigged characters with 10 clips each | GLB, FBX, Godot sample | `7b1d91b71ad1e288c398774f3e06e0effb8603bb39e8af3a6e2eb2f685c1c37b` |
| [Retro Office Pack](https://retroblockstudio.itch.io/retro-office-pack) | 10 office/electronic props with editable sources | OBJ, MTL, BBMODEL | `168faadfcefc746716002f2cca6759b6e21739390b197701ffc83b7c74ee2af2` |
| [Avramania Free Collection](https://avramania.itch.io/free-collection) | 203 models across interiors, props, food, nature, buildings, and tools | GLB, FBX | `ca42a01b3726f1e15fdaa7300514b0bcbdfa6acc94cf9a806fa4768e8d5ef200` |

See `docs/open_asset_catalog.md` for the larger CC0 ecosystem and the recommended BAG JOB subset.

| Asset | Intended evaluation | Format | License | Attribution | Status |
| --- | --- | --- | --- | --- | --- |
| [PSX People Free](https://heyheythere.itch.io/psx-people-free) v1.3.0 | Animated co-op/NPC silhouette test | GLB, FBX, Godot | CC BY 4.0 | Required | Downloaded; SHA-256 `d4de5ea019239737eb110d129410282650d2ec64ada5c8e9cd71312baab0849c` |
| [PSX Factory Kit Free](https://heyheythere.itch.io/psx-factory-kit-free) v1.0.3 | Backstage/loading-bay modular environment test | GLB, FBX, Godot | CC BY 4.0 | Required | Downloaded; SHA-256 `61139fb71f1c229028832b913a5e3da13ca8c2f64218728f650873b8b38d55bd` |
| [Stylized Warehouse & Logistics Free](https://scozyart.itch.io/stylized-warehouse-logistics-free-low-poly-3d-assets) v1.0 | Secondary crates, pallet and storage props | FBX | Commercial finished-project license | Appreciated, not required | Downloaded; raw redistribution prohibited; SHA-256 `4fd7b6d7a677c5963ebfb5a96b0d6290a4e6ceb326394c28d4f7b5e22b91515a` |
| [Game Starter Sound Pack](https://dailysounds.itch.io/free-game-sound-effects-pack) v1 | Temporary interaction/UI/foley test | WAV | Royalty-free commercial license | Optional | Downloaded; raw redistribution prohibited; SHA-256 `b8c964541046eb819ff851c293abaebd66be7ddae4e5db3a69bf08625b841775` |
| [8 Free Blocky Characters](https://vuena.itch.io/blocky-characters-free-sample) | Cleaner chunky-character alternative | GLB, FBX | CC0 | None | Shortlisted; manual itch download needed |
| [Low Poly Bank & Heist Pack](https://akochan-lu.itch.io/low-poly-bank-heist-pack-50) | Heist prop coverage | GLB, FBX, OBJ | Royalty-free commercial license | See pack terms | Paid candidate; do not purchase yet |
| [Low Poly Industrial Pack](https://akochan-lu.itch.io/low-poly-industrial-pack-60) | Industrial prop coverage | GLB, FBX, OBJ | Royalty-free commercial license | See pack terms | Paid candidate; do not purchase yet |

## Approval checklist

- License permits commercial shipped games and the license text is archived with the source.
- AI disclosure is acceptable to the team and future storefront disclosures are recorded.
- Source URL, creator, version, download date, and modifications are recorded.
- GLB imports in Godot 4.7 Compatibility without errors or missing materials.
- Scale, forward axis, origin, skeleton, animation names, and collision approach are verified.
- Triangle count, materials, texture sizes, and draw-call impact fit the target hardware.
- The asset matches the approved palette and silhouette language after a single-scene art test.
- Signature gameplay objects remain custom rather than recognizable stock assets.
- The license permits the chosen repository visibility; otherwise source files stay outside Git and each teammate downloads their own licensed copy.

## Diamond stud earrings

[Issue #67](https://github.com/k1lst1x/bag-job/issues/67): original asset supplied by [Sabdikay](https://github.com/Sabdikay) in `28_Earrings_Studs.zip` under BAG JOB’s MIT license. The [reusable display scene](../scenes/objects/earrings/earrings_studs.tscn) uses the [unmodified GLB](../assets/models/jewelry/earrings/collection/earrings_studs.glb) and retains the [editable Blender source](../assets/models/jewelry/earrings/collection/source/earrings_studs.blend) outside the import pipeline.

The pair measures **24.795 × 6.600 × 14.629 mm** (X × Y × Z) with 4,300 triangles including both stones. The round diamonds sit 18 mm apart in polished white metal. The authored origin is centered between the stones in X at the base plane in Y; the scene does not recenter the mesh, add collisions or implement pickup behavior.

## Attribution draft

If approved and shipped:

- `PSX People Free by heyheythere — https://heyheythere.itch.io/psx-people-free — CC BY 4.0`
- `PSX Factory Kit Free by heyheythere — https://heyheythere.itch.io/psx-factory-kit-free — CC BY 4.0`

## Contributor-made decorative bracelets

Original models, editable Blender sources and shared gem optics supplied by [Sabdikay](https://github.com/Sabdikay) for inclusion in BAG JOB under the project’s MIT license. The GLBs and Blender sources are unchanged. The reusable scenes retain the stone cuts, metal materials and reflection map, but omit the standalone showcase’s prices, pickups and collision logic. The source directory is excluded from Godot import.

| Issue | Source archive | Scene | Dimensions X × Y × Z (mm) | Triangles in GLB |
| --- | --- | --- | --- | ---: |
| [#48](https://github.com/k1lst1x/bag-job/issues/48) | `09_Tennis_Bracelet.zip` | [`tennis_bracelet`](../scenes/objects/bracelets/tennis_bracelet.tscn) | 61.416 × 4.774 × 52.360 | 52,198 |
