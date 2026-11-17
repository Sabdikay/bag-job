# Bouncer: "bean-head" style, 5'11", for Godot 4.x

The fourth character of the cast, after Cool Guy, Officer and Security Guard. He's the door host you see at the entrance of a premium store: a dark tailored suit, a white shirt, a slim black tie and an earpiece. He has no brand logos anywhere.

He's the tallest of the cast at **1.81 m (5'11")** but has exactly the same head and face size, so the cast reads as one family.

## Files

| File | Purpose |
|---|---|
| `bouncer.glb` | **Main Godot asset.** Skinned character, 55-bone humanoid skeleton, embedded textures, 4 animations |
| `bouncer.blend` | Editable Blender project (all textures packed) |
| `previews/bouncer_hero.png` | Hero render in the guard stance |
| `previews/bouncer_poses.jpg` | GuardStance front, ¾ and back; StopGesture; Walk |
| `previews/bouncer_turnaround.jpg` | T-pose front, ¾, side and back |
| `previews/bouncer_closeups.jpg` | Head, earpiece, shirt collar and tie close-ups |
| `previews/bouncer_in_godot.jpg` | Rendered **inside Godot 4.5.1**: full body, close-up and back |
| `textures/` | The generated texture maps (also embedded in the .glb and packed in the .blend) |
| `source/bouncer_build.py` | Reproducible build for this character |
| `source/bouncer_anim.py` | Animations and skin-weight post-processing for the suit |
| `source/bouncer_ik.py` | Small IK solver used to pose the clasped hands and the stop gesture |
| `source/style_core.py`, `tex_gen.py`, `rig_and_export.py` | Shared style core, texture generator, rig/skin/export |
| `source/render_preview.py`, `render_lineup.py` | Preview renderers |

## Design

- **Head:** the cast's pill head, shaved, with a deeper skin tone, a short black boxed beard and a mustache.
- **Earpiece:** a clear coiled tube runs from the ear down into the collar. It is weighted to the head and neck, so it follows head turns.
- **Suit jacket:** near-black wool with a fine woven texture.
  - Padded square shoulders.
  - Notch lapels with a rolled edge.
  - One button done up.
  - Burgundy lining, which shows only at the open front.
  - Breast welt with a white three-point pocket square, and a small gold lapel pin.
  - Hip flap pockets and cuff buttons.
- **Shirt and tie:**
  - Crisp white shirt whose collar band closes all the way around the neck, with collar points tucked under the lapels.
  - Matte black slim tie with a silver tie bar; the blade slides under the jacket at the button.
- **Lower body:** pressed dress trousers with a front crease, black socks and polished black oxford shoes.

## Animations

The `_loop` suffix in the file is turned into a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Description |
|---|---|---|
| `GuardStance` | 4 s, loop | Standing at the door: hands clasped in front, slow breathing, small weight shifts and a slow head scan |
| `StopGesture` | 2.4 s, **one-shot** | Raises his right hand, palm out, to stop someone, then returns to the guard stance |
| `Idle` | 3 s, loop | Relaxed idle with arms down |
| `Walk` | 1 s, loop | Steady walk cycle |

The arm angles for the clasp and the stop gesture were solved numerically, so the hands meet without passing through each other or through the jacket.

```gdscript
@onready var anim: AnimationPlayer = $bouncer.find_child("AnimationPlayer", true, false)

func _ready():
    anim.play("GuardStance")

func stop_customer():
    anim.play("StopGesture")
    await anim.animation_finished
    anim.play("GuardStance")
```

## How the suit was made to deform cleanly

The rest pose is a T-pose, so the arms drop by about 75° in every animation. A plain skin of a tailored jacket tears and buckles at the shoulders, armpits and back when that happens. These steps fix it:

- The **chest and back panels** are weighted to the spine and collarbones rather than the upper arms. The weights are then smoothed across the panel, so the jacket moves as one piece.
- The **sleeve heads** tuck under a squarer shoulder line, and the shoulder joint moves gradually, so there's no bump or dent at the shoulders.
- The **upper legs** don't pull on the jacket above the hips, and the trousers are slimmed where the jacket covers them, so nothing shows through the back when he walks.
- The **lining** only exists at the open front. The rest of the inside of the jacket is the same black wool, so there's no red flash anywhere the body and sleeves meet.
- **Buttons, pocket square, pin and tie bar** are weighted as rigid pieces, so they never stretch.

## Height

He's built on the shared 1.60 m layout, then a smooth height warp stretches the legs (×1.22) and torso (×1.20) and broadens the frame (×1.08). The head is untouched. The same warp is applied to the skeleton, so the whole cast keeps identical bone names and hierarchy, and Godot retargeting handles the limb lengths.

## Technical specs

- Faces +Z in Godot, feet at Y=0, metres.
- 9 skinned meshes: Head, Eyes, Hair (beard), Earpiece, Hands, Jacket, ShirtTie, Trousers, Shoes.
- About 196k triangles. The suit is double-sided cloth with a lining, so it's the most detailed of the cast. Godot's automatic LODs reduce it at a distance.
- 20 standard PBR materials.
- Skeleton: Godot `SkeletonProfileHumanoid` names (every bone except the optional Jaw), T-pose rest.

## Validation that was actually run

- Khronos glTF-Validator: **0 errors**.
- Godot 4.5.1 import:
  - 55 bones, humanoid profile matches.
  - `GuardStance`, `Idle` and `Walk` loop; `StopGesture` plays once.
  - The bounding box is 1.81 m tall.
- Each animation was checked in Cycles and in Godot from the front, ¾, side and back.

## Rebuild

```bash
cd source
blender -b -P bouncer_build.py      # or: python bouncer_build.py  (pip install bpy)
```

Height and build are set by `LEG_S`, `TOR_S` and `XS` at the top of `bouncer_build.py`.
