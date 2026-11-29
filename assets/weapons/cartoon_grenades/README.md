# Cartoon Grenades: HE, smoke and flashbang props for Godot 4.x

Three real-size hand grenades in the same style as the cast, the Cartoon Pistol and the Cartoon Revolver. They are generic designs with no real brand or markings, and they share one fuze assembly:

| | Body | Size |
|---|---|---|
| **HE grenade** | Round olive-drab steel body with an equator weld seam and a yellow HE band | 6.3 cm wide, 8.6 cm tall with the fuze |
| **Smoke grenade** | Slate sheet-metal canister with rolled rims, emission holes on the top and bottom, a white band and a pale top (white smoke) | 6.3 × 13.8 cm |
| **Flashbang** | Black steel tube with three staggered rows of ports (you can see the charge through them) and grey end caps | 4.6 × 13.6 cm |

Each one has:
- a zinc fuze with a striker housing and a knurled collar
- a curved steel safety lever that follows the body
- a split pin through the fuze lugs, and a pull ring

All three are animated (pull the pin, release the lever) and have a drop-in Godot script. That script handles physics, the fuse, signals for your damage / blinding / AI code, and the effects: an explosion, a flash or a smoke cloud.

## Files

| File | Purpose |
|---|---|
| `cartoon_grenades/he_grenade.glb`, `smoke_grenade.glb`, `flashbang.glb` | **Models.** Meshes, materials, embedded textures, bones and 3 animations each |
| `cartoon_grenades/he_grenade.tscn`, `smoke_grenade.tscn`, `flashbang.tscn` | **Ready-made grenades.** `CartoonGrenade` (RigidBody3D) with the model and a collision shape |
| `cartoon_grenades/cartoon_grenade.gd` | `CartoonGrenade` controller: pin, lever, throw, fuse, detonation, signals, hand targets |
| `cartoon_grenades/grenade_fx.gd` + `fx/*.png` | `GrenadeFX`: explosion, flash and smoke effects, plus the smoke line-of-sight helpers |
| `cartoon_grenades/grenade_demo.tscn` + `grenade_demo.gd` | Test yard (press F6) |
| `cartoon_grenades/lookdev_rig.gd` | The lighting rig used by the demo (the same one as in the Style Kit) |
| `he_grenade.blend`, `smoke_grenade.blend`, `flashbang.blend` | Editable Blender files (textures packed) |
| `textures/` | All model texture maps (albedo / normal / roughness), also embedded in the .glb files |
| `previews/` | Renders and Godot screenshots |
| `source/` | Build scripts (`grenade_build.py`, `grenade_rig.py`, `fx_textures.py`, shared helpers, render scripts) |

## Quick start in Godot

1. Copy the `cartoon_grenades/` folder into your project as `res://cartoon_grenades/`. The scenes reference that path.
2. Open `grenade_demo.tscn` and press **F6**:
   - **1 / 2 / 3:** choose HE / smoke / flashbang
   - **Hold left mouse:** pull the pin
   - **Release:** throw at the point under the mouse
   - **Right mouse:** cook it (the lever flies off in your hand and the fuse starts)
   - **Q:** roll it underarm
   - **C:** clear the yard
3. In your game:

```gdscript
const HE := preload("res://cartoon_grenades/he_grenade.tscn")
var held: CartoonGrenade

func take_grenade():
    held = HE.instantiate()
    $Camera3D/HandSocket.add_child(held)        # held = frozen, it just follows the hand
    held.exploded.connect(_on_exploded)

func _unhandled_input(e):
    if e.is_action_pressed("grenade"): held.pull_pin()
    if e.is_action_released("grenade") and held:
        held.throw(-$Camera3D.global_basis.z * 14.0 + Vector3.UP * 3.0)
        held = null

func _on_exploded(pos: Vector3, radius: float):
    for enemy in get_tree().get_nodes_in_group("enemies"):
        var d: float = enemy.global_position.distance_to(pos)
        if d < radius: enemy.take_damage(100.0 * (1.0 - d / radius))
```

### `CartoonGrenade` API

