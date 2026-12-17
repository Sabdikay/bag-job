# Godot 4.7.2 installation and import

## Required version and renderer

- **Engine:** Godot **4.7.2**, standard (GDScript) build
- **Renderer:** Forward+ on desktop (see [ADR-002](../decisions/ADR-002-studio-rendering.md));
  Mobile and Compatibility are reduced-feature options
- **Project version:** `0.2.0-dev`
- **Main scene:** `res://scenes/greybox_test_room.tscn`
- **Autoloads:** `GameSettings`, `SettingsMenu`
- **Blender import:** disabled (`import/blender/enabled=false` in
  `project.godot`)

Download Godot 4.7.2 from <https://godotengine.org/download/>. On macOS, you can
also install via Homebrew and verify the installed version matches 4.7.2:

```sh
brew install --cask godot
```

> **Note:** The team has also used the Steam build of Godot, and older docs
> reference a Godot 4.4.1 "Catalina fallback" used only for partial local
> checks. Neither is a substitute for Godot 4.7.2: the Steam 4.7.2 binary fails
> on older macOS Metal setups (see [troubleshooting](troubleshooting.md)), and
> 4.4.1 cannot certify the GDExtension.

## Importing and running the project

1. Open Godot **4.7.2**.
2. Click **Import** in the Project Manager.
3. Select this repository's `project.godot` file.
4. Click **Import & Edit**.
5. Press **F5** to run the main scene (`res://scenes/greybox_test_room.tscn`).

To run a headless import from the command line:

```sh
godot --headless --path . --editor --quit
```

`.godot/` is a generated local cache and is gitignored. Deleting `.godot/`
forces a clean re-import on next launch.

## Putting `godot` on PATH

If `godot` is not on your shell `PATH`, invoke the full executable path
directly (on macOS, typically `/Applications/Godot.app/Contents/MacOS/Godot`)
or symlink/alias it into a directory on your `PATH`, for example on macOS:

```sh
ln -s /Applications/Godot.app/Contents/MacOS/Godot /usr/local/bin/godot
```

Verify with `godot --version`.
