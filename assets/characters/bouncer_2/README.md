# Bouncer 2: "bean-head" style, 6', for Godot 4.x

The Bouncer's colleague, so the premium-store door has a two-man team. He wears the same uniform as the first Bouncer: a dark tailored suit, a white shirt, a slim black tie and an earpiece. He has a different face and haircut so the two never read as clones. He has no brand logos anywhere.

He is the same build as the first Bouncer, **1.82 m (6')** to the top of his flat-top. He has exactly the same head and face size as the rest of the cast, and the same skeleton, so they share animations and retargeting.

## Files

| File | Purpose |
|---|---|
| `bouncer2.glb` | **Main Godot asset.** Skinned character, 55-bone humanoid skeleton, embedded textures, 6 animations |
| `bouncer2.blend` | Editable Blender project (all textures packed) |
| `previews/bouncer2_hero.png` | Hero render, arms crossed |
| `previews/bouncers_pair.jpg` | Next to the first Bouncer, front and ¾ |
| `previews/bouncer2_animations.jpg` | One frame from each of the 6 animations |
| `previews/bouncer2_turnaround.jpg` | T-pose front, ¾, side and back |
| `previews/bouncer2_closeups.jpg` | Head close-ups: front, ¾, side, back |
| `previews/bouncer2_in_godot.jpg` | Rendered **inside Godot 4.5.1**: every animation, the head, and both bouncers together |
| `textures/` | The generated texture maps (also embedded in the .glb and packed in the .blend) |
| `source/bouncer2_build.py` | Reproducible build for this character |
| `source/bouncer2_anim.py` | Animations and skin-weight post-processing for the suit |
| `source/bouncer2_ik.py`, `bouncer2_ik_extra.py` | Numeric solvers for the arm poses (clasp and stop; arms crossed and earpiece) |
| `source/style_core.py`, `tex_gen.py`, `rig_and_export.py` | Shared style core, texture generator, rig/skin/export |
| `source/render_preview.py`, `render_lineup.py` | Preview renderers |

## Design

- **Head:** the cast's pill head with fair skin.
  - Sandy-blond **flat-top crew cut**: cut flat and square on top, standing a touch higher at the front, with clipper-short sides and back and a squared nape.
  - Heavy, straight brows a shade darker than his hair.
  - A straighter, narrower nose than the first Bouncer's.
  - Clean-shaven, with a flat mouth that lifts at his left corner into a slight smirk.
- **Earpiece:** a clear coiled tube runs from his right ear down into the collar. It follows head turns.
- **Uniform:** identical to the first Bouncer's.
  - Near-black wool suit jacket with padded shoulders, notch lapels and one button done up.
  - Burgundy lining at the open front, a white pocket square and a gold lapel pin.
  - White shirt with the collar closed round the neck, and a matte black slim tie with a silver tie bar.
  - Pressed trousers, black socks and polished black oxfords.

## Animations

The `_loop` suffix in the file becomes a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Type | What he does |
|---|---|---|---|
| `GuardStance` | 4 s | loop | Standing at the door: hands clasped in front, slow breathing, small weight shifts, slow head scan |
| `StopGesture` | 2.4 s | once | Raises his right hand, palm out, to stop someone, then lowers it again (starts and ends with arms down) |
| `Idle` | 3 s | loop | Relaxed idle with arms down |
| `Walk` | 1 s | loop | Steady walk cycle |
| `ArmsCrossed` | 6 s | loop | **New.** Arms folded high on his chest, chin up, sizing people up: a slow scan with sideways glances and a small weight sway |
| `Earpiece` | 4 s | once | **New.** Raises two fingers to his earpiece, tips his head to listen, nods twice, lowers his hand |

`Earpiece` starts and ends in the `GuardStance` clasped-hands pose, so it slots straight into the stance. `StopGesture` starts and ends with his arms down, so use a short blend (0.3 s, as below) to and from the stance. The first four are the same as the first Bouncer's, so both men can share an animation tree.

```gdscript
@onready var anim: AnimationPlayer = $bouncer2.find_child("AnimationPlayer", true, false)

func _ready():
    anim.play("ArmsCrossed")

func radio_call():
    anim.play("Earpiece", 0.3)
    await anim.animation_finished
    anim.play("GuardStance", 0.3)

func stop_customer():
    anim.play("StopGesture", 0.3)
    await anim.animation_finished
    anim.play("GuardStance", 0.3)
```

The arm angles for every pose were solved numerically on his actual skeleton.

- **ArmsCrossed:** the solver also keeps the sleeves outside the jacket, so the folded arms don't sink into his chest.
- **Earpiece:** his fingertips land on the earpiece bud within half a centimetre.

## The suit

He shares the first Bouncer's suit and its deformation fixes:

- The chest and back panels follow the spine and collarbones, so the jacket moves as one piece.
- The sleeve heads tuck under a square shoulder line.
- The lining only exists at the open front.
- The buttons, pocket square, pin and tie bar are rigid, so they never stretch.

## Technical specs

- Faces +Z in Godot, feet at Y=0, metres.
- 9 skinned meshes: Head, Eyes, Hair (crew cut and brows), Earpiece, Hands, Jacket, ShirtTie, Trousers, Shoes.
- About 258k triangles. The extra over the first Bouncer is the dense hair shell, which gives the flat top its square edges. Godot's automatic LODs reduce it at a distance.
- Standard PBR materials.
- Skeleton: Godot `SkeletonProfileHumanoid` names (every bone except the optional Jaw), T-pose rest.

## Validation that was actually run

- Khronos glTF-Validator: **0 errors**. The 9 warnings are the same harmless ones as the first Bouncer's file.
- Godot 4.5.1 import:
  - 55 bones, humanoid profile matches.
  - `GuardStance`, `Idle`, `Walk` and `ArmsCrossed` loop; `StopGesture` and `Earpiece` play once.
  - The bounding box is 1.82 m tall.
- Each animation was checked in Cycles and in Godot. He was also loaded next to the first Bouncer in the same Godot scene.

## Rebuild

```bash
cd source
blender -b -P bouncer2_build.py      # or: python bouncer2_build.py  (pip install bpy)
```

The `HERE` path at the top of `bouncer2_ik.py` and `bouncer2_ik_extra.py` points to the build folder; change it if you re-solve the poses elsewhere.