| | |
|---|---|
| `pull_pin()` | Plays PullPin; the ring and pin come out. Still safe while the lever is held |
| `release_lever()` | Cooking: the lever flies off in the hand and the fuse starts |
| `throw(velocity, spin = random)` | Unfreezes it, moves it to the scene root and throws it. Releases the lever if the pin is out. **With the pin still in it is a dud** |
| `drop()` | Lets go without a throw |
| `detonate()` | Sets it off now |
| `is_live()`, `time_left()`, `state` | `SAFE`, `PIN_PULLED`, `LIVE`, `SPENT` |
| `get_hand_target(left)` | IK targets: right = throwing hand over the lever, left = the hand that pulls the ring (follows it during PullPin) |
| `kind` | `HE`, `SMOKE` or `FLASH` (already set in each scene) |
| `fuse_time` | Below 0 = default: HE 3.5 s, flashbang 1.5 s, smoke 1.2 s |
| `blast_radius` (6 m), `flash_radius` (14 m) | Passed with the signals; the effect sizes follow them |
| `smoke_duration` (16 s), `smoke_radius` (4 m), `smoke_color` | Smoke settings; change the colour for coloured smoke |
| `effects` | Turn off to use your own effects |
| `physics_lever` | The lever leaves as a small physics body that clinks on the ground |
| `free_after_explosion` | HE removes itself after the bang |

| Signal | When |
|---|---|
| `pin_pulled` | The pin clears the lugs |
| `lever_released(transform)` | The lever comes off: the fuse is running (play the "ping") |
| `thrown(velocity)` | Leaves the hand |
| `bounced(speed)` | Hits something (for clink sounds) |
| `exploded(position, radius)` | HE: apply damage / knock-back / camera shake |
| `flashed(position, radius)` | Flashbang: blind whoever is close and looking (see below) |
| `smoke_started(position)`, `smoke_finished` | Smoke grenade |
| `detonated(kind, position)` | Any of the three |

### Gameplay helpers

```gdscript
# how blinded a viewer is (0..1): distance, where they look, and walls in between
var s := CartoonGrenade.flash_strength(camera.global_transform, pos, radius, get_world_3d().direct_space_state)

# smoke: AI can't see through it
if GrenadeFX.smoke_blocks(get_tree(), enemy_eyes, player_chest): return   # hidden
var thick := GrenadeFX.smoke_density(get_tree(), point)                   # 0..1
```

The demo shows all of this: a white screen fade for the flash, camera shake for the HE, and fuse status on screen.

## Effects

| | |
|---|---|
| HE | Bright flash and light, then fireball → dark smoke column, a dust ring along the ground, fragment sparks, and a scorch mark (Decal: Forward+ / Mobile renderers) |
| Flashbang | Blinding white burst and light, sparks, a puff of smoke; the spent body keeps smoking for a few seconds |
| Smoke | A hissing jet, then a thick cloud that builds over ~4 s, lasts `smoke_duration`, then thins out. It follows the canister if it is still rolling |

The effects use CPU particles and billboard textures in `fx/`. They work with every renderer and clean themselves up.

## Animations (each grenade)

| Clip | Length | What happens |
|---|---|---|
| `Idle` | 1.0 s | Rest pose |
| `PullPin` | 0.6 s | The finger hooks the ring and flips it out, then pulls the pin straight out of the lugs (out at 0.4 s) and carries ring and pin away. The script hides them afterwards |
| `Release` | 0.4 s | The striker flips the lever out and it flies off spinning. With `physics_lever` (the default) a physics lever takes over at 0.1 s |

## Structure (inside each .glb)

```
<Grenade> / Skeleton3D
  Root       GrenadeBody (body + fuze)
    Lever    GrenadeLever (pivot at its hook on top of the fuze)
    Pin      GrenadePin
      Ring   GrenadeRing
    HandIK_R, HandIK_L (hand targets, no mesh)
AnimationPlayer
```

- **Origin = middle of the body.** Godot +Y is up (the fuze is on top), the lever faces -Z, and the ring hangs on -X.
- Hand target axes: +Y along the fingers (wrist to knuckles), +Z out of the palm.
- Triangles: HE 16k, smoke 13k, flashbang 21k. Tileable procedural textures with albedo, roughness and normal maps (painted steel with a few chips, zinc, lever steel).

## Checks done

- Khronos glTF-Validator: **0 errors, 0 warnings** on all three .glb files.
- Godot 4.5.1, tested by script at a fixed 60 fps, for each grenade:
  - all 3 clips import, and both hand targets exist
  - PullPin hides the pin and ring and emits `pin_pulled`
  - throw unfreezes it and releases the lever; a physics lever flies off
  - the fuse counts from the release
  - HE emits `exploded` and frees itself
  - the flashbang emits `flashed` and stays spent and smoking
  - the smoke emits `smoke_started`, and `smoke_density` / `smoke_blocks` report the cloud
  - `flash_strength` is higher when looking at the flash and 0 out of range
- Rendered in Blender (Cycles) and Godot (all three effects).
