# Heist Robber

During play, open **Esc → Персонаж (Character)** and choose **Heist Robber**
or **CoolGuy**. The choice applies immediately and is saved in the local
profile. In Test Room and Auirel the player keeps their position, health,
and equipment when the body changes.

Press **M** to pull down or roll up the balaclava. The left hand reaches
for the fold and follows it as the knit rolls over the face. With a weapon
drawn, the right hand stays on its grip. During a reload or another
hand action the fabric still rolls. The character's head and mask render
in mirrors and from other players' views. A room restart rolls
the mask up. The mask stays at its current setting when travelling offline
between Test Room and Auirel.

The model and embedded textures come from the supplied
`Heist_Robber_Godot.zip`. The reusable scene is
`scenes/characters/heist_robber.tscn`. The player uses the kit's Idle, Walk,
Run, CrouchIdle, CrouchWalk, ArmedIdle, ArmedWalk, Aim, Fire, and ThrowGrenade
clips. Fire follows a confirmed shot. The throw clip follows the game's
existing pin hold, wind-up, release, and follow-through. Weapons, reloads,
grenade physics, and damage use the existing gameplay systems. Hitboxes,
footsteps, body attachments, and the first-person gloves and sleeves bind
to the selected skeleton.

The tracksuit uses continuous skinned sleeves and ribbed cuffs in both
views. The stripes are drawn on the cloth, so they follow it through elbow
bends and reloads. The first-person grip solver keeps each elbow on its
own side while following the weapon grips and reload movements.
Each first-person elbow follows its own glove below and behind the grip,
including the nearer firing hand on the rifle. Redrawing a gun uses its
authored sight and grip positions even after a switch against cover. The lower neck and
mask hem are fitted inside the standing collar on the player model.
<<<<<<< HEAD
Both avatars have a closed waistline in the local view while sprinting,
holding a weapon, or looking steeply down in a crouch (and throughout
Heist Robber's crouch, whose raised collar otherwise sits at camera height).
The full upper garment still renders in mirrors and for other players.
=======
When sprinting, holding a weapon, or looking down in a deep crouch, the
local camera shows the front panels of the selected garment. The robber
keeps his red tracksuit and zipper, and CoolGuy keeps his black knit sweater.
The hem follows the hips as the legs stride beneath it. Mirrors and other
players see the full animated garment.
>>>>>>> a2b7666 (feat: Introduce FirstPersonTorso class for improved first-person garment rendering and update related references)

## Verification

- Run `tests/heist_robber_smoke.gd` headless with `--fixed-fps 60` for the
  character menu, mask gesture, animation selection, hitbox binding, and
  shared gun and grenade paths. It also checks the standing and crouched
  look-down view for both characters.
- Run the same script in two processes with `-- --avatar-host` and
  `-- --avatar-client` to verify the host's saved choice and live updates
  for both players over local ENet.
- For packaged multiplayer, start a Test Room session with two builds on
  the same protocol version. Select a different character on each peer.
  Switch each peer to Heist Robber, press M, and check that the other player
  sees the model and mask update. Restart the round and check that both
  players keep their character choice and the masks roll up.
