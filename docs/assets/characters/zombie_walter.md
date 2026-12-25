# Zombie Walter

Office worker visual for [issue #35](https://github.com/k1lst1x/bag-job/issues/35). Instance [the reusable scene](../../../scenes/characters/zombies/zombie_walter.tscn); the wrapper preserves the authored scale, origin and skeleton and does not start an animation. It adds no enemy logic, collision or damage behavior.

- Source: `Zombie_Walter.zip`, created by [Sabdikay](https://github.com/Sabdikay) and contributed for use under BAG JOB’s MIT license.
- [Runtime model](../../../assets/models/characters/zombies/collection/zombie_walter.glb) and [editable Blender source](../../../assets/models/characters/zombies/collection/source/zombie_walter.blend) are the original archive bytes, stored with Git LFS. Godot ignores the source directory. All 41 GLB images are embedded; no demo scripts, project files or duplicate texture pack are required.
- Model: 72,362 triangles, 13 skinned mesh nodes, 21 materials and 56 joints.
- Authored clips: `Attack`, `Bite`, `Crawl_loop`, `DeathBack`, `DeathFront`, `HitReact`, `Idle_loop`, `Rise`, `Run_loop`, `Scream`, `Walk_loop`.

Godot consumes the `_loop` suffix during import: play `Crawl`, `Idle`, `Run` or `Walk` to use those looping clips. Other clip names are unchanged.

After importing the project with Godot 4.7.2, run the visual-resource check:

```sh
godot --headless --path . --script res://tests/zombie_visual_smoke.gd -- zombie_walter
```
