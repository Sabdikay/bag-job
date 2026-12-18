# Troubleshooting

## Steam Godot 4.7.2 fails on macOS before project load

As noted in [`docs/test_plan.md`](../test_plan.md), the Steam Godot 4.7.2
binary can fail before project load on older macOS systems whose Metal framework
lacks `_MTLCommandBufferEncoderInfoErrorKey`.

- Use the standard Godot 4.7.2 build from <https://godotengine.org/download/> on
  a supported OS, or run runtime verification on another supported machine.
- Older docs mention a Godot 4.4.1 "Catalina fallback" for partial offline
  checks, but it cannot certify the GodotSteam GDExtension.

## `godot` command not found

If `godot` is not on your shell `PATH`, run the full executable path directly
(on macOS, `/Applications/Godot.app/Contents/MacOS/Godot`) or add a symlink on
`PATH`. See [Putting `godot` on PATH](godot.md#putting-godot-on-path).

## Steam is not running or not signed in

Offline play and local smoke tests work without Steam running. Online lobby
hosting, invites, and joining require the Steam client to be running and signed
in (with separate Steam accounts for multi-machine tests).

## Linux has no GodotSteam binaries

`addons/godotsteam/` currently bundles Windows `x86_64` and macOS universal
libraries only. Linux GodotSteam libraries are not included in the repository.

## Forward+ performance or GPU issues

Desktop rendering uses **Forward+** ([ADR-002](../decisions/ADR-002-studio-rendering.md)),
which requires stronger graphics hardware than Compatibility. On lower-end
GPUs, **Mobile** and **Compatibility** remain reduced-feature rendering options.

## Stale or broken import cache

`.godot/` is a local generated cache. If scenes or resources fail to load after
pulling changes, close Godot, delete `.godot/`, and re-import the project
(or run `godot --headless --path . --editor --quit`).

## Windows `~*.dll` files appear in `git status`

Reloading GDExtensions in the Windows Godot editor can leave `~`-prefixed
temporary DLL copies under `addons/`. They are editor artifacts and are
ignored by `.gitignore` (`addons/**/~*.dll`).
