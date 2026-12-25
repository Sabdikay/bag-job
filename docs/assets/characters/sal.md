# Sal — isolated character asset

Instance [the reusable character](../../../scenes/characters/sal.tscn) for the rigged model only. Its wrapper has feet at the origin, unit scale and Godot's −Z forward; the model child turns the original +Z visual around without modifying the GLB. The prop GLBs can also be instanced independently.

To review the arrangement, open [the street scene](../../../scenes/characters/previews/sal_street.tscn) and run the current scene (F6). It stages Sal with his cart and the hot dog, a camera, the original demo's visual setting and lighting, and the `Grill` loop. This scene is opt-in: no main-scene edits, input, collision or gameplay integration. To preview other clips, select the model's AnimationPlayer in the inspector.

## Source and imports

Original work supplied by [Sabdikay](https://github.com/Sabdikay) for [issue #34](https://github.com/k1lst1x/bag-job/issues/34), for inclusion under the project’s MIT license. Source archive: `Sal_Godot.zip`, SHA-256 `53dd4c6c17e70f62fb9623dc66db4971b07f26ee5d86c8ae0caa69479a4b93b3`. The GLBs and editable Blender files in [the asset folder](../../../assets/models/characters/sal/) are byte-for-byte copies of the archive’s `model/` files, tracked with Git LFS. The editable source folder is excluded from Godot import. All GLB image data is embedded; no standalone PNG copies are needed. The wrapper, scene layout and import paths adapt the archive to this project. The second project, original gameplay scripts, build tools, preview video and image sheets are not part of the integration.

| GLB | Source triangles | Embedded images |
| --- | ---: | ---: |
| `sal.glb` | 324,294 | 18 |
| `cart.glb` | 15,724 | 3 |
| `hotdog.glb` | 1,744 | 0 |

**Rig:** 60 joints, 17 skinned meshes, 14 clips. In Godot, the `_loop` source suffix becomes a looping animation. Imported names: `CallOut`, `Flee`, `Grill`, `HandsUp`, `HitReact`, `Idle`, `SauceDog`, `Serve`, `ShakeFist`, `TakeMoney`, `Talk`, `Walk`, `Wave`, `WipeCounter`. No collision, AI, dialogue or interaction behavior is attached.

**Checking:** after importing the project, run `godot --headless --path . --script res://tests/character_asset_smoke.gd`. It checks rig and skin bindings, ticks every clip, inspects material textures and opens the preview. Godot 4.7.2 imported the original tightly packed GLB buffers with byte-stride warnings. These are source mesh counts before generated LODs; confirm actual visual quality, target hardware performance and the full game in Forward+ before merging.
