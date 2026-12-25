# Grooved single-point toothpick

Toothpick with one point and two grooves at the other end. Instance [the prop scene](../../../scenes/objects/mouth_props/toothpick_turned.tscn) without adding an interaction script. The wrapper leaves the authored origin and orientation untouched; the long axis follows +Z. The full mesh spans -0.00 to 65.00 mm along that axis.

| Asset | Source |
| --- | --- |
| Original archive | `02_Toothpick_Turned.zip`, [issue #138](https://github.com/k1lst1x/bag-job/issues/138) |
| Author and rights | [Sabdikay](https://github.com/Sabdikay), contributed under the project's MIT license |
| Runtime asset | [Original GLB](../../../assets/models/props/mouth_collection/toothpick_turned.glb); the albedo and normal maps are embedded |
| Editable source | [Original Blender file](../../../assets/models/props/mouth_collection/source/toothpick_turned.blend); excluded from Godot import |
| Geometry | 5,040 triangles; 2.249 × 2.203 × 65.000 mm (X × Y × Z) |
| Material | `M_Wood_Birch`; albedo 256 × 1024, normal 256 × 1024 |

After importing the project, run `godot --headless --path . --script res://tests/toothpick_scene_smoke.gd` to check the scene, bounds, mesh and both material maps. Inspect it under the game's Forward+ lighting before merging.
