# Greybox test room 01

Open `project.godot` with Godot 4.7 (the repository's current engine version),
then press **F6** with `scenes/greybox_test_room.tscn` open, or **F5** to run
the configured main scene.

This is a local level and scale test. The safe, valuables and extraction
marking are static placeholders. Carrying, scoring, extraction detection
and multiplayer are separate tasks.

## Layout and scale

- One Godot unit represents one metre.
- Interior: 24 m wide, 20 m deep; walls are 3.6 m tall.
- Start bay is in the south; the showroom and safe are in the north.
- Route A on the west is a 3.0 m wide doorway and a longer clear approach.
- Route B on the east is a 1.4 m wide doorway and a short approach.
- Both doorways are 2.4 m high.
- Safe body: 1.8 m wide, 2.0 m high, 1.4 m deep. Its side handles bring
  the total width to 2.4 m. It is fixed in place for this task.
- The marked extraction pad is 4 m by 3 m.
- Player capsule: 0.6 m diameter, 1.8 m tall; eye height: 1.6 m.
- The floor grid marks 1 m intervals. Coloured strips are route guides.

All level geometry is saved as ordinary scene nodes with box meshes and
matching box collision shapes. Edit the `Geometry`, `Props` and `Wayfinding`
groups in the scene tree. The room has an open ceiling for inspection.
`OverviewCamera` provides an optional editor preview of the whole layout;
the player camera is active when running the scene.
The player has an opaque blue body and legs, plus simple hands attached to
the first-person camera so they remain visible while looking around.

## Controls

| Input | Action |
| --- | --- |
| W / A / S / D | Walk |
| Mouse | Look |
| Shift | Sprint |
| Space | Jump |
| R | Return to the start |
| E | Interact with the object under the crosshair |
| Esc | Release the mouse |
| Left click | Capture the mouse again |

Movement keys use physical key positions, so the same positions work with
Russian and English keyboard layouts. When the interaction ray hits the safe
or another interactable object, the local player's camera shows a `Press E to
interact` prompt. Remote player instances do not capture input or activate a
camera.

## Manual walkthrough

1. Run the scene. Confirm that the player starts on the floor inside the
   extraction pad, with the two route signs ahead.
2. Follow the amber Route A through the 3 m doorway to the safe.
3. Return through the blue Route B. Confirm that the player fits through
   the 1.4 m doorway and cannot walk through its sides or lintel.
4. Walk against the perimeter walls, divider, display plinths and safe.
   Confirm that they block movement and that the floor has no holes.
5. Check the size of the safe and its handles from eye level. These are
   clearance references for a later two-player carrying task.
6. Press R, then Esc and left click. Confirm reset and mouse capture work.

## Automated checks

Using your Godot executable in place of `godot` if it is not in PATH:

```powershell
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/greybox_smoke.gd
```

The smoke check loads the main scene, lets the player settle, checks input
bindings, checks both doorway clearances and lintels, verifies representative
solid obstacles, and checks that resetting restores the start transform.
