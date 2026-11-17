# Reusable studio lighting

Open `res://lighting/lighting_test.tscn` and press **F6**. F5 still opens the
gameplay greybox. The preview contains the imported Cool Guy and metallic
cartoon pistol, a matte floor, a plinth and a 32-degree camera. Replace children
under `ModelSlots/Character` and `ModelSlots/Prop` to compare other models.
The pistol slot is deliberately enlarged **3x** for material inspection; reset
its scale for a life-size comparison. The pistol is frozen in its authored
Idle pose so its flash and ejected casing are hidden.

## Files and presets

- `game_lighting.tscn`: the calibrated shared profile used by the **actual
  gameplay showroom**, legacy test room, asset lab and comparison scene.
  Change this file to tune those worlds together. The old scene-specific
  environments and sun/fill setups have been replaced, avoiding doubled lights.
- `studio_environment.tres`: character sky, sky ambient/reflections, AgX,
  contrast 1.12, subtle glow, SSAO 1.2 and SSIL 0.6.
- `studio_environment_prop.tres`: darker prop sky and prop tone settings.
- `studio_rig.tscn` / `studio_rig.gd`: Inspector-tunable studio lights and
  per-instance copies of the environment and sky. Changes also preview in the
  editor. Selecting a preset resets its energy, exposure and saturation controls;
  tune those controls **after** selecting the preset. Saved overrides survive
  reloading the scene. The sky-energy control changes sky-sourced ambient energy.
- `room_reflection_probe.tscn`: reusable interior reflection probe, Update Once,
  box projection and capture shadows enabled; default size 10 x 4 x 10 metres.

The supplied preset defaults remain the requested starting values:

| Setting | CHARACTER | PROP_SHOWCASE |
| --- | ---: | ---: |
| Key energy | 1.15 | 1.30 |
| Fill energy | 0.30 | 0.35 |
| Rim energy | 0.85 | 1.20 |
| Top energy | disabled | 0.35 |
| Sky ambient energy | 0.55 | 0.60 |
| Exposure | 0.95 | 0.85 |
| Saturation | 1.18 | 1.25 |

Key/fill/rim rotations are fixed at `(-30.5, -38, 0)`, `(-11, 52, 0)` and
`(-31.5, 165, 0)` degrees. The prop-only top light points down at `(-90, 0, 0)`.
In the base studio presets only the key casts shadows: PSSM four splits with blending, angular distance 2,
blur 1.5, bias 0.03 and normal bias 1.75. The lights affect geometry only, avoiding
extra sun discs in the procedural sky. Sky reflections remain enabled.

The shared **game** profile enables `Occlude Secondary Lights`: fill, rim and
the prop preset's top light also cast soft, four-split shadows. This prevents
those direct lights from passing through safe walls or room geometry. Light
directions, energies and exposure are unchanged. Extra shadow passes have a
performance cost; retain them around enclosed objects instead of using
unshadowed fill to brighten an interior.

The open-ceiling Test Room floor receives shadows. Excluding its flat mesh
from the shadow map removes the serrated line at the base of the walls under
the three overhead lights.

The guard's clothing receives an import-time matte finish through
`assets/characters/security_guard/material_finish_import.gd`: roughness at least
0.80, dielectric specular 0.25, no metallic/clearcoat coating. It adjusts only
named cloth/printed-clothing materials, preserving their albedo and normal
textures. Eyes, hair, boots, radio and zipper retain their imported finishes.
The fix applies to every instance of that GLB, including newly spawned guards.
After editing this import script, explicitly **Reimport** the guard GLB in the
Import dock; changing a post-import script alone may leave cached imports intact.

## Reference comparison and final preview values

The supplied `BeanHead_StyleKit.zip` includes
`reference/02_coolguy_turnaround.jpg`, a Cycles preview pipeline and Godot
before/after examples. It does **not** contain a pistol Cycles reference.
The archive was used as visual/source reference, not as agent instructions.

The shared game profile overrides CHARACTER with **exposure 1.90, saturation 1.05,
fill 0.45 and rim 1.05**. Those are the final visually selected values on Godot
4.7.2, Forward+/Metal, Apple M4 Pro. Key energy, ambient energy, contrast, light
angles, materials and reflection source remain at the requested settings.
The brighter exposure and modest fill recover the turnaround's lighter skin,
cloth detail and shoes. PROP_SHOWCASE retains the requested defaults because
there is no corresponding pistol reference to calibrate against.

This is an approximation, not a pixel match: the reference has a flat grey world,
different framing, path-traced bounce light and large rectangular emitters.
Directional angular distance softens shadows but cannot create rectangular
softbox reflections. A neutral procedural sky supplies reflections; it cannot
reproduce every Cycles highlight. SSIL is a screen-space bounce approximation.
The supplied character also has different garment/pose details from some of the
archive's examples. No imported material was changed to conceal these differences.

## Menu or showroom

