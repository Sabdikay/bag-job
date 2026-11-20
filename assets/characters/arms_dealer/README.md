# Illegal Arms Dealer: "bean-head" style, 5'5", for Godot 4.x

An illegal arms dealer for the cast. He keeps his stock inside a long leather coat and carries a guitar case on his back that he can open into a street stall. He can deal, haggle, take your money and put his hands up when the police turn up. He has no brand names or logos anywhere.

He is 1.66 m (5'5") tall, stocky and broad through the chest. His head and face are exactly the same size as the rest of the cast's.

## Files

| File | Purpose |
|---|---|
| `arms_dealer.glb` | **Main Godot asset.** Skinned character with a guitar case and two props, humanoid skeleton, embedded textures, 17 animations |
| `arms_dealer.blend` | Editable Blender project (all textures packed) |
| `previews/arms_hero.png` | Hero render: flashing the coat open |
| `previews/arms_animations.jpg` | Idle, Lookout, CoatFlash, ShowPiece, Haggle (money, shrug) |
| `previews/arms_dealing.jpg` | Beckon, Talk, HandOver, TakeCash (receive, count, tuck away), Handshake, NoDeal, HandsUp |
| `previews/arms_case_walk_run.jpg` | SetUpShop, ShopIdle, PackUp, Walk, Run |
| `previews/arms_closeups.jpg` | Head close-ups: front, ¾, side, back |
| `previews/arms_turnaround.jpg` | Front, ¾, side and back in the idle pose |
| `previews/arms_in_godot.jpg` | Rendered **inside Godot 4.5.1** (every animation and a head close-up) |
| `textures/` | The texture maps (also embedded in the .glb and packed in the .blend) |
| `source/arms_build.py` | Reproducible build, including the pose targets |
| `source/arms_anim.py` | Animations, skinning, coat and case bones, prop bones |
| `source/arms_ik.py` | Numeric solver used for the arm poses |
| `source/money_build.py` | Banknote stack builder (shared with the Money Props kit) |
| `source/style_core.py`, `tex_gen.py`, `rig_and_export.py` | Shared style core, texture generator, rig/skin/export |
| `source/render_preview.py`, `render_lineup.py` | Preview renderers |

## Design

- **Head:** bald, with heavy dark brows and an old scar through his right brow.
  - A big black cartoon beard with a thick moustache. The beard has rounded clumps along the bottom and an opening for his mouth.
  - The beard stops in front of his ears, so the gold hoop in his left ear stays visible.
  - Round dark glasses with a thin wire frame.
- **Coat:** a long dark-brown leather coat, worn open, with a popped collar, lapels and a burgundy satin lining.
  - Inside it hang 12 throwables in elastic loops, three rows of two on each side:
    - smoke grenades with red, yellow and purple bands;
    - black flashbangs;
    - green frag grenades.
- **Clothes:** a charcoal turtleneck, olive cargo pants and lace-up black combat boots.
- **Guitar case:** a black hard-shell acoustic guitar case slung on his back by a strap over his right shoulder. It has three latches, a leather handle and a hinged lid. Inside is red velvet. **The case is empty**, ready for you to put stock in later.

## Animations

The `_loop` suffix in the file becomes a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Type | What he does |
|---|---|---|---|
| `Idle` | 6 s | loop | Arms folded, chin up, weight shifting, glancing about |
| `Walk` | 1 s | loop | The cast's standard walk |
| `Run` | 0.67 s | loop | Flat-out sprint, arms pumping |
| `Lookout` | 3.2 s | once | Arms folded, a quick look over each shoulder |
| `Beckon` | 3.2 s | once | "Psst, c'mere": palm up, index finger curls twice |
| `Talk` | 6 s | loop | Chatting: open-palm gestures with one hand, then both, nodding along |
| `CoatFlash` | 4 s | once | Grabs the front of his coat and swings it wide open to show the stock, then closes it |
| `ShowPiece` | 4.33 s | once | Reaches into his coat, shows a frag grenade on his palm, puts it back |
| `Haggle` | 5 s | loop | Talking price: "money" fingers rubbing, then a palms-up shrug |
| `HandOver` | 5 s | once | Pulls a grenade from his coat and holds it out; it's taken from his palm |
| `TakeCash` | 6.67 s | once | Palm out for the money, riffles through the stack, tucks it inside his coat |
| `Handshake` | 3.67 s | once | Seals the deal: three firm pumps and a nod |
| `NoDeal` | 3.33 s | once | Waves the offer away with a head shake |
| `SetUpShop` | 6 s | once | Swings the case off his back, lays it on the ground, opens the lid, gestures "take a look", folds his arms |
| `ShopIdle` | 6 s | loop | Arms folded behind the open case, glancing about and down at it |
| `PackUp` | 6 s | once | SetUpShop in reverse: closes the case and slings it back on |
| `HandsUp` | 3.2 s | loop | Caught: hands up beside his head, trembling, eyes darting |

The one-shot dealing animations start and end in the folded-arms `Idle` pose, so they blend straight back into it.

### The case in Godot

The case moves on its own bones, so there is no code to write. While he is selling from the ground, keep him on the `ShopIdle` loop, because every other animation puts the case back on his back:

```gdscript
@onready var anim: AnimationPlayer = $arms_dealer.find_child("AnimationPlayer", true, false)

func open_stall():
    anim.play("SetUpShop")
    await anim.animation_finished
    anim.play("ShopIdle")

func close_stall():
    anim.play("PackUp")
    await anim.animation_finished
    anim.play("Idle")

func sell():
    anim.play("HandOver")
    await anim.animation_finished
    anim.play("TakeCash")
    await anim.animation_finished
    anim.play("Idle")
```

On the ground, the case lies 0.70 m in front of him with the open side facing the customer. To fill it with stock later, attach your items with a `BoneAttachment3D` on the `GuitarCase` bone. They'll then follow the case through `SetUpShop` and `PackUp`.

## The props need no code

Each prop is skinned to its own helper bone. Every animation keys that bone's scale: **1** where the prop is used, **0.001** (hidden inside the hand) everywhere else.

| Prop | Helper bone (parent) | Visible in |
|---|---|---|
| Frag grenade | `PropGrenade` (`RightHand`) | `ShowPiece`, `HandOver` |
| Banded stack of cash | `PropCash` (`RightHand`) | `TakeCash` |

If you retarget animations from **other** files onto him, those won't hide the props. Either key the prop bones' scale in them, or hide the meshes from code (`CH_PropGrenade`, `CH_PropCash`).

## Rigging notes

- **Coat front panels:** each panel rides on its own extra bone, which swings it open from the shoulder.
  - `CoatL` and `CoatR` (children of `Chest`) carry the upper part of each panel.
  - `CoatLowL` and `CoatLowR` (children of the thighs) carry the skirt. This way the bottom of the coat still follows his legs when it's closed, in `Walk`, `Run` and the squat in `SetUpShop`.
  - The throwables in the coat move rigidly with the lining.
- **Guitar case:** three extra bones.
  - `GuitarCase` (child of `UpperChest`) moves the whole case.
  - `CaseLid` is the lid hinge.
  - `CaseStrap` shrinks the strap away once the case is off his back.
- The coat, turtleneck, pants and boots use bone-heat weights computed on a voxel body proxy.
- His beard, brows, glasses and earring are rigid to `Head`.
- The mouth isn't rigged.

## Technical specs

- Faces +Z in Godot, feet at Y=0, metres.
- 14 skinned meshes: Head, Eyes, Face (beard, moustache, brows, mouth, scar, earring), Shades, Turtleneck, Coat (with its stock), Hands, Pants, Shoes, the guitar case, case lid and case strap, and the two props.
- About 211k triangles. Godot's automatic LODs reduce it at a distance.
- Standard PBR materials. The glasses lenses are alpha-blended.
- Skeleton:
  - Godot `SkeletonProfileHumanoid` names (every bone except the optional Jaw).
  - 9 extra bones: 4 for the coat, 3 for the case and 2 for the props.
  - T-pose rest.

## Validation that was actually run

- Khronos glTF-Validator: **0 errors**.
- Godot 4.5.1 import:
  - 64 bones (55 humanoid bones plus 9 extra); the humanoid profile matches.
  - All 17 animations import, with the loop flags as in the table above.
  - Every material has its textures.
- Every animation was checked in Cycles and in Godot.

## Rebuild

```bash
cd source
blender -b -P arms_build.py      # or: python arms_build.py  (pip install bpy)
```

The pose targets (folded arms, coat edges, reaching into the coat, the case strap, handle and lid, beckon, talk, hand-over, cash, handshake, wave-off, hands up) are in `targets()` in `arms_build.py`. After changing them:

1. Run `arms_ik.py`.
2. Paste its `POSES[...]` lines into `arms_anim.py`.
3. Rebuild.
