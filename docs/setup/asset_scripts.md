# Asset and audio build scripts

The repository includes Python scripts to regenerate 3D weapon/character
models in Blender and synthesize procedural WAV audio effects.

## Blender model scripts (`bpy`)

Blender Python scripts (`import bpy`) live under:

- `assets/weapons/*/build_*.py` (for example `mp5`, `hk416`, `m1911`,
  `kriss_vector`, `beretta_92fs`, `desert_eagle`)
- `scripts/tools/build_zombie_assets.py`

Run a model script headless with Blender (the Blender version is not pinned in
the repository):

```sh
blender --background --python <script>
```

Because `project.godot` sets `import/blender/enabled=false`, Godot does not
import `.blend` files directly—commit the exported `.glb` files instead.

## Procedural audio scripts (Python 3)

The audio generators use only the Python 3 standard library (`wave`, `math`,
`random`, `struct`, `array`) and do not require Blender:

- `assets/weapons/aa12/source/build_audio.py`
- `assets/weapons/remington_870/source/build_audio.py`
- `scripts/tools/build_zombie_audio.py`

Run them with `python3`:

```sh
python3 <script>
```