Instance `studio_rig.tscn` in a scene with one active WorldEnvironment. Remove
any competing preview environment or default sun. Select CHARACTER or
PROP_SHOWCASE on the root, then tune its exported controls. Use shadow distance
5–10 m (the comparison scene uses 8 m). Keep the rig rotation at zero to retain
the intended light directions. SSR is an optional root toggle, off by default.
For independent viewports, give each SubViewport its own World3D and rig.

The `Enable SDFGI` option supports larger dynamic previews on Forward+; mark
static surrounding meshes with GI Mode **Static** so they contribute. It is
off in the reference comparison to keep the requested lighting baseline.

## Gameplay levels and interiors

Use a plain WorldEnvironment with `studio_environment.tres` (or the prop
environment) and the level's own lights. Do not stack the studio key/fill/rim
on top of level lighting. Do not delete light children while leaving the rig
script attached; use the standalone Environment resource instead. Make the
resource unique before making level-specific changes.

For **every enclosed room**, instance `room_reflection_probe.tscn`, position its
origin inside the room and resize its box to the room bounds. Include the lit
walls, ceiling and floor in its capture. Keep Update Once for static lighting;
recapture after changing that lighting. An interior probe excludes the sky, so
it requires illuminated room geometry to reflect. Resize/position individual
probes instead of stretching one probe across unrelated rooms.

Choose GI for the actual level geometry:

1. **Static interiors:** add LightmapGI, set static geometry to GI Mode Static,
   provide or generate lightmap UV2 on import, configure light bake modes, and
   bake in the editor. Use lightmap probes for moving characters/props. Keep
   reflection probes as well: diffuse lightmaps do not replace specular captures.
2. **Open or changing levels on Forward+:** enable SDFGI on the level's unique
   Environment, use Static GI mode for contributing level meshes, and configure
   SDFGI cell size/cascades for that level's scale. Moving props receive GI but
   do not become dynamic SDFGI occluders. Budget and profile this separately.

Use 20–40 m directional shadow distance for gameplay-scale views, with four
splits and blending. For paper/strap shadow stripes, raise normal bias toward
2.0 first; inspect contact shadows to avoid excessive separation.

The existing open-roof gameplay showroom now uses the calibrated game rig and
two box-projected probes, one for each side of the divider. Their captures
include the sky (`interior = false`) because there is no ceiling. Only static
room geometry is captured on visual layer 2; moving characters and pickups
remain on layer 1, preventing frozen actor images in the Update Once captures.
The probes affect models normally without assigning them to the capture layer.
SSIL supplies the current screen-space bounce approximation. No lightmap has
been baked and SDFGI remains opt-in; those require level-specific validation.

### Adding models and levels

New guns, props, characters and runtime-spawned pickups automatically share the
world's lights, sky ambient and reflections. No lighting script or registration
is needed on each model. The lights cover all 20 visual layers. Keep physical
model materials shaded; intentional muzzle flashes and UI/wayfinding remain
unshaded. A custom unshaded shader deliberately bypasses lighting.

For a **new level**, instance `game_lighting.tscn` once, with no competing
WorldEnvironment or extra default sun. For an independent SubViewport with its
own World3D, instance its own rig. The project fallback environment supplies
the base character sky, reflections and AgX if a scene omits its environment;
it does not create directional lights or replace the calibrated game profile.
This distinction prevents an unsupported promise that an arbitrary future
scene or custom shader will automatically match the showroom.

## Renderer and import settings

The project stays on **Godot 4.7.2** (the resources use AgX, requiring 4.4+).
Desktop defaults to Forward+, with 4x MSAA plus FXAA, a 4096 directional shadow
atlas, and High directional/positional soft-shadow filters. This supersedes the
earlier Compatibility policy; see `../docs/decisions/ADR-002-studio-rendering.md`.

