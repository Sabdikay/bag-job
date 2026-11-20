# Regular Citizen: "bean-head" style, 5'6", for Godot 4.x

The ninth character of the cast: an everyday pedestrian, the "everyman" who fills the streets around the jewelry store. He can go about his day, and he can react when things turn criminal. He has no brand names or logos anywhere.

He is 1.67 m (5'6") tall: an average build with a small dad paunch. His head and face are exactly the same size as the rest of the cast's.

## Files

| File | Purpose |
|---|---|
| `regular_citizen.glb` | **Main Godot asset.** Skinned character with two props, humanoid skeleton, embedded textures, 8 animations |
| `regular_citizen.blend` | Editable Blender project (all textures packed) |
| `previews/citizen_hero.png` | Hero render: coffee in hand |
| `previews/citizen_animations.jpg` | Idle, watch check, Wave, PhoneScroll, SipCoffee (holding and sipping) |
| `previews/citizen_reactions_walk.jpg` | HandsUp, Cower, Flee and Walk (¾ and side) |
| `previews/citizen_closeups.jpg` | Head close-ups: front, ¾, side, back |
| `previews/citizen_turnaround.jpg` | Front, ¾, side and back in the idle pose |
| `previews/citizen_in_godot.jpg` | Rendered **inside Godot 4.5.1** (every animation and a head close-up) |
| `textures/` | The texture maps (also embedded in the .glb and packed in the .blend) |
| `source/citizen_build.py` | Reproducible build, including the pose targets that place the props |
| `source/citizen_anim.py` | Animations, skinning and prop bones |
| `source/citizen_ik.py` | Numeric solver used for the arm poses |
| `source/style_core.py`, `tex_gen.py`, `rig_and_export.py` | Shared style core, texture generator, rig/skin/export |
| `source/render_preview.py`, `render_lineup.py` | Preview renderers |

## Design

- **Head and face:**
  - Medium-brown hair with a side part over his right eye and receding temples.
  - Soft brows with the inner ends lifted a little, so he looks friendly and slightly worried.
  - A round nose and a small closed-mouth smile.
- **Glasses:** thin dark rectangular frames sized to the googly eyes.
  - The lenses are see-through (alpha blend).
  - The bridge sits between the eyes and the arms hook over the ears.
- **Sweater:** navy lambswool crew-neck with ribbed collar, cuffs and hem.
- **Shirt:** a light-blue oxford shirt shows at the neck and wrists.
  - The collar stand hugs the neck and the leaves fold down over the crew neck, points resting on the chest.
  - The top button is undone.
- **Watch:** a cheap black digital watch with a grey screen on his left wrist.
- **Legs and feet:** khaki twill chinos and brown suede shoes with leather trim and cream soles.

## Animations

The `_loop` suffix in the file becomes a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Type | What he does |
|---|---|---|---|
| `Idle` | 6 s | loop | Relaxed weight shifts and breathing, looking around, glances at his watch |
| `Walk` | 1 s | loop | The cast's standard walk |
| `Wave` | 2.8 s | once | A friendly wave hello with a head tilt |
| `PhoneScroll` | 5 s | loop | Head down, thumb flicking up his phone screen in bursts |
| `SipCoffee` | 6 s | loop | To-go coffee in his left hand, lifts it for a sip |
| `HandsUp` | 3.2 s | loop | "Don't shoot!": hands up beside his head, trembling, eyes darting, knees soft |
| `Cower` | 2.4 s | loop | Crouched, hands laced over the back of his head, shaking |
| `Flee` | 0.67 s | loop | Panicked run with arms flailing |

`Wave` starts and ends in the `Idle` pose, so it blends straight back into it.

A typical pedestrian setup:

```gdscript
@onready var anim: AnimationPlayer = $regular_citizen.find_child("AnimationPlayer", true, false)

func _ready():
    anim.play(["Idle", "PhoneScroll", "SipCoffee"].pick_random())

func on_robbery_started(distance: float):
    if distance < 4.0:
        anim.play("HandsUp", 0.15)
    elif distance < 10.0:
        anim.play("Cower", 0.2)
    else:
        anim.play("Flee", 0.2)
```

## The props need no code

Each prop is skinned to its own helper bone. Every animation keys that bone's scale: **1** where the prop is used, **0.001** (hidden inside the hand) everywhere else.

| Prop | Helper bone (parent) | Visible in |
|---|---|---|
| Smartphone (glowing screen) | `PropPhone` (`RightHand`) | `PhoneScroll` |
| To-go coffee cup with sleeve and lid | `PropCup` (`LeftHand`) | `SipCoffee` |

Blending from `PhoneScroll` or `SipCoffee` into a reaction makes the prop shrink away during the blend. You don't have to drop it manually.

If you retarget animations from **other** files onto him, those won't hide the props. Either key the prop bones' scale in them, or hide the meshes from code (`CH_PropPhone`, `CH_PropCup`).

## Notes

- The cartoon head is too tall for his hands to reach its top, so in `Cower` they cover the back of his head. That pose was solved with the crouch applied, relative to the head bone.
- His face keeps the small smile in every animation, because the mouth isn't rigged.

## Rigging notes

- The sweater and chinos use bone-heat weights computed on a voxel body proxy. The hem doesn't follow the thighs.
- The shirt collar is weighted like the neck skin it hugs.
- The glasses and hair are rigid to `Head`.
- The watch takes its weights from the hand and then moves as one rigid piece.

## Technical specs

- Faces +Z in Godot, feet at Y=0, metres.
- 12 skinned meshes: Head, Eyes, Hair (with brows), Glasses, Sweater (with shirt cuffs), ShirtCollar, Hands, Watch, Chinos, Shoes, and the two props.
- About 149k triangles. Godot's automatic LODs reduce it at a distance.
- 25 standard PBR materials.
- Skeleton:
  - Godot `SkeletonProfileHumanoid` names (every bone except the optional Jaw).
  - Two extra helper bones for the props.
  - T-pose rest.

## Validation that was actually run

- Khronos glTF-Validator: **0 errors**.
- Godot 4.5.1 import:
  - 57 bones (55 humanoid bones plus 2 prop bones); the humanoid profile matches.
  - All 8 animations import, with the loop flags as in the table above.
  - The bounding box is 1.67 m tall.
- Every animation was checked in Cycles and in Godot.

## Rebuild

```bash
cd source
blender -b -P citizen_build.py      # or: python citizen_build.py  (pip install bpy)
```

The pose targets (phone, cup, sip, watch, wave, hands up, cower) are in `targets()` in `citizen_build.py`. After changing them:

1. Run `citizen_ik.py`.
2. Paste its `POSES[...]` lines into `citizen_anim.py`.
3. Rebuild.
