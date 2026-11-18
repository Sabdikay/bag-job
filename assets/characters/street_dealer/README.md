# Street Dealer: "bean-head" style, 5'7", for Godot 4.x

The eighth character of the cast: a shifty street dealer in an olive hoodie, hood always up. He has no brand names or logos anywhere.

He is 1.70 m (5'7") tall: lanky, with long legs and a narrow frame. His head and face are exactly the same size as the rest of the cast's.

## Files

| File | Purpose |
|---|---|
| `street_dealer.glb` | **Main Godot asset.** Skinned character with three props, humanoid skeleton, embedded textures, 7 animations |
| `street_dealer.blend` | Editable Blender project (all textures packed) |
| `previews/dealer_hero.png` | Hero render: passing the baggie |
| `previews/dealer_animations.jpg` | Idle, Lookout, Psst, HandOff (cash, then baggie), PhoneCall (front and ¾) |
| `previews/dealer_walk_run.jpg` | Walk and Run |
| `previews/dealer_closeups.jpg` | Head close-ups: front, ¾, side, back |
| `previews/dealer_turnaround.jpg` | Front, ¾, side and back in the idle pose |
| `previews/dealer_in_godot.jpg` | Rendered **inside Godot 4.5.1** (every animation and a head close-up) |
| `textures/` | The texture maps (also embedded in the .glb and packed in the .blend) |
| `source/dealer_build.py` | Reproducible build, including the pose targets that place the props |
| `source/dealer_anim.py` | Animations, skinning and prop bones |
| `source/dealer_ik.py` | Numeric solver used for the arm poses |
| `source/money_build.py` | Banknote materials for the cash roll (shared with the Money Props kit) |
| `source/style_core.py`, `tex_gen.py`, `rig_and_export.py` | Shared style core, texture generator, rig/skin/export |
| `source/render_preview.py`, `render_lineup.py` | Preview renderers |

## Design

- **Face:**
  - Shifty, half-squinted eyes with puffy, tired under-eye bags.
  - Thin brows with his left one cocked up.
  - A long, slightly pointed nose.
  - A smirk with **one gold tooth**.
  - A scruffy goatee (soul patch and chin strip), a thin moustache and light stubble.
- **Hoodie:**
  - Olive cotton fleece, oversized, with dropped shoulders, baggy sleeves and ribbed cuffs and hem.
  - **Hood up**, with a rolled edge around the face and a centre seam over the crown.
  - Off-white drawstrings with metal tips.
  - A **kangaroo pocket**: his hands go right inside it.
  - A **gold rope chain** with a star coin pendant.
- **Track pants:** black, with two white side pipings and elastic cuffs gathered over the shoes.
- **Shoes:** white sneakers with red accents.

## Animations

The `_loop` suffix in the file becomes a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Type | What he does |
|---|---|---|---|
| `Idle` | 5 s | loop | Slouched, hands deep in the hoodie pocket, bouncing on his heels, quick shifty glances |
| `Lookout` | 3.2 s | once | Quick look over his left shoulder, then his right |
| `Psst` | 3 s | once | Right hand out of the pocket, two low "c'mere" finger curls, head tilted |
| `HandOff` | 4 s | once | Left hand out for the cash, right hand passes a small baggie, both back in the pocket |
| `PhoneCall` | 5 s | loop | Flip phone at his ear inside the hood, other hand in the pocket, nodding and looking around |
| `Walk` | 1.07 s | loop | Hands-in-pocket slouchy bounce walk |
| `Run` | 0.67 s | loop | Flat-out sprint with pumping arms, for when it all goes wrong |

The one-shot animations start and end in the `Idle` pose, so they blend straight back into it:

```gdscript
@onready var anim: AnimationPlayer = $street_dealer.find_child("AnimationPlayer", true, false)

func _ready():
    anim.play("Idle")

func customer_arrives():
    anim.play("Psst")
    await anim.animation_finished
    anim.play("HandOff")                # the cash and the baggie appear and vanish on their own
    await anim.animation_finished
    anim.play("Idle")

func cops_show_up():
    anim.play("Run", 0.2)
```

## The props need no code

Each prop is skinned to its own helper bone. Every animation keys that bone's scale on every frame:

- **1** while the prop is in his hand.
- **0.001** (hidden inside the hand) the rest of the time.

| Prop | Helper bone (parent) | Visible |
|---|---|---|
| Flip phone (green-lit screen) | `PropPhone` (`RightHand`) | all through `PhoneCall` |
| Cash roll with a rubber band | `PropCash` (`LeftHand`) | `HandOff`, frames 32–66: from when the cash lands in his palm until his hand is back in the pocket |
| Small zip baggie (clear plastic, cartoon green contents) | `PropBaggie` (`RightHand`) | `HandOff`, frames 40–86: from just before his hand comes out of the pocket until he lets go |

If you retarget animations from **other** files onto him, those won't hide the props. Either key the prop bones' scale in them, or hide the meshes from code (`CH_PropPhone`, `CH_PropCash`, `CH_PropBaggie`).

The baggie's plastic is a transparent material (alpha blend).

## Hands in the pocket

The pocket poses were solved inside his slouch, with the spine bent and the shoulders shrugged. That keeps the hands fully hidden inside the hoodie in `Idle`, `Walk`, `Lookout` and `PhoneCall`. This was checked by measurement: no hand vertex comes out in front of the hoodie.

The torso hardly twists in those animations, so the hands stay put. The head and eyes do the looking around.

## Rigging notes

- The hoodie, pants and shoes use bone-heat weights computed on a voxel body proxy. The hem doesn't follow the thighs.
- The hood blends from `Head` at the top to `Neck`/`UpperChest` where it bunches into the neckline, so it turns with the head without tearing at the collar.
- The coin pendant and the drawstring tips move rigidly.

## Technical specs

- Faces +Z in Godot, feet at Y=0, metres.
- 11 skinned meshes: Head, Eyes, FaceDetails (brows and gold tooth), Hood, Hoodie (with pocket, drawstrings and chain), Hands, Pants, Shoes, and the three props.
- About 147k triangles. Godot's automatic LODs reduce it at a distance.
- 30 standard PBR materials.
- The face has its own material, `M_SkinFace`, which carries the stubble and goatee map.
- Skeleton:
  - Godot `SkeletonProfileHumanoid` names (every bone except the optional Jaw).
  - Three extra helper bones for the props.
  - T-pose rest.

## Validation that was actually run

- Khronos glTF-Validator: **0 errors**.
- Godot 4.5.1 import:
  - 58 bones (55 humanoid bones plus 3 prop bones); the humanoid profile matches.
  - All 7 animations import, with the loop flags as in the table above.
  - The bounding box is 1.70 m tall.
- Every animation was checked in Cycles and in Godot from several angles.

## Rebuild

```bash
cd source
blender -b -P dealer_build.py      # or: python dealer_build.py  (pip install bpy)
```

The banknote maps (`note_*`) are read from `../textures`. They were made by the Money Props kit's `money_tex.py`.

The pose targets (pocket, phone, hand-off, "psst") are in `targets()` in `dealer_build.py`. After changing them:

1. Run `dealer_ik.py`. It solves inside his slouch.
2. Paste its `POSES[...]` lines into `dealer_anim.py`.
3. Rebuild.
