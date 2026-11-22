# Cartoon Revolver: "bean-head" style prop for Godot 4.x

A stainless double-action revolver with a 6" barrel, made in the same style as the cast and the Cartoon Pistol. It's a generic design with no real brand or markings. It has:
- a brushed-stainless frame, a 6" barrel with a full underlug and a vented rib, and adjustable rear sights
- a red front-sight insert
- a six-shot cylinder that fills the frame window, with a swing-out crane and an ejector rod
- a realistic hammer and trigger
- a black rubber grip: smooth semi-gloss on top, stippled side panels and finger grooves, and a red base cap. The rubber stops at a curved edge, so the frame around the hammer and latch stays silver.

It is fully animated: double-action and single-action shots, cocking, dry fire, and a speedloader reload. A drop-in Godot script drives the cylinder and the rounds, so it behaves like a real revolver in your game.

## How it behaves

- **The cylinder turns the right way, chamber by chamber.** Each trigger pull (or cock) turns it one chamber (60°), counter-clockwise seen from the shooter, like a real S&W. The script keeps adding the turns, so the cylinder keeps going round and never snaps back or repeats one canned spin.
- **Chamber order is tracked.** Six shots empty the six chambers in order. The 7th pull clicks (DryFire). If you reload, then cock and fire single-action, the right chamber goes off.
- **You can count the rounds.** Each shot empties the chamber that fired. Seen from behind (the shooter's view), one round fewer shows in the cylinder after every shot, down to none (see `previews/revolver_rounds_left.jpg`).
  - If you prefer realism, set `show_spent_cases = true`. Fired chambers then keep a spent case, as on a real revolver.
- **Nothing flies out when it fires.** A revolver keeps its cases. They only come out in the reload.
- **Speedloader reload (2.8 s):**
  1. The thumb works the latch and the support hand pushes the cylinder out.
  2. Muzzle up: the palm strikes the ejector rod and the six cases drop out, each on its own path.
  3. Muzzle down: the speedloader brings six fresh rounds in along the cylinder axis, the knob is twisted, and the empty loader is pulled away.
  4. The palm swings the cylinder shut and rolls it one chamber until it locks.
- **Ready for hands.** The gun carries two IK targets (see below). The left one follows every step of the reload.

## Files

| File | Purpose |
|---|---|
| `cartoon_revolver/cartoon_revolver.glb` | **Main Godot asset.** Meshes, materials, embedded textures, bones and 5 animations |
| `cartoon_revolver/cartoon_revolver.gd` | `CartoonRevolver` controller: fire, cock, reload, cylinder and chambers, hand targets, signals |
| `cartoon_revolver/cartoon_revolver.tscn` | Ready-made scene: the script plus the model. **Instance this in your game** |
| `cartoon_revolver/revolver_demo.tscn` + `revolver_demo.gd` | Test scene (press F6) |
| `cartoon_revolver/ghost_hand.gd` | `GhostHand`: see-through placeholder hand to preview the hand targets (demo only) |
| `cartoon_revolver/lookdev_rig.gd` | The lighting rig used by the demo (the same one as in the Style Kit) |
| `cartoon_revolver.blend` | Editable Blender file (textures packed) |
| `textures/` | All texture maps (albedo / normal / roughness), also embedded in the .glb |
| `previews/` | Renders and Godot screenshots |
| `source/` | Build scripts: `revolver_build.py`, `revolver_rig.py`, `prop_mesh.py`, `prop_tex.py`, `style_core.py`, `tex_gen.py`, `render_prop.py`, `render_bench_revolver.py` |

## Quick start in Godot

1. Copy the `cartoon_revolver/` folder into your project as `res://cartoon_revolver/`. The scenes reference that path.
2. Open `revolver_demo.tscn` and press **F6**. Controls:
   - **Left mouse or Space:** fire
   - **C:** cock the hammer
   - **R:** reload
   - **H:** show or hide the placeholder hands
   - **V:** shooter's view (count the rounds) or orbit view
   - **Right-drag:** orbit the camera
   - **Wheel:** zoom
3. In your game:

```gdscript
@onready var gun: CartoonRevolver = $CartoonRevolver

func _ready():
    gun.fired.connect(_on_gun_fired)

func _unhandled_input(e):
    if e.is_action_pressed("shoot"): gun.fire()
    if e.is_action_pressed("cock"): gun.cock()
    if e.is_action_pressed("reload"): gun.reload()

func _on_gun_fired(muzzle: Transform3D):
    var from := muzzle.origin
    var to := from - muzzle.basis.z * 100.0          # -Z is the shooting direction
    var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
    if hit: print("hit ", hit.collider)
```

To put it in a cast character's right hand (they all share the same rig):

```gdscript
var gun := CartoonRevolver.attach_to($bouncer2/Bouncer2/Skeleton3D)
```

### `CartoonRevolver` API

| | |
|---|---|
| `fire()` | Double-action shot, or an instant single-action shot if cocked. Clicks if the next chamber is empty |
| `cock()` | Thumbs the hammer back (the cylinder turns one chamber) |
| `reload(force := false)` | Speedloader reload; ignored if full unless `force` |
| `get_aim_transform()` | Muzzle position and direction (-Z) at rest, without the cosmetic kick |
| `get_hand_target(left := true)` | IK target node for the support hand (left) or the shooting hand (right) |
| `get_chambers()` | Six bools: which chambers hold a live round (e.g. for a HUD cylinder) |
| `ammo`, `capacity`, `is_reloading()`, `is_cocked()` | State |
| `double_action_cooldown` | Minimum time between double-action shots (0.32 s) |
| `gun_kick` / `reload_tilt` | Turn off when your character's arm animation moves the gun itself |
| `show_spent_cases` | Off: fired chambers look empty. On: they keep a spent case |
| `bright_flash` | Unshaded, additive flash with no shadow (on by default) |

| Signal | When |
|---|---|
| `fired(muzzle_transform)` | The frame the hammer falls and the flash appears. Spawn your bullet, raycast and sound here |
| `dry_fired` | Click on an empty chamber |
| `cocked` | Hammer back, ready for a single-action shot |
| `reload_started`, `reload_finished` | Start and end of the reload (`reload_finished` comes after Idle starts, so you can fire straight away) |
| `reload_step(step)` | `open`, `eject`, `loader_in`, `seated`, `loader_off`, `close`, `locked`, `done`. Use them for sounds, hand poses, or to spawn a physics speedloader |
| `cases_ejected(cylinder_transform)` | The ejector kicks the cases out (for a sound or physics cases) |
| `ammo_changed(ammo, capacity)` | For the HUD |

## Adding hands to the reload

The model has two hand-target bones that ride on the gun:

- **`HandIK_L`** is the support hand, animated through the whole reload.
  - It holds the right hand in a two-hand grip.
  - Under the frame, it pushes the cylinder out.
  - Muzzle up, the palm strikes the ejector rod.
  - It fetches the speedloader, brings it in and twists it.
  - It pulls the loader away, then swings the cylinder shut with the palm and rolls it until it locks.
- **`HandIK_R`** is the shooting hand wrapped round the grip.

Both are children of the gun's `Recoil` bone, so they follow the gun's kick and tilts. Each target's axes:
- origin = palm centre
- **+Y** = along the fingers (wrist to knuckles)
- **+Z** = out of the palm, towards what it holds
- the thumb is on +X for the right hand and -X for the left

`gun.get_hand_target(true)` returns a `BoneAttachment3D` that follows `HandIK_L`. Use it as your arm IK target:

```gdscript
# Godot 4.5: SkeletonIK3D on the character (Godot 4.6+: TwoBoneIK3D works the same way)
var ik := SkeletonIK3D.new()
ik.root_bone = "LeftUpperArm"
ik.tip_bone = "LeftHand"
character_skeleton.add_child(ik)
ik.target_node = ik.get_path_to(gun.get_hand_target(true))
ik.override_tip_basis = true          # the hand takes the target's rotation
ik.start()
```

Your rig's hand bone will have its own axis convention. If the hand comes out rotated, add a child `Node3D` under the target with a fixed rotation and point the IK at that child.

Two common setups:
- **First person:** mount the gun on the camera or arms root, not on a hand bone. IK both hands to the two targets, and keep `gun_kick` / `reload_tilt` on, so the gun animates and the arms follow.
- **Third person:** attach the gun to the RightHand bone with `attach_to()`. Pass `tilt = false` if the character's own reload animation moves the arm, and IK only the left hand.

Use `reload_step` to switch finger poses (open hand, pinch on the loader, flat palm) at the right moments.

## Animations

| Clip | Length | What happens |
|---|---|---|
| `Idle` | 1.0 s | Rest pose, loaded. Every other clip starts and ends here |
| `Shoot` | 0.47 s | Double-action pull: the trigger brings the hammer back and turns the cylinder 60°. **Shot at 0.117 s:** hammer falls, muzzle flash and cylinder-gap spit, muzzle flips up 11° |
| `DryFire` | 0.4 s | The same pull ending in a click |
| `Cock` | 0.4 s | Thumbs the hammer back (holds cocked; `fire()` then drops it instantly) |
| `Reload` | 2.8 s | The speedloader reload described above |

The cylinder tracks in the clips show the turn for one shot. The controller turns them off and drives the `Cylinder` bone itself, so the rotation adds up shot after shot.

## Structure (inside the .glb)

```
Revolver / Skeleton3D
  Root
    Recoil        RevolverFrame (+ grip), Muzzle (Node3D, -Z forward)
      Hammer      RevolverHammer
      Trigger     RevolverTrigger
      Crane       RevolverCrane (swings out to the left)
        Cylinder  RevolverCylinder
          Ejector RevolverEjector
            Case0-5   LiveRound<k> / SpentCase<k> (one chamber each)
          FreshRounds, SpeedLoader (only during the reload)
      MuzzleFlash MuzzleFlashFX
      HandIK_R, HandIK_L (hand targets, no mesh)
AnimationPlayer
```

- **Origin = middle of the grip.** The muzzle points to Godot's **-Z** and **+Y** is up.
- Real size: 29.5 cm long and 17 cm tall. About 36.5k triangles. Tileable procedural textures with albedo, roughness and normal maps.

## Checks done

- Khronos glTF-Validator: **0 errors, 0 warnings**.
- Godot 4.5.1, tested by script at a fixed 60 fps:
  - the cylinder adds 60° per pull, and the chamber under the hammer (measured from the meshes) always matches the logic
  - six shots fire chambers 1, 2, 3, 4, 5, 0 in turn; the 7th pull dry-fires
  - each shot hides one live round; no case leaves the gun while shooting
  - the reload reveals the fired cases, ejects them, loads six, and ends with ammo 6
  - every `reload_step` fires in order
  - cock followed by a single-action shot fires the right chamber
  - both hand targets come through with the documented axes
- Rendered in Blender (Cycles) and Godot from all sides, plus the shooter's view and the reload with placeholder hands.
