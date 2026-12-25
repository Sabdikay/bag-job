# Mara — isolated character asset

Instance [the reusable character](../../../scenes/characters/mara.tscn) for the rigged model only. Its wrapper has feet at the origin, unit scale and Godot's −Z forward; the model child turns the original +Z visual around without modifying the GLB. The prop GLBs can also be instanced independently.

To review the arrangement, open [the garage scene](../../../scenes/characters/previews/mara_garage.tscn) and run the current scene (F6). It stages Mara with her car, a camera, the original demo's visual setting and lighting, and the `UnderHood` loop. This scene is opt-in: no main-scene edits, input, collision or gameplay integration. To preview other clips, select the model's AnimationPlayer in the inspector.

## Source and imports

Original work supplied by [Sabdikay](https://github.com/Sabdikay) for [issue #33](https://github.com/k1lst1x/bag-job/issues/33), for inclusion under the project’s MIT license. Source archive: `Mara_Godot.zip`, SHA-256 `d2dac2d5e773c20e32cc2f332ebea499aac7c23925d4fcbe532a35f6b1bfb360`. The GLBs and editable Blender files in [the asset folder](../../../assets/models/characters/mara/) are byte-for-byte copies of the archive’s `model/` files, tracked with Git LFS. The editable source folder is excluded from Godot import. All GLB image data is embedded; no standalone PNG copies are needed. The wrapper, scene layout and import paths adapt the archive to this project. The second project, original gameplay scripts, build tools, preview video and image sheets are not part of the integration.

| GLB | Source triangles | Embedded images |
| --- | ---: | ---: |
| `mara.glb` | 273,888 | 17 |
| `garage_car.glb` | 290,824 | 4 |

**Rig:** 57 joints, 14 skinned meshes, 13 clips. In Godot, the `_loop` source suffix becomes a looping animation. Imported names: `Flee`, `HandsUp`, `HitReact`, `Idle`, `KickTire`, `Talk`, `ThumbsUp`, `UnderHood`, `Walk`, `Wave`, `WheelWrench`, `WipeHands`, `WrenchFlip`. No collision, AI, dialogue or interaction behavior is attached.

**Checking:** after importing the project, run `godot --headless --path . --script res://tests/character_asset_smoke.gd`. It checks rig and skin bindings, ticks every clip, inspects material textures and opens the preview. Godot 4.7.2 imported the original tightly packed GLB buffers with byte-stride warnings. These are source mesh counts before generated LODs; confirm actual visual quality, target hardware performance and the full game in Forward+ before merging.
