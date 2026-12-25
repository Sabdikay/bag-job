# Bent chewed toothpick

Bent toothpick with a chewed, frayed end. Instance [the prop scene](../../../scenes/objects/mouth_props/toothpick_chewed.tscn) without adding an interaction script. The wrapper leaves the authored origin and orientation untouched; the long axis follows +Z. The full mesh spans -1.56 to 62.00 mm along that axis.

| Asset | Source |
| --- | --- |
| Original archive | `04_Toothpick_Chewed.zip`, [issue #140](https://github.com/k1lst1x/bag-job/issues/140) |
| Author and rights | [Sabdikay](https://github.com/Sabdikay), contributed under the project's MIT license |
| Runtime asset | [Original GLB](../../../assets/models/props/mouth_collection/toothpick_chewed.glb); the albedo and normal maps are embedded |
| Editable source | [Original Blender file](../../../assets/models/props/mouth_collection/source/toothpick_chewed.blend); excluded from Godot import |
| Geometry | 5,704 triangles; 3.300 × 2.959 × 63.563 mm (X × Y × Z) |
| Material | `M_Wood_Birch`; albedo 256 × 1024, normal 256 × 1024 |

After importing the project, run `godot --headless --path . --script res://tests/toothpick_scene_smoke.gd` to check the scene, bounds, mesh and both material maps. Inspect it under the game's Forward+ lighting before merging.
