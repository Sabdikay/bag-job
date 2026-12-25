# Half-smoked blunt

Blunt, half smoked, with ash. This is a static display prop; the scene contains no scripts or collision nodes.

- Issue: [#153](https://github.com/k1lst1x/bag-job/issues/153)
- Original archive: `17_Joint_Blunt_Half.zip`, supplied by [Sabdikay](https://github.com/Sabdikay) under the project’s MIT license.
- Scene: [`joint_blunt_half.tscn`](../../../scenes/objects/mouth_props/joint_blunt_half.tscn)
- Original model: [GLB](../../../assets/models/props/mouth_collection/joint_blunt_half.glb); [editable Blender source](../../../assets/models/props/mouth_collection/source/joint_blunt_half.blend) (Git LFS; source is excluded from Godot import).
- Authored dimensions (X × Y × Z): 12.77 × 13.00 × 66.38 mm. The mesh stays at its authored origin with no placement correction.
- The GLB contains 10,080 triangles and 8 embedded images. The archive’s interactive scripts, effects and preview are not shipped.

After importing with Godot 4.7.2, run `godot --headless --path . --script res://tests/mouth_collection_wrapped_prop_smoke.gd` to check scene placement, mesh bounds, material assignments, and texture sizes. For visual acceptance, open the scene with the game’s Forward+ renderer and verify the prop at native scale.
