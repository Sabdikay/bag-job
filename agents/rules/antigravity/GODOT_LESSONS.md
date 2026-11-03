# Godot lessons for BAG JOB

Source analysed: "10 Things I Wish I Knew Before Starting a Large Godot Project (Cost Me Months)" — FAT Earth Studios, published 2026-03-07, 15:40. https://www.youtube.com/watch?v=zLdTvkLsmgA
Analysed from the published description, chapter list and transcript (not by watching the picture). The video is about a **2D** Mega Man-style platformer in Godot 4; the rules below translate each lesson to BAG JOB (3D, first-person, co-op). Lines marked BAG JOB are our project decisions, not claims from the video.

| # | Video lesson | What it means for BAG JOB |
|---|---|---|
| 1 | Don't blindly trust tutorials; understand *why* something works. | Treat tutorials and AI output as drafts. Every merged change must be explainable by a human on the team. Check docs for **our pinned Godot version**. |
| 2 | Sprite2D `offset` vs `position`: position moves children (markers), offset only moves the art. "Position is game truth, offset is animation fiction." | BAG JOB: move/animate the **visual mesh child**, never the node that owns handles, `Marker3D` grab points, raycasts or collision. Keep handle markers on the gameplay node. |
| 3 | Add a debug "god mode" early (noclip, speed, no damage); it took ~20 minutes and saved huge time. | BAG JOB: add a debug-only menu/keys early: noclip/fly, teleport to safe/extraction, respawn safe, restart run, slow-motion, show handle owners and carry state on screen. Strip or disable in release exports. |
| 4 | **Never flip physics by negative scaling** a parent; collisions, raycasts and areas silently break while debug shapes look right. "Never let visual convenience dictate physics truth." | BAG JOB: no negative or non-uniform scale on bodies, collision shapes, areas, raycasts. Size collision by editing the shape resource. Mirror only visual meshes. |
| 5 | `preload` behaves like a held reference; preloading big scenes from a node that never leaves the tree keeps the whole chain in memory. | BAG JOB: don't preload levels/menus from autoloads or the main scene. Preload only small, always-used scenes close to their user (e.g. the safe preloads its own effects). Load levels on demand. |
| 6 | Enemies placed in a level act before the player arrives; use `VisibleOnScreenNotifier2D`/`Enabler2D` or a custom spawner. | BAG JOB (later, police): spawn police from **spawner/entry points controlled by the host director**, not pre-placed active enemies. 3D notifier/enabler nodes exist, but visibility differs per client — never use one client's screen visibility for authoritative host logic. |
| 7 | Decide resolution/scaling settings early (critical for pixel art). | BAG JOB: decide window/stretch defaults, FOV, UI scaling at 1080p and 720p now; test the HUD and "Press E" prompt at both. Pixel-art integer scaling advice does not apply directly to our 3D game. |
| 8 | Use static typing; enable the *Untyped Declaration* warning (Project Settings → Debug → GDScript, Advanced Settings on). | BAG JOB: typed GDScript required. Enable the warning (team decision whether Warn or Error). Fix warnings in files you touch only. |
| 9 | Use Git; commit the moment something works; diff against the last good state. | BAG JOB: small branches, commit every working step, PR review. Never let an agent hold many uncommitted changes. |
| 10 | Quick tips: global time scale for debugging, control mouse cursor visibility, Alt+right-click to pick overlapping objects, MSDF for blurry fonts, favourite scenes, colour folders, **limit FPS** (editor/debug can run uncapped and heat the PC). | BAG JOB: time-scale key in debug menu; mouse capture on play / release on Esc; set a max FPS and test with V-Sync settings; MSDF on UI fonts if blurry. |

## Additional project rules from official Godot docs
- Scenes should have no external dependencies where possible; parents inject what children need. Signals for responding to events, by convention past-tense names.
- Typed GDScript lets the editor detect more errors before running.
- In RPCs, `multiplayer.get_remote_sender_id()` gives the real sender; use it for authority checks.

## Not yet covered
Only one video was supplied and analysed. Add further videos/articles here with title, author, date, link and the BAG JOB translation, marking anything unverified.
