# Open matchbox

The tray, sleeve and visible bundle of matches are separate meshes in their authored positions. The scene is a static prop with no scripts, collisions or interactions.

- [Issue #146](https://github.com/k1lst1x/bag-job/issues/146) · Source archive: `10_Matchbox.zip`, supplied by [Sabdikay](https://github.com/Sabdikay) under the project’s MIT license.
- [Godot scene](../../../scenes/objects/mouth_props/matchbox.tscn) · [Original GLB](../../../assets/models/props/mouth_collection/matchbox.glb) · [Editable Blender source](../../../assets/models/props/mouth_collection/source/matchbox.blend).
- Authored size (X × Y × Z): 73.50 × 15.06 × 36.06 mm. 5,504 triangles; mesh parts: Matches, Sleeve, Tray. The scene keeps the GLB's origin, orientation and scale.
- Verification: after import, run `godot --headless --path . --script res://tests/matchbox_smoke.gd` to check the placed model, its material maps and bounds. Appearance under Forward+ still requires a visual review in the game.
