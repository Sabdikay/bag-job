# Classic white joint

Hand-rolled joint in white paper with a twisted tip. This is a static display prop; the scene contains no scripts or collision nodes.

- Issue: [#147](https://github.com/k1lst1x/bag-job/issues/147)
- Original archive: `11_Joint_Classic.zip`, supplied by [Sabdikay](https://github.com/Sabdikay) under the project’s MIT license.
- Scene: [`joint_classic.tscn`](../../../scenes/objects/mouth_props/joint_classic.tscn)
- Original model: [GLB](../../../assets/models/props/mouth_collection/joint_classic.glb); [editable Blender source](../../../assets/models/props/mouth_collection/source/joint_classic.blend) (Git LFS; source is excluded from Godot import).
- Authored dimensions (X × Y × Z): 9.11 × 9.62 × 85.38 mm. The mesh stays at its authored origin with no placement correction.
- The GLB contains 16,524 triangles and 2 embedded images. The archive’s interactive scripts, effects and preview are not shipped.

After importing with Godot 4.7.2, run `godot --headless --path . --script res://tests/mouth_collection_wrapped_prop_smoke.gd` to check scene placement, mesh bounds, material assignments, and texture sizes. For visual acceptance, open the scene with the game’s Forward+ renderer and verify the prop at native scale.
