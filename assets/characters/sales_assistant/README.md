# Sales Assistant: "bean-head" style, 5'6", for Godot 4.x

The fifth character of the cast, after Cool Guy, Officer, Security Guard and Bouncer. She works the checkout of a luxury jewelry store. She has no brand names or logos anywhere.

She is 1.68 m (5'6") tall and has exactly the same head and face size as the rest of the cast, so they read as one family.

## Files

| File | Purpose |
|---|---|
| `sales_assistant.glb` | **Main Godot asset.** Skinned character with the ring-box prop, humanoid skeleton, embedded textures, 10 animations |
| `sales_assistant.blend` | Editable Blender project (all textures packed) |
| `previews/assistant_hero.png` | Hero render: presenting the ring box |
| `previews/assistant_animations.jpg` | Idle, Welcome, CheckoutTyping, PresentRingBox, Walk (¾ and back) |
| `previews/assistant_new_anims.jpg` | IdleElegant, Wave, HairTuck, Giggle, ClapDelighted |
| `previews/assistant_closeups.jpg` | Head close-ups: front, side, back (bun), presenting |
| `previews/assistant_turnaround.jpg` | T-pose front, ¾, side and back |
| `previews/assistant_in_godot*.jpg`, `assistant_new_anims_godot.jpg` | Rendered **inside Godot 4.5.1** |
| `textures/` | The generated texture maps (also embedded in the .glb and packed in the .blend) |
| `source/assistant_build.py` | Reproducible build of the character |
| `source/assistant_anim.py` | Animations, skirt and jacket skinning |
| `source/assistant_ik.py` | Numeric solver used for the arm poses |
| `source/style_core.py`, `tex_gen.py`, `rig_and_export.py` | Shared style core, texture generator, rig/skin/export |
| `source/render_preview.py`, `render_lineup.py` | Preview renderers |

## Design

- **Hair:** sleek espresso-brown hair with a side part, pulled back into a low coiled bun. The strands all flow toward the bun.
- **Face:**
  - Arched brows and rose lips.
  - Curled lashes rooted behind the edge of each googly eye. They never cross the eye itself, from any angle.
- **Jewelry:**
  - Pearl necklace sitting in the blouse V, and pearl stud earrings.
  - Slim gold watch on her left wrist and a diamond solitaire on her left ring finger.
  - Soft rose nail polish.
- **Blazer:** fitted black crepe with a nipped waist and notch lapels.
  - One gold button and gold cuff buttons.
  - Slim pocket flaps.
  - A gold name badge on the left chest. The plate is blank, ready for a name.
- **Blouse:** ivory silk with a soft V neckline and silk cuffs.
- **Lower body:** black pencil skirt, sheer black tights, and black patent pointed pumps with a low block heel.

## Animations

The `_loop` suffix in the file becomes a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Type | What she does |
|---|---|---|---|
| `Idle` | 4 s | loop | Hands softly clasped in front; breathes, shifts her weight, looks around |
| `IdleElegant` | 6 s | loop | Contrapposto: weight settles on one hip, the other knee softens, head tilts; then the other side |
| `Walk` | 1.07 s | loop | Light, narrow walk with a shorter stride for the pencil skirt; hips sway |
| `CheckoutTyping` | 3 s | loop | Hands on the till or card terminal at counter height (~0.96 m), tapping, glances up at the customer |
| `PresentRingBox` | 4 s | loop | Holds the open ring box out on her right palm, left hand presenting beside it |
| `Welcome` | 2.8 s | once | Opens her right hand palm-up toward the counter with a small nod |
| `Wave` | 2.4 s | once | Friendly little wave beside the shoulder |
| `HairTuck` | 2.6 s | once | Tucks a strand behind her right ear, head tipping toward the hand |
| `Giggle` | 2.4 s | once | Fingertips to her lips, a little giggle with shaking shoulders |
| `ClapDelighted` | 2.0 s | once | Quick delighted claps in front of the chest |

Every one-shot animation starts and ends in the `Idle` hand pose, so it blends cleanly back into `Idle`:

```gdscript
@onready var anim: AnimationPlayer = $sales_assistant.find_child("AnimationPlayer", true, false)

func _ready():
    anim.play("Idle")

func greet():
    anim.play("Wave")
    await anim.animation_finished
    anim.play("Idle")

func show_ring():
    anim.play("PresentRingBox", 0.3)     # 0.3 s blend
```

## The ring box needs no code

The navy velvet ring box, with an ivory satin cushion and a gold solitaire, is skinned to an extra helper bone, `RingBox`, a child of `RightHand`. Every animation keys that bone's scale:

- **1** in `PresentRingBox`, so the box shows.
- **0.001** in all the others, so it is hidden inside her palm.

Just play the animation and the box appears or disappears on its own, blending with the cross-fade.

One catch: if you retarget animations from **other** files onto her, those won't hide the box. Either key the `RingBox` scale in them, or hide the `CH_RingBox` mesh from code (`$sales_assistant.find_child("CH_RingBox", true, false).visible = false`).

## How the outfit was made to deform cleanly

- **Pencil skirt:** it is weighted to the hips at the waist, then each side follows its own thigh more and more toward the hem. The centre front and back are shared by both thighs, so the skirt stays between the legs when she walks.
- **Blazer:** this uses the same fixes as the Bouncer's suit:
  - The chest and back panels stay with the spine and collarbones.
  - The weights are smoothed across the back.
  - The sleeve heads tuck under the shoulder line.
  - The lining shows only at the open front.
- **Neckline:** the skin in the blouse V and at the base of the neck uses exactly the same weights as the head, so it stays joined to the neck when she turns her head.
- **Jewelry and trims:** the pearls, earrings, watch, ring, nails, buttons and badge are weighted as rigid pieces, so they never stretch.

## Height

She is built on the shared 1.60 m layout. A smooth height warp then:
- stretches the legs (×1.10) and the torso (×1.03);
- narrows the frame (×0.92);
- slims the hands.

The head is untouched. The same warp is applied to the skeleton, so she keeps the cast's bone names and hierarchy, and Godot retargeting handles the limb lengths. The jewelry, nails and ring box are built after the warp, so they stay perfectly round.

## Technical specs

- Faces +Z in Godot, feet at Y=0, metres.
- 11 skinned meshes: Head, Eyes, Hair (with brows, lashes and lips), Jacket, Blouse, Hands (with nails, ring and watch), Skirt, Legs, Shoes, Jewelry, RingBox.
- About 285k triangles. Godot's automatic LODs reduce it at a distance.
- Standard PBR materials.
- Skeleton:
  - Godot `SkeletonProfileHumanoid` names (every bone except the optional Jaw).
  - One extra helper bone, `RingBox`.
  - T-pose rest.

## Validation that was actually run

- Khronos glTF-Validator: **0 errors**.
- Godot 4.5.1 import:
  - 56 bones (55 humanoid bones plus `RingBox`); the humanoid profile matches.
  - All 10 animations import, with the loop flags as in the table above.
  - The bounding box is 1.68 m tall.
  - The ring box is visible only in `PresentRingBox`.
- Every animation was checked in Cycles and in Godot from the front, ¾, side and back.

## Rebuild

```bash
cd source
blender -b -P assistant_build.py      # or: python assistant_build.py  (pip install bpy)
```

Height and build are set by `LEG_S`, `TOR_S` and `XS` at the top of `assistant_build.py`. The arm poses come from `assistant_ik.py`.
