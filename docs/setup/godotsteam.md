# GodotSteam and Steam client setup

## Vendored GDExtension

GodotSteam is vendored in `addons/godotsteam/` and needs no separate
installation:

- **Version:** `4.23.2` (`godotsteam-4.23.2-gdextension-plugin-4.4.zip`)
- **Source:** <https://codeberg.org/godotsteam/godotsteam>
- **License:** MIT (see [`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md))
- **Included targets:** Windows `x86_64` and macOS universal only (**no Linux**
  binaries are included)

Do not replace the binaries under `addons/godotsteam/` without updating the
version, source, license, and platform matrix in
[`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md) and
[`docs/steam_multiplayer.md`](../steam_multiplayer.md), alongside a clean-build
verification.

## Steam client and development App ID

- **Offline mode** works without the Steam client running.
- **Online sessions** require the Steam client to be running and signed in.
- **Multi-machine tests** require separate Steam accounts on each machine.
- `project.godot` configures `[steam] app_id=480` (Valve's public Spacewar
  test ID) for local development only.

For two-machine test steps, follow [`docs/steam_multiplayer.md`](../steam_multiplayer.md).

## Windows temporary DLL copies

When reloading GDExtensions on Windows, the Godot editor may create
`~`-prefixed temporary DLL copies (such as `addons/**/~*.dll`). These are
editor artifacts, not source files, and should stay ignored by `.gitignore`.
