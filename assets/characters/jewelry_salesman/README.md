# Jewelry Salesman: "bean-head" style, 5'9", for Godot 4.x

The sixth character of the cast. He is the showcase consultant who works the ring and necklace counters, helps customers and makes the sale. He pairs with the Sales Assistant at the checkout. He has no brand names or logos anywhere.

He is 1.76 m (5'9") tall and has exactly the same head and face size as the rest of the cast.

## Files

| File | Purpose |
|---|---|
| `jewelry_salesman.glb` | **Main Godot asset.** Skinned character with three props, humanoid skeleton, embedded textures, 7 animations |
| `jewelry_salesman.blend` | Editable Blender project (all textures packed) |
| `previews/salesman_hero.png` | Hero render: showing the diamond ring |
| `previews/salesman_animations.jpg` | Idle, Greet, PointShowcase, ShowRing, InspectLoupe, PresentNecklace, Walk |
| `previews/salesman_closeups.jpg` | Head close-ups |
| `previews/salesman_turnaround.jpg` | T-pose front, ¾, side and back |
| `previews/salesman_in_godot*.jpg` | Rendered **inside Godot 4.5.1** (full body and prop close-ups) |
| `textures/` | The generated texture maps (also embedded in the .glb and packed in the .blend) |
| `source/salesman_build.py` | Reproducible build, including the pose targets that place the props |
| `source/salesman_anim.py` | Animations, skinning and prop bones |
| `source/salesman_ik.py` | Numeric solver used for the arm poses |
| `source/style_core.py`, `tex_gen.py`, `rig_and_export.py` | Shared style core, texture generator, rig/skin/export |
| `source/render_preview.py`, `render_lineup.py` | Preview renderers |

## Design

- **Hair:** neat salt-and-pepper side part, fuller on top and tapered at the nape.
- **Face:** groomed brows and a warm, closed-mouth smile.
- **Suit:** navy two-piece with notch lapels.
  - Champagne lining, which shows only at the open front.
  - White pocket square and a small gold lapel pin.
  - Horn buttons.
- **Shirt and tie:**
  - Crisp white shirt with **gold cufflinks**.
  - Burgundy silk tie with thin gold stripes and a gold tie bar.
- **Gloves:** **white cotton jeweler's gloves** with rolled knit cuffs.
- **Shoes:** navy trousers with a crease and polished black oxfords.

## Animations

The `_loop` suffix in the file becomes a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Type | What he does |
|---|---|---|---|
| `Idle` | 4 s | loop | Hands lightly clasped at the showcase; breathes, shifts his weight, looks around |
| `Greet` | 2.8 s | once | Hand to his heart and a small courteous bow |
| `PointShowcase` | 2.6 s | once | Open-palm gesture down to the display case at his right, eyes following |
| `ShowRing` | 4 s | loop | Holds a diamond solitaire up between gloved fingertips, turning it to catch the light; other hand presenting |
| `InspectLoupe` | 4 s | loop | Jeweler's loupe to his left eye, examining the ring held in front of it |
| `PresentNecklace` | 4 s | loop | Diamond necklace draped across both palms, drop pendant hanging between them, offered forward |
| `Walk` | 1 s | loop | The cast's standard walk |

The one-shot animations start and end in the `Idle` pose, so they blend straight back into it:

```gdscript
@onready var anim: AnimationPlayer = $jewelry_salesman.find_child("AnimationPlayer", true, false)

func _ready():
    anim.play("Idle")

func customer_arrives():
    anim.play("Greet")
    await anim.animation_finished
    anim.play("Idle")

func show_ring():
    anim.play("ShowRing", 0.3)          # 0.3 s blend; the ring appears on its own
```

## The props need no code

Each prop is skinned to its own helper bone, and every animation keys that bone's scale: **1** where the prop is used, **0.001** (hidden inside the hand) everywhere else.

| Prop | Helper bone (parent) | Visible in |
|---|---|---|
| Diamond solitaire ring | `PropRing` (`RightHand`) | `ShowRing`, `InspectLoupe` |
| Jeweler's loupe | `PropLoupe` (`LeftHand`) | `InspectLoupe` |
| Diamond necklace with drop pendant | `PropNecklace` (`RightHand`) | `PresentNecklace` |

Just play an animation and the right props appear, cross-fading with the blend.

If you retarget animations from **other** files onto him, those won't hide the props. Either key the prop bones' scale in them, or hide the meshes from code (`CH_PropRing`, `CH_PropLoupe`, `CH_PropNecklace`).

The loupe is deliberately cartoon-sized. The googly eyes are 10 cm across, so a real 2 cm loupe would just look like a third pupil.

## How the outfit was made to deform cleanly

The suit uses the same fixes as the Bouncer's:

- The chest and back panels stay with the spine and collarbones.
- The weights are smoothed across the back.
- The sleeve heads tuck under the shoulder line.
- The upper legs don't pull on the jacket above the hips.
- Buttons, pocket square, pin, tie bar and cufflinks are weighted as rigid pieces, so they never stretch.

The jacket collar is built directly ring by ring, so no part of it passes through the neck.

## Technical specs

- Faces +Z in Godot, feet at Y=0, metres.
- 11 skinned meshes: Head, Eyes, Hair (with brows), Jacket, ShirtTie, Hands (gloves), Trousers, Shoes, and the three props.
- About 247k triangles. Godot's automatic LODs reduce it at a distance.
- 24 standard PBR materials. The loupe lens is transparent glass.
- Skeleton:
  - Godot `SkeletonProfileHumanoid` names (every bone except the optional Jaw).
  - Three extra helper bones for the props.
  - T-pose rest.

## Validation that was actually run

- Khronos glTF-Validator: **0 errors**.
- Godot 4.5.1 import:
  - 58 bones (55 humanoid bones plus the 3 prop bones); the humanoid profile matches.
  - All 7 animations import, with the loop flags as in the table above.
  - The bounding box is 1.76 m tall.
  - Each prop appears only in its own animations.
- Every animation was checked in Cycles and in Godot from several angles, including the back views of the raised-arm poses.

## Rebuild

```bash
cd source
blender -b -P salesman_build.py      # or: python salesman_build.py  (pip install bpy)
```

The pose targets (where the ring, loupe and necklace are held) are in `targets()` in `salesman_build.py`. After changing them, run `salesman_ik.py` and paste its `POSES[...]` lines into `salesman_anim.py`.
