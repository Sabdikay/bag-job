# Looped bamboo pick

Bamboo pick with a loop at the end. Instance [the prop scene](../../../scenes/objects/mouth_props/toothpick_knot.tscn) without adding an interaction script. The wrapper leaves the authored origin and orientation untouched; the long axis follows +Z. The full mesh spans -9.81 to 74.00 mm along that axis.

| Asset | Source |
| --- | --- |
| Original archive | `03_Toothpick_Knot.zip`, [issue #139](https://github.com/k1lst1x/bag-job/issues/139) |
| Author and rights | [Sabdikay](https://github.com/Sabdikay), contributed under the project's MIT license |
| Runtime asset | [Original GLB](../../../assets/models/props/mouth_collection/toothpick_knot.glb); the albedo and normal maps are embedded |
| Editable source | [Original Blender file](../../../assets/models/props/mouth_collection/source/toothpick_knot.blend); excluded from Godot import |
| Geometry | 4,510 triangles; 7.898 × 4.332 × 83.807 mm (X × Y × Z) |
| Material | `M_Wood_Bamboo`; albedo 256 × 1024, normal 256 × 1024 |

After importing the project, run `godot --headless --path . --script res://tests/toothpick_scene_smoke.gd` to check the scene, bounds, mesh and both material maps. Inspect it under the game's Forward+ lighting before merging.
