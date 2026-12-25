# Half-smoked joint

White joint, half smoked, with ash. This is a static display prop; the scene contains no scripts or collision nodes.

- Issue: [#152](https://github.com/k1lst1x/bag-job/issues/152)
- Original archive: `16_Joint_Half.zip`, supplied by [Sabdikay](https://github.com/Sabdikay) under the project’s MIT license.
- Scene: [`joint_half.tscn`](../../../scenes/objects/mouth_props/joint_half.tscn)
- Original model: [GLB](../../../assets/models/props/mouth_collection/joint_half.glb); [editable Blender source](../../../assets/models/props/mouth_collection/source/joint_half.blend) (Git LFS; source is excluded from Godot import).
- Authored dimensions (X × Y × Z): 7.81 × 8.14 × 55.66 mm. The mesh stays at its authored origin with no placement correction.
- The GLB contains 9,356 triangles and 5 embedded images. The archive’s interactive scripts, effects and preview are not shipped.

After importing with Godot 4.7.2, run `godot --headless --path . --script res://tests/mouth_collection_wrapped_prop_smoke.gd` to check scene placement, mesh bounds, material assignments, and texture sizes. For visual acceptance, open the scene with the game’s Forward+ renderer and verify the prop at native scale.
