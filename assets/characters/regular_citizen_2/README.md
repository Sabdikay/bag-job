# Regular Citizen 2: "bean-head" style, 5'7", for Godot 4.x

The tenth character of the cast: a young woman out shopping, a second pedestrian to mix in with the first Regular Citizen. She can go about her day, and she can react when things turn criminal. She has no brand names or logos anywhere.

She is 1.69 m (5'7") tall, with the same slim frame as the Sales Assistant. Her head and face are exactly the same size as the rest of the cast's.

## Files

| File | Purpose |
|---|---|
| `regular_citizen_2.glb` | **Main Godot asset.** Skinned character with two props, humanoid skeleton, embedded textures, 9 animations |
| `regular_citizen_2.blend` | Editable Blender project (all textures packed) |
| `previews/citizen2_hero.png` | Hero render: the selfie |
| `previews/citizen2_animations.jpg` | Idle, Wave, Selfie, Shocked (front and ¾) |
| `previews/citizen2_walk_reactions.jpg` | ShopWalk, HandsUp, Cower, Flee (¾ and side) |
| `previews/citizen2_closeups.jpg` | Head close-ups: front, ¾, side, back |
| `previews/citizen2_turnaround.jpg` | Front, ¾, side and back in the idle pose |
| `previews/citizen2_in_godot.jpg` | Rendered **inside Godot 4.5.1** (every animation and a head close-up) |
| `textures/` | The texture maps (also embedded in the .glb and packed in the .blend) |
| `source/citizen2_build.py` | Reproducible build, including the pose targets that place the props |
| `source/citizen2_anim.py` | Animations, skinning, prop bones and jacket weight fixes |
| `source/citizen2_ik.py` | Numeric solver used for the arm poses |
| `source/style_core.py`, `tex_gen.py`, `rig_and_export.py` | Shared style core, texture generator, rig/skin/export |
| `source/render_preview.py`, `render_lineup.py` | Preview renderers |

## Design

- **Hair:** copper-auburn, pulled up into a **high ponytail**.
  - Every strand runs up to the ponytail base, so the flow reads as pulled back.
  - The ponytail is full and swings up and back before it falls behind her head.
  - A black ruffled scrunchie holds it.
- **Face:**
  - Freckles across her cheeks and a little blush.
  - Soft arched brows and lashes.
  - Coral lips with a small smile, and a small upturned nose.
  - Small gold hoop earrings.
- **Jacket:** a teal **quilted puffer**.
  - Horizontal channels on the body and around the sleeves.
  - A puffy rolled stand-up collar and a silver centre zip with a puller.
  - Black elastic cuffs and hem.
- **Legs and feet:** black leggings and white chunky sneakers with lavender accents.
- **Hands:** coral nail polish.

## Animations

The `_loop` suffix in the file becomes a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Type | What she does |
|---|---|---|---|
| `Idle` | 6 s | loop | Relaxed, her weight on one hip and then the other, swaying, looking around |
| `Walk` | 1 s | loop | The cast's standard walk |
| `ShopWalk` | 1 s | loop | The same walk with a paper shopping bag swinging from her right hand |
| `Wave` | 2.8 s | once | A friendly wave hello |
| `Selfie` | 5 s | loop | Phone held up, a peace sign with the other hand, head tilting between poses |
| `Shocked` | 3.2 s | once | A gasp and a jolt back, palms to her cheeks, eyes darting |
| `HandsUp` | 3.2 s | loop | "Don't shoot!": hands up beside her head, trembling, eyes darting |
| `Cower` | 2.4 s | loop | Crouched, hands over the back of her head, shaking |
| `Flee` | 0.67 s | loop | Panicked run with arms flailing |

`Wave` and `Shocked` start and end in the relaxed `Idle` pose, so they blend straight back into it.

```gdscript
@onready var anim: AnimationPlayer = $regular_citizen_2.find_child("AnimationPlayer", true, false)

func _ready():
    anim.play(["Idle", "Selfie", "ShopWalk"].pick_random())

func on_robbery_started(distance: float):
    anim.play("Shocked", 0.1)
    await anim.animation_finished
    anim.play("Flee" if distance > 6.0 else "HandsUp", 0.2)
```

## The props need no code

Each prop is skinned to its own helper bone. Every animation keys that bone's scale: **1** where the prop is used, **0.001** (hidden inside the hand) everywhere else.

| Prop | Helper bone (parent) | Visible in |
|---|---|---|
| Smartphone (pink case, glowing screen) | `PropPhone` (`RightHand`) | `Selfie` |
| Blush-pink paper shopping bag with rope handles and tissue paper | `PropBag` (`RightHand`) | `ShopWalk` |

If you retarget animations from **other** files onto her, those won't hide the props. Either key the prop bones' scale in them, or hide the meshes from code (`CH_PropPhone`, `CH_PropBag`).

## Rigging notes

- The puffer jacket, leggings and shoes use bone-heat weights computed on a voxel body proxy.
- The jacket also gets the same weight fixes as the suit jackets in the cast:
  - The quilted chest and back panels stay with the spine and collarbones.
  - The weights are smoothed across the torso.
  - The sleeve heads hand over to the collarbones.
  - The hem doesn't follow the thighs.

  Because of this, the quilting stays clean when her arms go up in `Selfie`, `Wave`, `Shocked` and `HandsUp`.
- Her hair, ponytail, face details and earrings are rigid to `Head`.
- The nails take their weights from the hand and each one moves rigidly with its own finger.
- The cartoon head is too tall for her hands to reach its top, so in `Cower` they cover the back of her head. That pose was solved with the crouch applied, relative to the head bone.
- Her face keeps its small smile in every animation, because the mouth isn't rigged.

## Technical specs

- Faces +Z in Godot, feet at Y=0, metres.
- 11 skinned meshes: Head, Eyes, Face (brows, lashes, lips, earrings), Hair (with ponytail), Jacket, Hands, Nails, Leggings, Shoes, and the two props.
- About 242k triangles. Godot's automatic LODs reduce it at a distance.
- 27 standard PBR materials.
- The face has its own material, `M_SkinFace`, which carries the freckle and blush map.
- Skeleton:
  - Godot `SkeletonProfileHumanoid` names (every bone except the optional Jaw).
  - Two extra helper bones for the props.
  - T-pose rest.

## Validation that was actually run

- Khronos glTF-Validator: **0 errors**.
- Godot 4.5.1 import:
  - 57 bones (55 humanoid bones plus 2 prop bones); the humanoid profile matches.
  - All 9 animations import, with the loop flags as in the table above.
- Every animation was checked in Cycles and in Godot.

## Rebuild

```bash
cd source
blender -b -P citizen2_build.py      # or: python citizen2_build.py  (pip install bpy)
```

The pose targets (selfie, peace sign, shopping bag, cheeks, wave, hands up, cower) are in `targets()` in `citizen2_build.py`. After changing them:

1. Run `citizen2_ik.py`.
2. Paste its `POSES[...]` lines into `citizen2_anim.py`.
3. Rebuild.
