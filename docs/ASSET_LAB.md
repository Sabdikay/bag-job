# Asset lab

`scenes/tools/asset_lab.tscn` is an isolated comparison scene for the committed CC0 character and prop library. It does not replace or modify the gameplay greybox.

## Run

Open the scene in Godot 4.7.2 and press **F6**.

The project entry point remains `scenes/greybox_test_room.tscn`; the lab is intentionally opt-in.

| Input | Action |
| --- | --- |
| Left / Right | Previous or next character |
| Up / Down | Previous or next animation |

The viewer includes eight Blocky Characters and selected KayKit Furniture/Prototype props. All free GLTF assets from both KayKit packs are available under `assets/third_party/` for further comparison.

## Source and license

- Blocky Characters Free Sample 8 v1.1.1 — CC0; source: https://vuena.itch.io/blocky-characters-free-sample
- KayKit Furniture Bits Free 1.0 — CC0; source: https://kaylousberg.itch.io/furniture-bits
- KayKit Prototype Bits Free 1.1 — CC0; source: https://kaylousberg.itch.io/prototype-bits

The original license files are stored beside each imported pack. Attribution is not required, but retain source and license records for provenance.

## Smoke test

After Godot finishes importing the assets, run:

```sh
godot --headless --path . --script res://tests/asset_lab_smoke.gd
```

The test verifies that the lab can be instantiated, all eight characters expose the expected animation set, and every prop resource resolves.

## Evaluation checklist

- Characters and props import without missing resources.
- All eight characters appear at approximately human scale.
- Ten animation clips can be selected and play on every character.
- Materials remain readable under the Compatibility renderer.
- Furniture and prototype props share an acceptable silhouette and palette.
- The team records keep/reject decisions before using these assets in production scenes.