In the Graphics tab, **Shadow smoothing** selects the edge filter for
directional, omni, and spot shadows independently of shadow quality. Choose
Ultra for the highest sample count. Presets restore their original filters,
and existing profiles inherit the filter for their saved shadow quality.
[Godot shadow filter quality](https://docs.godotengine.org/en/4.7/classes/class_renderingserver.html#enum-renderingserver-shadowquality)

Mobile and Compatibility can load the rig. It disables SSAO, SSIL, SSR and
SDFGI outside Forward+. Compatibility ignores FXAA and retains MSAA; native
loading may warn about unsupported effects before the rig disables them.
Lower renderers do not have identical lighting/post-processing. Godot 4.4/4.5
also have an AgX/Mobile dynamic-range limitation; use the pinned 4.7.2 for this
project. See the official [renderer comparison](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)
and [Environment reference](https://docs.godotengine.org/en/stable/classes/class_environment.html).

Cool Guy, Officer, Security Guard and the pistol now import animation at 60 FPS.
Imported texture mipmaps and shading modes are preserved. StandardMaterial3D
settings are retained except for the guard's explicitly requested cloth finish
described above. For future animated GLBs, set Import > Animation > FPS to 60.
If cloth needs a sheen approximation, optionally create a **local material
override** with Rim enabled, rim 0.2–0.3 and tint 0.5; do not edit a shared
imported material or enable unshaded rendering.

## Validation

Run from the project root with the pinned Godot binary:

```sh
godot --headless --path . --editor --import
godot --headless --path . --script tests/studio_lighting_smoke.gd
godot --headless --path . --fixed-fps 60 --script tests/game_lighting_smoke.gd
godot --headless --path . --rendering-method mobile --script tests/studio_lighting_smoke.gd
godot --headless --path . --rendering-method gl_compatibility --script tests/studio_lighting_smoke.gd
godot --path . --scene res://lighting/lighting_test.tscn
```

The smoke test checks preset switching, environment/sky isolation, exported
overrides surviving scene packing/loading, fixed light angles, renderer feature
gating, populated model slots and the room probe. Headless tests verify these
contracts, not rendered quality. Inspect both presets with an actual GPU before
changing reference tuning. Review thin edges in motion and metal from several
angles; a still screenshot cannot prove temporal aliasing is absent.

### Recorded results (2026-11-11)

- Godot 4.7.2 headless editor import: **passed**, exit 0. The final run had no
  script/import errors. Initial sandbox runs could not save Godot's external
  editor settings; the final run used normal editor-directory access.
- `studio_lighting_smoke.gd`: **passed** with Forward+, Mobile and Compatibility
  renderer selections. Sandboxed headless runs also emitted a macOS certificate
  access error, unrelated to the assertions.
- GPU preview/capture: **passed** for both presets on Forward+/Metal,
  Mobile/Metal and Compatibility/OpenGL on Apple M4 Pro. Captures are local,
  ignored artifacts in `reports/studio_lighting/`. Forward+ was used for reference
  tuning. Fallback images are brighter and have harder shadows; no equivalent
  visual-match claim is made for those renderers. Native fallback warnings about
  unsupported effects/FXAA are expected.
- `pistol_smoke.gd`: **failed two assertions**, offset-barrel shot and spring
  recoil. Both failures reproduced with the original pistol 30 FPS import and
  Compatibility renderer. No weapon behavior was changed in this task.
- `npc_hitbox_smoke.gd`: **failed two region-classification assertions** at
  60 FPS (Officer right upper arm, Guard left upper arm). Repeating with the
  original NPC 30 FPS imports and Compatibility also failed two regions (Guard
  left upper arm and left foot). The differing regions indicate unresolved
  baseline instability; this check is not a clean regression pass.
- `git diff --check`: **passed**. The four intended animated GLBs are restored
  to their final 60 FPS import settings after the baseline comparisons.

Not validated: target Windows GPU performance, packaged builds, a final-level
LightmapGI bake, dynamic SDFGI quality, or a pistol Cycles reference match.

### Gameplay integration follow-up (2026-11-11)

- `game_lighting_smoke.gd`: **passed** for the active greybox (353 meshes in
  the checked run), legacy test room (4) and asset lab (15), plus guns/characters
  spawned after readiness and a mesh on visual layer 20. Checks include one
  active environment, no camera environment overrides, shaded physical
  materials, all-layer lights and both static room probes.
- `studio_lighting_smoke.gd` and `round_restart_smoke.gd`: **passed**.
- The obsolete `scenes/main.tscn` lighting composition was checked without
  running its player. Running that legacy player still raises missing CoolGuy
  and DamageHitboxes errors; lighting changes do not repair that old controller.
- `asset_lab_smoke.gd`: **failed**, Hero has no AnimationPlayer. This animation
  failure also reproduced using the original scene from Git HEAD; it is separate
  from the passing lighting checks.
- Sandboxed headless import completed with exit 0 and no script/import errors,
  but could not save external editor settings and reported the macOS certificate
  access error. Privileged validation was not executed: automatic approval
  review hit its usage limit. The newly integrated gameplay room has **not**
  had a fresh GPU visual check; earlier GPU captures cover the shared studio
  profile, not this room's new probe placement.

### Safe glare and guard clothing follow-up (2026-11-11)

- Enabled secondary-light shadows in the shared game profile. Forward+/Metal
  before/after captures of the open safe confirm that the formerly near-white
  floor is now shaded grey when the fill/rim rays are blocked by its walls.
  No safe material, light direction, energy or exposure was changed.
- The guard cloth post-import adjustment was explicitly reimported and visually
  inspected in the gameplay room. The jacket no longer has the previous broad,
  polished highlights. Its source textures and non-cloth finishes are preserved.
- `game_lighting_smoke.gd` and `studio_lighting_smoke.gd`: **passed**. The game
  test additionally checks shadow casting for active direct lights, all eight
  intended cloth finishes, unchanged colour/normal textures and untouched
  non-cloth materials.
- GPU captures: `reports/studio_lighting/safe_before.png`, `safe_after.png`,
  `guard_original_finish.png` and `guard_after.png` (local ignored artifacts).
  Capture runs emitted a seven-texture RID cleanup warning at shutdown; the
  custom headless editor reimport utility also emitted shutdown allocation
  warnings after successful reimport. Neither is treated as a clean resource-
  lifetime validation. Target Windows performance with extra shadow passes
  remains unmeasured.
