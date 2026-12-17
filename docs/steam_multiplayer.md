# Steam multiplayer prototype

## Architecture

BAG JOB uses a Steam friends-only lobby and a listen server. The player who
creates the lobby is both a player and the authoritative server; no dedicated
server is required for the prototype. Steam provides lobby discovery,
invitations and peer transport. Host migration is intentionally unsupported:
if the host leaves, the session ends.

The session currently supports four peers. Clients send input and interaction
intent; the host owns player movement, item interactions, throws, safe motion
and replicated world transforms. A client-supplied peer ID is never accepted.

## Dependency

- GodotSteam GDExtension 4.23.2, pinned in `addons/godotsteam/`
- Windows x86_64 and macOS universal runtime libraries only
- Official 4.4+ GDExtension build, used with the project's Godot 4.7.2 target
- MIT license; see `THIRD_PARTY_NOTICES.md`
- Local setup and troubleshooting: [setup/godotsteam.md](setup/godotsteam.md)

Do not replace the binaries without updating the version, source, license,
platform matrix and a clean-build verification in the same change.

## Development App ID

`project.godot` uses Valve's public Spacewar test App ID `480`. It is only for
local development. Before any external playtest or Steam release, replace it
with the BAG JOB App ID assigned in Steamworks and configure the matching
depots, launch options and store permissions. An App ID is public configuration,
not a secret.

## Two-machine test

Both players need the same commit/build, Steam running, separate Steam
accounts, and a Godot 4.7-compatible build. Source code alone is not enough if
the machines use different engine or extension versions.

1. Export identical debug builds for both machines.
2. Start Steam and launch each build while signed into a separate account.
3. On machine A, choose **Host Steam lobby** and then **Invite Steam friends**.
4. On machine B, accept the invitation, or choose **Find lobbies** and
   **Join selected**.
5. Verify both players can move, disconnect and reconnect; then test diamond
   pickup/drop/throw and safe interaction from both roles.
6. Repeat with roles reversed and record commit, OS, build and results in
   `docs/playtest_log.md`.

## Current verification boundary

Offline scene startup and script parsing are covered locally. A real Steam
session has not yet been certified because it requires two Steam accounts,
two machines and the target Godot 4.7 runtime. Until that test passes, this is
a session implementation candidate, not a completed multiplayer milestone.

