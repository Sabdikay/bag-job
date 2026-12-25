# Burnt match

The curled, blackened end is part of the mesh and materials, not a runtime effect. The scene is a static prop with no scripts, collisions or interactions.

- [Issue #145](https://github.com/k1lst1x/bag-job/issues/145) · Source archive: `09_Match_Burnt.zip`, supplied by [Sabdikay](https://github.com/Sabdikay) under the project’s MIT license.
- [Godot scene](../../../scenes/objects/mouth_props/match_burnt.tscn) · [Original GLB](../../../assets/models/props/mouth_collection/match_burnt.glb) · [Editable Blender source](../../../assets/models/props/mouth_collection/source/match_burnt.blend).
- Authored size (X × Y × Z): 3.06 × 7.24 × 49.25 mm. 3,888 triangles; mesh parts: Body, Head. The scene keeps the GLB's origin, orientation and scale.
- Verification: after import, run `godot --headless --path . --script res://tests/match_burnt_smoke.gd` to check the placed model, its material maps and bounds. Appearance under Forward+ still requires a visual review in the game.
