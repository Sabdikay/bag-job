# BAG JOB setup guides

Follow these guides in order for a clean local setup:

1. [Cloning the repository](clone.md) — full clone, sparse docs-only clone, and
   branching workflow.
2. [Git LFS and large assets](git_lfs.md) — current `.gitattributes` rules,
   installing Git LFS, and recording asset licenses.
3. [Godot 4.7.2 installation and import](godot.md) — downloading the pinned
   editor, importing `project.godot`, and putting `godot` on `PATH`.
4. [GodotSteam and Steam client](godotsteam.md) — vendored GDExtension details,
   supported platforms, and local Steam requirements.
5. [Running headless and smoke tests](running_tests.md) — executing `tests/`
   scripts and checking diffs before committing.
6. [Asset and audio build scripts](asset_scripts.md) — running Blender `bpy`
   model scripts and Python 3 audio generators.
7. [Troubleshooting](troubleshooting.md) — common macOS, Windows, Linux, Steam,
   and import-cache issues.

## Related docs

- [Contributing](../../CONTRIBUTING.md)
- [Test plan](../test_plan.md)
- [Steam multiplayer](../steam_multiplayer.md)
