# Classic double-pointed toothpick

Birch toothpick, pointed at both ends. Instance [the prop scene](../../../scenes/objects/mouth_props/toothpick_classic.tscn) without adding an interaction script. The wrapper leaves the authored origin and orientation untouched; the long axis follows +Z. The full mesh spans 0.00 to 66.00 mm along that axis.

| Asset | Source |
| --- | --- |
| Original archive | `01_Toothpick_Classic.zip`, [issue #137](https://github.com/k1lst1x/bag-job/issues/137) |
| Author and rights | [Sabdikay](https://github.com/Sabdikay), contributed under the project's MIT license |
| Runtime asset | [Original GLB](../../../assets/models/props/mouth_collection/toothpick_classic.glb); the albedo and normal maps are embedded |
| Editable source | [Original Blender file](../../../assets/models/props/mouth_collection/source/toothpick_classic.blend); excluded from Godot import |
| Geometry | 3,072 triangles; 2.382 × 2.215 × 66.000 mm (X × Y × Z) |
| Material | `M_Wood_Birch`; albedo 256 × 1024, normal 256 × 1024 |

After importing the project, run `godot --headless --path . --script res://tests/toothpick_scene_smoke.gd` to check the scene, bounds, mesh and both material maps. Inspect it under the game's Forward+ lighting before merging.
