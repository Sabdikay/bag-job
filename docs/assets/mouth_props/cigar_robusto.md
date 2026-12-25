# Robusto with red band

Short, thick brown cigar with a red and gold band. This is a static display prop; the scene contains no scripts or collision nodes.

- Issue: [#155](https://github.com/k1lst1x/bag-job/issues/155)
- Original archive: `19_Cigar_Robusto.zip`, supplied by [Sabdikay](https://github.com/Sabdikay) under the project’s MIT license.
- Scene: [`cigar_robusto.tscn`](../../../scenes/objects/mouth_props/cigar_robusto.tscn)
- Original model: [GLB](../../../assets/models/props/mouth_collection/cigar_robusto.glb); [editable Blender source](../../../assets/models/props/mouth_collection/source/cigar_robusto.blend) (Git LFS; source is excluded from Godot import).
- Authored dimensions (X × Y × Z): 20.78 × 20.90 × 124.02 mm. The mesh stays at its authored origin with no placement correction.
- The GLB contains 30,240 triangles and 8 embedded images. The archive’s interactive scripts, effects and preview are not shipped.

After importing with Godot 4.7.2, run `godot --headless --path . --script res://tests/mouth_collection_wrapped_prop_smoke.gd` to check scene placement, mesh bounds, material assignments, and texture sizes. For visual acceptance, open the scene with the game’s Forward+ renderer and verify the prop at native scale.
