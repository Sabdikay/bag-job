# Random necklace in the greybox room

Press F5 in Godot 4.7.2. Take the blue Route B through the narrow doorway,
then turn right toward `Props/EastDisplay`. The former blue `ValuableB`
placeholder is replaced by one necklace at `(7.7, 1, -3.6)`.

Each room creation independently selects one of four equally weighted variants:
emerald, diamond, ruby or sapphire. Consecutive launches may choose the same
variant. The necklace is decorative, like the rings; pickup and physics are
currently provided by the separate diamond on the middle display.

## Assets and placement

The four supplied `chain_*.glb` files are copied unchanged into
`assets/models/jewelry/necklaces/`. The original ruby filename is
`chain_rubin.glb`. Materials remain embedded and unchanged. Each export has
15,256 triangles, two assigned materials and no textures or animations;
the 20-triangle `Cutter` is a modelling helper hidden by each wrapper.
The visible necklace has 15,236 triangles.

The four scenes in `scenes/objects/necklaces/` normalize their shared geometry:

- Uniform model scale: `0.5`.
- Rotation X: `-90.77445` degrees, laying the necklace face up with the pendant
  pointing south toward the player's approach.
- Model offset: `(-0.000604, 0.0217879, -0.1488733)`.
- Visible bounds: approximately `0.740 x 0.059 x 1.195` metres (X, Y, Z).

The footprint is centred on the existing 2.4 x 2 m plinth. The slight tilt
accounts for the pendant being thicker than the links: both its underside
and the lowest chain links sit 1 mm above the support, avoiding penetration
and a visibly suspended chain. Original GLB pivots and files remain intact.

## Composition and checks

`scenes/objects/necklace_display.tscn` reuses
`scripts/presentation/slot_content_randomizer.gd` with one `NecklaceSlot`,
four wrapper scenes, `filled_slot_count = 1` and equal default weights.
`regenerate()` replaces the current necklace; `regenerate(42)` allows a
reproducible selection for inspection. Selection is local decoration and
does not create networked loot.

Acceptance criteria:

- The configured main room immediately contains exactly one of the four variants.
- All four can be selected, with equal weights and a fresh random draw on room creation.
- Every variant fits the plinth, faces up, preserves its gemstone colour and
  seats both the chain and pendant at the support surface.
- Regeneration replaces the previous model without accumulating instances.
- Existing ring display, player routes and diamond interactions still work.

Run from the project root with the Godot 4.7.2 executable:

```powershell
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/necklace_display_smoke.gd
godot --headless --path . --script res://tests/jewelry_stand_smoke.gd
godot --headless --path . --script res://tests/greybox_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/brilliant_interaction_smoke.gd
godot --path . --script res://tests/necklace_display_smoke.gd -- --capture
```

The necklace check inspects all four models using actual visible vertices,
measures fit and contact against the existing plinth, checks the hidden helper
and preserved materials, and checks occupancy across 64 generated layouts.
Graphical mode saves four closeups, a player-eye view and a Route B approach
under the ignored `reports/necklaces/` directory.

## Verification record — 2026-11-03

Verified with `4.7.2.stable.steam.ed1daf0bf` using the existing workspace-local
`reports/godot-runtime/godot.exe` and `APPDATA` set to
`D:\Project\bag-job\reports\godot-profile`. All six invocations listed above
completed with exit code 0, as did the graphical main scene with
`--path . --fixed-fps 60 --quit-after 120`. Final import and runtime logs have
no errors or warnings. All four closeups, the player-eye view and the approach
were visually inspected. SHA-256 checks confirm all four GLBs match the supplied
originals. `git diff --check` passed. No multiplayer or packaged build was tested;
the change adds local decoration using the existing presentation component.
