# Jewelry stand in Grey Test Room

Run the configured main scene (`scenes/greybox_test_room.tscn`) with F5 in
Godot 4.7.2. Take the blue Route B through the narrow doorway, then look left.
The stand occupies the previously empty `Props/NearDisplay` at `(2.2, 1, -1.6)`.
Existing plinths, placeholders, routes and room geometry are unchanged.

## Assets and measured placement

The six user-supplied GLBs were copied unchanged from `D:\New Folder\` to
`assets/models/jewelry/`. The actual filenames are `stand.glb`, `ring.glb`
(gold), `silver ring.glb`, `ring with saphire.glb`, `ring with rubin.glb` and
`ring with emerald.glb`. All materials are embedded; no textures or addons
are required. Imported materials are not overridden.

`scenes/objects/jewelry_stand.tscn` wraps the stand. Its origin is the centre
of its bottom, so placing it at y = 1 rests it directly on the 1 m plinth.
`Tray` applies a uniform 0.45 scale and a 0.0945 m vertical offset to the
original GLB. Final dimensions are 1.647 x 0.189 x 1.602 m. Five unscaled
box collision shapes describe the base and four rails, leaving the recess open.

The slot markers use **source GLB coordinates** under `Tray/Slots`. They were
measured from the twelve individual `Cube.001`–`Cube.012` meshes, rather than
estimated from the stand's bounding box. Each slit is 0.34 wide and 0.04 deep.

| Markers, left to right | Source meshes, left to right | Local x values | Local z |
| --- | --- | --- | --- |
| RingSlot_01–04 | Cube.001–Cube.004 | -0.8, -0.3, 0.2, 0.7 | 0.815 |
| RingSlot_05–08 | Cube.005–Cube.008 | -0.8, -0.3, 0.2, 0.7 | 0.165 |
| RingSlot_09–12 | Cube.012, Cube.011, Cube.010, Cube.009 | -0.8, -0.3, 0.2, 0.7 | -0.485 |

All markers have local y = -0.08435784, the measured velvet surface. The
slit mesh origins are lower, at y = -0.112; their upper faces sit close to
the velvet. The marker represents the insertion surface, not the cube pivot.

The five wrapper scenes in `scenes/objects/rings/` preserve the imported
materials and provide model-specific mounting transforms. Inspection found
that these five exports already share an XY hoop plane, a hoop centre at the
origin and a gem direction of +Y. They therefore use the same calibrated
transform: uniform scale 0.18, rotation X = -20 degrees, translation
`(0, 0.045, -0.01552)` relative to the slot. This centres the surface crossing in the
slit, embeds the lower third of the hoop about 47 mm below the velvet in world units, and keeps gems
upright and visible from the south (+Z). Hoop diameter is about 0.143 m in
world units, appropriate to this enlarged greybox display. Triangle crossings
at the dark rectangle's top stay within its 0.34 x 0.04 footprint; the hidden
arc continues into the padding with about 10 mm clearance above the case bottom.
This seating was lowered and leaned further on 2026-11-03.

Do not centre gem models using their complete AABB: the stone shifts that
centre relative to the hoop. For a new export with a different pivot or axes,
adjust its wrapper around the hoop's mounting point instead of changing slots.

## Reusable randomizer

`scripts/presentation/slot_content_randomizer.gd` belongs to `Tray/Slots`.
Its direct `Marker3D` children are the available positions. `_ready()` calls
`regenerate()` with a fresh random seed, filling all twelve positions by default.
Each slot receives one wrapper instance. Regeneration frees only previously
generated instances before adding replacements; markers remain intact.

For each slot the component selects a model by weight. Already-filled
neighbours within `neighbour_distance` are excluded where another enabled
model is available. The default 0.66 source units includes horizontal (0.5)
and vertical (0.65) neighbours, without excluding diagonals. If the palette
cannot avoid a repeated neighbour, it still fills the slot.

Inspector/API controls:

- `model_scenes`: append another normalized wrapper to extend the palette.
- `model_weights`: weights in palette order; omitted entries mean 1, and
  non-positive entries disable a model. Neighbour avoidance conditions these
  weights, so they are relative preferences rather than exact final percentages.
- `filled_slot_count`: fills the first N markers in scene order, bounded by
  available positions; zero empties the display.
- `neighbour_distance`: local spacing threshold; zero allows neighbouring repeats.
- `regenerate()`: new random layout; `regenerate(42)` reproduces a layout.
- `get_selection()`: palette index per marker; -1 means empty. Returns a copy.

Separate room instances draw independently; an identical combination is
theoretically possible. No persistent history is needed for this preview.

The rings are decorative, without pickup, price, rarity or individual physics.
This component does not spawn authoritative loot or implement networking.
If the display later becomes collectible loot, the host must choose and
replicate its contents through the existing authority boundary.

## Acceptance and verification

- F5 loads the stand on the existing near plinth with original materials.
- Exactly twelve named slots each match one original GLB slit.
- Every variant fits every slit, with the bottom slightly embedded, the top
  visible, and no intersection with neighbouring rings or the wooden frame.
- Repeated generation replaces content immediately without accumulating nodes.
- All five variants participate; direct neighbours differ when alternatives exist.
- Fresh room creation draws a new layout; explicit seeds are reproducible.
- The player can approach the display and both existing routes remain clear.

Run from the repository root, substituting your Godot executable:

```powershell
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/jewelry_stand_smoke.gd
godot --headless --path . --script res://tests/greybox_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/brilliant_interaction_smoke.gd
# Optional screenshots from the actual room, using the configured player eye height:
New-Item -ItemType Directory -Force reports/jewelry | Out-Null
godot --path . --script res://tests/jewelry_stand_smoke.gd -- --capture
```

The jewelry test compares markers to imported slit meshes, tests every model
at every marker using actual vertices, checks preserved material counts,
checks forty generated layouts for occupancy, adjacency and overlapping bounds,
and ray-tests the stand's real base/rail collisions. It also checks weighting,
fill limits, cleanup, fresh instances and seeded replay. Initial unseeded
room selections are printed for comparison across separate process launches.
Graphical captures go to the ignored `reports/jewelry/` directory.

For a manual check, walk through Route B, inspect all three rows from the
front and above, and restart the scene twice. The static stand should block
the player and support physical objects; rings themselves have no interaction.

## Verification record — 2026-11-02

Verified on Windows with `4.7.2.stable.steam.ed1daf0bf`, Compatibility / OpenGL
3.3, NVIDIA GeForce RTX 4070 SUPER. The unchanged Steam executable was copied
to the ignored `reports/godot-runtime/godot.exe` with self-contained editor
data so the editor did not need writes outside the workspace. `APPDATA` was
set to `D:\Project\bag-job\reports\godot-profile` for these processes.

The following invocations completed with exit code 0, using that executable
from the repository root (each also had an absolute `--log-file` under
`reports/jewelry/`):

```text
--headless --path . --editor --quit
--headless --path . --script res://tests/jewelry_stand_smoke.gd
--path . --script res://tests/jewelry_stand_smoke.gd -- --capture
--headless --path . --script res://tests/greybox_smoke.gd
--headless --path . --fixed-fps 60 --script res://tests/brilliant_interaction_smoke.gd
--path . --fixed-fps 60 --quit-after 120
```

The jewelry test passed twice in separate headless processes, producing
initial selections `[3, 4, 0, 4, 2, 0, 3, 2, 3, 2, 4, 3]` and
`[1, 2, 4, 1, 0, 3, 0, 2, 4, 1, 4, 1]`. The graphical jewelry test also passed;
its three captures were visually inspected, including all five ring materials
with capture seed 42. Final import and runtime logs contain no errors or warnings.
SHA-256 comparison confirmed that all six copied GLBs match their supplied
originals. `git diff --check` passed.

Navigation clearance is covered by the existing actual-player-capsule sweeps;
the changed display was inspected from eye height and the Route B approach.
No packaged build or multiplayer session was tested. This feature is local
decoration and adds no networking behaviour.

## Seating adjustment — 2026-11-03

All five wrappers now lean 20 degrees from vertical and bury the lower third of the hoop
about 47 mm into the velvet. The existing geometry check additionally tests
triangle-edge crossings at the top of the dark rectangles, so the entire
surface opening stays inside each slit rather than just sampled vertices.
The hidden lower arc is checked against the case bottom and inner frame bounds.
Headless import, `jewelry_stand_smoke.gd` in headless and graphical capture
modes, and `git diff --check` passed. All three captures were inspected;
eye-level captures now use the current player's configured camera height.
