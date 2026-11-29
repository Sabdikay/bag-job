# SWAT Operator: "bean-head" style, for Godot 4.x

An armored special-forces (SWAT) officer for the cast. He wears a full plate carrier and hard shoulder guards, and carries a full-size M4A1-style carbine. The carbine is a **real, separate object** with its own animations, so your main character can pick up and use the same gun. He has no brand names or logos; the only text on him is "SWAT".

He is about 1.70 m tall to the top of his helmet. His head and face are exactly the same size as the rest of the cast's.

## Files

| File | Purpose |
|---|---|
| `swat_operator.glb` | **Main Godot asset.** Skinned character, humanoid skeleton, embedded textures, 9 animations. The rifle is *not* inside it: it is attached at runtime (see below) |
| `swat_operator.blend` | Editable Blender project (all textures packed). A preview copy of the carbine is parented to his right hand here, for posing and renders only |
| `godot/swat/` | Ready-made Godot scene and script: `swat_operator.tscn` / `.gd` (class `SwatOperator`), plus `swat_demo.tscn` |
| `godot/cartoon_carbine/` | The carbine kit his script needs: `cartoon_carbine.tscn` / `.gd` (class `CartoonCarbine`), `cartoon_carbine.glb`, plus `carbine_demo.tscn` |
| `carbine_kit/` | The carbine's editable `cartoon_carbine.blend` (textures packed), its textures and previews |
| `previews/swat_model_hero.jpg` | Hero renders, front and back |
| `previews/swat_vest_shoulders.jpg` | Plate carrier and shoulder guards from five angles, plus the shoulders with his arms down |
| `previews/swat_model_turnaround.jpg` | Six angles in the base pose, without the rifle |
| `previews/swat_animations.jpg` | One frame from every animation |
| `previews/swat_in_godot.jpg` | Rendered **inside Godot 4.5.1** |
| `textures/` | The character's texture maps (also embedded in the .glb and packed in the .blend) |
| `source/` | Reproducible build: `swat_build.py`, `swat_anim.py` (animations, skinning), `swat_ik.py` (arm-pose solver), the shared style core, texture generator, rig/export and preview renderer. `source/carbine/` holds the carbine build. `swat_build.py` expects the carbine scripts in a sibling `carbine/` folder |

## Design

- **Head:** stern brows, a flat mouth and a boom-mic headset.
- **Helmet:** a black ballistic helmet with side rails, a night-vision mount and goggles with orange lenses.
- **Plate carrier:** fitted to his chest, with thick front and back plates, slim side bands and bound edges.
  - **Shoulder straps:** padded, lying on his shoulders, with buckles at the front.
  - **Front:** three rifle-magazine pouches with magazines showing, a radio with an antenna, an admin pouch and a black "SWAT" patch.
  - **Back:** a grab handle, large white "SWAT" lettering and a low utility pouch.
  - **Sides:** a pouch on each side band.
- **Shoulder guards:** two-piece hard guards strapped round each upper arm. They move with the arm, so his shoulders stay clean in every pose.
- **Clothes and gear:**
  - A navy ripstop uniform, neck gaiter, elbow pads, knee pads, gloves and lace-up boots.
  - A duty belt and a drop-leg pistol holster on his right thigh.

## Animations

The `_loop` suffix in the file becomes a looping animation on import, so Godot lists the names below.

| Name in Godot | Length | Type | What he does |
|---|---|---|---|
| `Idle` | 6 s | loop | Rifle at low ready, weight shifting, scanning |
| `Walk` | 1.07 s | loop | Tactical walk, rifle at low ready |
| `Run` | 0.67 s | loop | Running with the rifle held across his chest |
| `Aim` | 4 s | loop | Shouldered and aiming, bladed stance, slight sway |
| `Fire` | 1.5 s | once | Three-round burst with recoil kicks |
| `Reload` | 3.67 s | once | Drops the magazine, takes a fresh one from his chest pouch, slaps it in, hits the bolt release |
| `HandSignal` | 4 s | once | Rifle in one hand: fist "hold", then points forward "move up" |
| `KneelAim` | 4 s | loop | Drops to one knee and aims |
| `DoorKick` | 2 s | once | Front kick through a door, rifle up |

