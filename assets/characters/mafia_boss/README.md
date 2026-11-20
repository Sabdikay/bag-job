# Mafia Boss: "bean-head" style, 5'7", for Godot 4.x

The seventh character of the cast. He owns the jewelry store and runs everybody in it: the Sales Assistant at the checkout, the Jewelry Salesman at the showcases and the Bouncer at the door. He has no brand names or logos anywhere.

He is 1.70 m (5'7") tall: shorter and much wider than his staff. His head and face are exactly the same size as the rest of the cast's.

## Files

| File | Purpose |
|---|---|
| `mafia_boss.glb` | **Main Godot asset.** Skinned character with a cash prop, humanoid skeleton, embedded textures, 7 animations |
| `mafia_boss.blend` | Editable Blender project (all textures packed) |
| `previews/boss_hero.png` | Hero render: counting his cash |
| `previews/boss_animations.jpg` | Idle, Beckon, FingerWag, CountCash, AdjustTie, BellyLaugh (front and ¾) |
| `previews/boss_closeups.jpg` | Head close-ups: front, ¾, side, back |
| `previews/boss_turnaround.jpg` | Front, ¾, side and back in the idle pose |
| `previews/boss_in_godot*.jpg` | Rendered **inside Godot 4.5.1** (all animations, head and cash close-ups) |
| `textures/` | The texture maps (also embedded in the .glb and packed in the .blend) |
| `source/boss_build.py` | Reproducible build, including the pose targets |
| `source/boss_anim.py` | Animations, skinning and the prop bone |
| `source/boss_ik.py` | Numeric solver used for the arm poses |
| `source/money_build.py` | Banknote stack builder (shared with the Money Props kit) |
| `source/style_core.py`, `tex_gen.py`, `rig_and_export.py` | Shared style core, texture generator, rig/skin/export |
| `source/render_preview.py`, `render_lineup.py` | Preview renderers |

## Design

- **Build:** heavy-set, with a big round belly that the jacket wraps around; feet planted wide.
- **Head:**
  - Grey hair slicked straight back under the hat.
  - Heavy, low, furrowed brows and half-closed upper lids: a bored, unimpressed stare.
  - A big bulbous nose, a thick grey moustache and a one-sided smirk.
  - A few days of salt-and-pepper **stubble** over the chin, jaw and cheeks, up to the sideburns.
- **Hat:** charcoal felt fedora with a pinched crown, a burgundy band and a snap brim, tipped slightly forward.
- **Suit:** charcoal double-breasted chalk-stripe suit.
  - Buttoned closed with 2×2 horn buttons.
  - Scarlet lining.
  - Red pocket square and a red rose on the lapel.
- **Shirt and tie:** black shirt, ivory silk tie with a tone-on-tone stripe, gold tie bar.
- **Jewelry:**
  - Gold pinky ring with a black onyx signet (right hand).
  - Gold pinky ring with a ruby (left hand).
  - Gold ruby ring on his right index finger.
  - A chunky gold watch with a black dial on his left wrist.
- **Shoes:** black-and-white spectator shoes.

## Animations

The `_loop` suffix in the file becomes a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Type | What he does |
|---|---|---|---|
| `Idle` | 5 s | loop | Hands clasped over the belly, chin up, slow heavy breathing, sizing you up; taps a finger on his hand |
| `Beckon` | 3.2 s | once | Palm up, index finger curls twice: "come here…" |
| `FingerWag` | 3 s | once | Index finger up beside his face, wagging "no, no, no" with a head shake |
| `CountCash` | 3.2 s | loop | A banded stack of cash on his left palm, right thumb flicking through the notes |
| `AdjustTie` | 3 s | once | Tugs the tie knot and straightens the blade, chin up |
| `BellyLaugh` | 3.7 s | once | Hands on the belly, head thrown back, shoulders bouncing: "ho-ho-ho" |
| `Walk` | 1.2 s | loop | A slow, wide swagger, leaning back |

The one-shot animations start and end in the `Idle` pose, so they blend straight back into it:

```gdscript
@onready var anim: AnimationPlayer = $mafia_boss.find_child("AnimationPlayer", true, false)

func _ready():
    anim.play("Idle")

func player_says_something_dumb():
    anim.play("BellyLaugh")
    await anim.animation_finished
    anim.play("Idle")

func count_the_take():
    anim.play("CountCash", 0.3)          # 0.3 s blend; the cash appears on its own
```

## The cash prop needs no code

The banknote stack (`CH_PropCash`) is skinned to its own helper bone, `PropCash`, a child of `LeftHand`. Every animation keys that bone's scale:

- **1** in `CountCash`.
- **0.001** everywhere else, hidden inside the hand.

So just play an animation and the cash appears and disappears, cross-fading with the blend.

If you retarget animations from **other** files onto him, those won't hide the cash. Either key the `PropCash` bone's scale in them, or hide `CH_PropCash` from code.

## How the outfit was made to deform cleanly

The suit uses the same fixes as the Bouncer's and the Salesman's, scaled for his wider body:

- The chest and back panels stay with the spine and collarbones.
- The weights are smoothed across the back.
- The sleeve heads tuck under the shoulder line.
- The upper legs don't pull on the jacket above the hips.

Some pieces are weighted to move rigidly, so they never stretch:

- Buttons, pocket square, rose and tie bar.
- Each ring follows its own finger, and the watch moves with the wrist.

The jewelry is a separate mesh (`CH_Jewelry`), weighted from the hands. The hat and hair are rigid to the `Head` bone.

## Technical specs

- Faces +Z in Godot, feet at Y=0, metres.
- 11 skinned meshes: Head, Eyes, Hair (with brows and moustache), Hat, Jacket, ShirtTie, Hands, Jewelry, Trousers, Shoes, and the cash prop.
- About 273k triangles. Godot's automatic LODs reduce it at a distance.
- 32 standard PBR materials.
- The face has its own material, `M_SkinFace`, which carries the stubble map. The hands keep the plain `M_Skin`.
- Skeleton:
  - Godot `SkeletonProfileHumanoid` names (every bone except the optional Jaw).
  - One extra helper bone for the cash.
  - T-pose rest.

## Validation that was actually run

- Khronos glTF-Validator: **0 errors**.
- Godot 4.5.1 import:
  - 56 bones (55 humanoid bones plus `PropCash`); the humanoid profile matches.
  - All 7 animations import, with the loop flags as in the table above.
  - The bounding box is 1.70 m tall.
  - The cash appears only in `CountCash`.
- Every animation was checked in Cycles and in Godot from several angles, including the back view of the walk.

## Rebuild

```bash
cd source
blender -b -P boss_build.py      # or: python boss_build.py  (pip install bpy)
```

The banknote maps (`note_*`) are read from `../textures`. They were made by the Money Props kit's `money_tex.py`.

The pose targets (where his hands go in each animation) are in `targets()` in `boss_build.py`. After changing them:

1. Run `boss_ik.py`.
2. Paste its `POSES[...]` lines into `boss_anim.py`.
3. Rebuild.
