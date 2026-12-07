# Heist Robber

During play, open **Esc → Персонаж (Character)** and choose **Heist Robber**
or **CoolGuy**. The choice applies immediately and is saved in the local
profile. In Test Room and Auirel the player keeps their position, health,
and equipment when the body changes.

Press **M** on any playable character to put on or remove the balaclava.
Heist Robber rolls his balaclava up when he removes it. The left hand reaches
for the fold and follows it as the knit rolls over the face. With a weapon
drawn, the right hand stays on its grip. During a reload or another
hand action the fabric still rolls. The character's head and mask render
in mirrors and from other players' views. A room restart removes
the mask. The mask stays at its current setting when travelling offline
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
authored sight and grip positions even after a switch against cover. Once
aim is settled, mouse turns keep the sights on the camera centerline.
The lower neck and mask hem are fitted inside the standing collar.
When sprinting, holding a weapon, looking down in a deep crouch (or crouching
as Heist Robber, whose raised collar otherwise sits at camera height), the
local camera shows the front panels of the selected garment. The robber
keeps his red tracksuit and zipper, and CoolGuy keeps his black knit sweater.
The hem follows the hips as the legs stride beneath it. Empty hands swing
into the lower sides of the view during a sprint. Looking down shows
the animated sleeves alongside the front of the garment. Mirrors and other
players see the full animated garment.

Detachable magazines drop clear after extraction. The support hand reaches
to the belt for the replacement and follows it into the magazine well.
The Remington 870 loads through its shell port and the AA-12 handles its
drum as a single piece. The Beretta, M1911 and Desert Eagle share their
model-specific wrist and finger poses across the owner and body views,
including the slide rack on a supported empty reload. A sidearm frees the
support hand when it holds a smoking prop. A long gun keeps the prop at the
mouth. A prop that's already at the mouth leaves the support hand available
to move the balaclava. Reloading takes priority over that gesture.

After a hip-fire shot, the mirror and other players see the arms brace and
the weapon recoil before the character returns to the carry pose. The firing
pose uses the same confirmed shot event as the weapon animation.

## Verification

- Run `tests/body_fire_pose_smoke.gd` headless with `--fixed-fps 60` for
  sleeve rotation stability and visible hip-fire motion across both avatars
  and every equipped weapon.
- Run `tests/weapon_handoff_smoke.gd` headless with `--fixed-fps 60` for
  both avatars, magazine drops in both views, wrist reach, sidearm smoking,
  and mask transitions. In a packaged co-op session, watch a second player's
  tactical and empty sidearm reloads, a rifle magazine drop, and mask and
  smoking gestures. Confirm the held prop never takes the firing hand.

- Run `tests/heist_robber_smoke.gd` headless with `--fixed-fps 60` for the
  character menu, mask gesture, animation selection, hitbox binding, and
  shared gun and grenade paths. It also checks the standing and crouched
  look-down view for both characters.
- Run the same script in two processes with `-- --avatar-host` and
  `-- --avatar-client` to verify the host's saved choice and live updates
  for both players over local ENet.
- For packaged multiplayer, start a Test Room session with two builds on
  protocol v25. Select a different character on each peer.
  Press M on both peers and check that the other player
  sees the model and mask update. Restart the round and check that both
  players keep their character choice and the masks roll up.
