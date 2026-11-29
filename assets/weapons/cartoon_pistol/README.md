# Cartoon Pistol: "bean-head" style prop for Godot 4.x

A chunky, friendly, toy-like compact pistol made in the same style as the Cool Guy, Officer and Security Guard. It's a generic design with no real brand or markings. It has:
- a satin gunmetal slide with rear serrations, a chamfered top and sights
- a stippled polymer frame with finger grooves and an oversized trigger guard
- a stubby flared barrel with a dark bore
- bright orange accents (magazine baseplate, magazine release, front sight dot)
- brass accents (trigger, pins, levers, front stud)

It is fully animated: shooting, recoil, rapid fire, reload and dry fire. A drop-in Godot script is included, so firing works in your game straight away.

## Files

| File | Purpose |
|---|---|
| `cartoon_pistol/cartoon_pistol.glb` | **Main Godot asset.** Meshes, materials, embedded textures, bones and 5 animations |
| `cartoon_pistol/cartoon_pistol.gd` | `CartoonPistol` controller: fire, automatic fire, reload, ammo, signals |
| `cartoon_pistol/cartoon_pistol.tscn` | Ready-made scene: the script plus the model. **Instance this in your game** |
| `cartoon_pistol/pistol_demo.tscn` + `pistol_demo.gd` | Test scene (press F6): fire, reload, switch between semi and auto, orbit the camera |
| `cartoon_pistol/lookdev_rig.gd` | The lighting rig used by the demo (the same one as in the Style Kit) |
| `cartoon_pistol.blend` | Editable Blender file (textures packed) |
| `previews/` | Renders and the Godot test video |
| `source/` | Build scripts: `pistol_build.py`, `pistol_rig.py`, `prop_tex.py`, `style_core.py`, `tex_gen.py`, `render_prop.py` |

## Quick start in Godot

1. Copy the `cartoon_pistol/` folder into your project as `res://cartoon_pistol/`. The scenes reference that path; if you put it somewhere else, open the `.tscn` files and fix the paths.
2. Open `pistol_demo.tscn` and press **F6**. Controls:
   - **Left mouse or Space:** fire
   - **R:** reload
   - **F:** switch between semi and auto
   - **Right-drag:** orbit the camera
   - **Wheel:** zoom
3. In your game, instance `cartoon_pistol.tscn`, then use it from code:

```gdscript
@onready var gun: CartoonPistol = $Hand/CartoonPistol

func _ready():
    gun.fired.connect(_on_gun_fired)

func _unhandled_input(e):
    if e.is_action_pressed("shoot"): gun.pull_trigger()
    if e.is_action_released("shoot"): gun.release_trigger()
    if e.is_action_pressed("reload"): gun.reload()

func _on_gun_fired(muzzle: Transform3D):
    var from := muzzle.origin
    var to := from - muzzle.basis.z * 100.0          # -Z is the shooting direction
    var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
    if hit: print("hit ", hit.collider)
```

### `CartoonPistol` API

| | |
|---|---|
| `pull_trigger()` / `release_trigger()` | Semi: one shot per pull. Auto (`automatic = true`): fires while held |
| `fire()` | One shot. Plays DryFire if empty; ignored while reloading or during the cooldown |
| `reload()` | Plays Reload; `ammo` refills when it ends |
| `get_aim_transform()` | Muzzle position and direction (-Z) at rest, without the cosmetic kick |
| `ammo`, `magazine_size`, `automatic`, `auto_rate` (shots/s), `semi_cooldown` | Settings |
| `gun_kick` | Turn off if your character's arm animation already provides the recoil |
| `bright_flash` | Makes the flash unshaded and additive, with no shadow (on by default) |

| Signal | When |
|---|---|
| `fired(muzzle_transform)` | The exact frame the flash appears. Spawn your bullet, raycast and sound here |
| `shell_ejected(transform)` | When the case leaves the port. Use it for a casing sound or a physics casing |
| `dry_fired` | Trigger pulled on an empty magazine |
| `reload_started`, `reload_finished` | Start and end of the reload |
| `ammo_changed(ammo, magazine_size)` | For the HUD |

## Animations

| Clip | Length | What happens |
|---|---|---|
| `Idle` | 1.0 s | Rest pose. Every other clip starts and ends here |
| `Shoot` | 0.4 s | Trigger pull. **Shot at 0.05 s:** flash, slide slams back, barrel unlocks and tilts, gun kicks up 13° and back 1 cm. The spent case flies out to the right and the slide returns |
| `ShootRapid` | 0.167 s, **looping** | One automatic cycle (6 shots/s at speed 1). The script changes the speed for other rates |
| `Reload` | 1.4 s | Gun cants, the magazine drops out, a new one slams in, the slide is racked |
| `DryFire` | 0.33 s | The trigger clicks on an empty magazine |

The flash and the spent case are real meshes in the model. They are scaled to ~0 when not in use, so they need no extra setup.

## Structure (inside the .glb)

```
Pistol / Skeleton3D
  Recoil       (whole-gun kick; pivot at the web of the hand)
    PistolFrame   + Muzzle (Node3D, bullet spawn, -Z forward) + ShellEject (Node3D)
  Slide        PistolSlide (with sights)
  Barrel       PistolBarrel
  Trigger      PistolTrigger
  Magazine     PistolMagazine (body + orange baseplate)
  MuzzleFlash  MuzzleFlashFX
  Casing       ShellCasing
AnimationPlayer
```

- **Origin = grip point**, the middle of the palm. The muzzle points to Godot's **-Z** (forward) and **+Y** is up.
- Size: 22.6 cm long (including the baseplate) and 15.6 cm tall, about 1.2× a real compact, so it reads well in the cartoon hands.
- 17k triangles; 11 materials (gunmetal, barrel steel, bore, polymer, stipple, brass, orange, sight white, magazine steel, two flash materials). Textures are tileable and procedural, with albedo, roughness and normal maps.

## Putting it in a character's hand

1. In the character scene, add a `BoneAttachment3D` under its `Skeleton3D` and set the bone to `RightHand`.
2. Instance `cartoon_pistol.tscn` as its child.
3. Rotate and offset it until the grip sits in the palm. The pistol's origin is already the grip point, so usually only the rotation needs work. Keep the barrel pointing where the character aims.
4. Our characters don't have aim or shoot poses yet. Those are the natural next step: an Aim pose plus a matching arm kick, keyed in the same rig.

## Look and import tips

- Use the **Forward+** renderer with the lighting from `lookdev_rig.gd`: a sky in the WorldEnvironment and AgX tone mapping. Metal needs something to reflect.
- Godot imports animations at 30 fps by default. Every event is built to survive that. For even smoother recoil, select the `.glb` → Import → Animation → FPS = 60 → Reimport.
- The gunmetal is a satin finish (metallic 0.55), so it still reads as metal under modest game lighting.

## Checks done

- Khronos glTF-Validator: **0 errors, 0 warnings**.
- Godot 4.5.1 import, tested with a script at a fixed 60 fps:
  - all 5 clips import, and only ShootRapid loops
  - `fired` fires on the flash frame from the muzzle, pointing straight down -Z
  - 1 s of automatic fire = 7 shots and 7 cases
  - reload refills the magazine; an empty magazine plays DryFire
- Rendered in Blender (Cycles) and Godot from all sides, plus close-ups.