When he aims, his left hand holds the front of the magazine housing, a real close-quarters grip. When the rifle is lowered, the hand moves to the handguard. He runs the stock collapsed, the way officers do indoors; the script sets that for you.

## Using him in Godot

1. Copy **both** folders from `godot/` into your project root, so you get `res://swat/` and `res://cartoon_carbine/`. The paths matter, because his script loads the rifle from `res://cartoon_carbine/cartoon_carbine.tscn`.
2. Drop `res://swat/swat_operator.tscn` into a scene. The rifle attaches to his right hand by itself.
3. Open `swat_demo.tscn` to try him:
   - **1–7:** Idle, Walk, Run, Aim, KneelAim, HandSignal, DoorKick.
   - **Space or left click:** fire a burst.
   - **R:** reload.

```gdscript
@onready var swat: SwatOperator = $swat_operator

func _ready():
    swat.fired.connect(_on_swat_fired)   # muzzle Transform3D, once per bullet
    swat.aim()                           # Aim loop

func engage():
    swat.fire_burst()     # plays Fire, shoots 3 rounds in time with it, then goes back to Aim
    # swat.reload()       # plays Reload and refills the rifle; back to Idle when done
    # swat.play("Walk")   # any animation by name, with a 0.2 s blend

func _on_swat_fired(muzzle: Transform3D):
    # spawn your bullet or raycast here; muzzle.basis.z points backwards, so shoot along -muzzle.basis.z
    pass
```

`swat.gun` is the attached `CartoonCarbine`, if you want its signals (`ammo_changed`, `dry_fired`, `reload_finished` and others) or its settings.

## The carbine (also for your main character)

A full-size (85 cm) M4A1-style carbine in the same chunky cartoon style.

- **Look:**
  - Dark brushed gunmetal with textured polymer furniture.
  - A stubby scope with brass knobs, a vertical foregrip, a weapon light and a curved 30-round magazine.
  - Brass and orange accents on the pins, trigger, charging handle and safety selector.
- **Moving parts:** the bolt, charging handle, dust cover, trigger, magazine, collapsible stock, muzzle flash and ejected shell.
- **Its own animations:** `Idle`, `Shoot`, `ShootRapid` (7.5 shots/s), `Reload` and `DryFire`.

To give it to any humanoid character:

```gdscript
var gun := CartoonCarbine.attach_to($YourCharacter/.../Skeleton3D)   # parented to the RightHand bone
gun.automatic = true          # hold the trigger for full auto
gun.stock_collapsed = 0.0     # 0 = full length, 1 = collapsed (8 cm shorter)
gun.fired.connect(func(muzzle): pass)

gun.pull_trigger()            # semi: one shot; automatic: keeps firing until release_trigger()
gun.release_trigger()
gun.reload()                  # plays the reload; ammo refills when the new magazine seats
```

The script also exposes:

- **Settings:** `magazine_size` (30), `auto_rate`, `semi_cooldown`, `gun_kick`, `reload_cant` and `bright_flash`.
- **Signals:** `fired`, `shell_ejected`, `dry_fired`, `reload_started`, `reload_finished` and `ammo_changed`.

The grip offset in `attach_to` matches the cast's standard hand. If your character's hand differs, adjust `HAND_OFFSET` at the top of `cartoon_carbine.gd`.

## Checks

| Check | Result |
|---|---|
| Khronos glTF validator | 0 errors, 0 warnings for `swat_operator.glb` and `cartoon_carbine.glb` |
| Godot 4.5.1 import | Imports cleanly, with 56 humanoid skeleton bones and all 9 animations |
| Rifle | Semi-auto fires 1 shot; full auto fires 8 shots with 8 shells in 1 s; reload refills to 30; dry fire works |
| SWAT burst and reload | Burst fires 3 shots; reload goes back to 30 |
