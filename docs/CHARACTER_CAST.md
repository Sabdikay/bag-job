# Imported character cast

The following reusable actors are placed in Test Room:

| Actor / scene | Location | Imported animations |
| --- | --- | --- |
| `jewelry_salesman.tscn` | East aisle `(6.5, 0, 3.5)` | Idle, Greet, PointShowcase, ShowRing, InspectLoupe, PresentNecklace, Walk |
| `mafia_boss.tscn` | East aisle `(9.5, 0, -0.8)` | Idle, Beckon, FingerWag, CountCash, AdjustTie, BellyLaugh, Walk |
| `regular_citizen.tscn` | Northwest aisle `(-9, 0, -4)` | Idle, Walk, Wave, PhoneScroll, SipCoffee, HandsUp, Cower, Flee |
| `regular_citizen_2.tscn` | Northwest aisle `(-6.5, 0, -8.7)` | Idle, Walk, ShopWalk, Wave, Selfie, Shocked, HandsUp, Cower, Flee |
| `street_dealer.tscn` | Northwest corner `(-10.5, 0, -8.5)` | Idle, Lookout, Psst, HandOff, PhoneCall, Walk, Run |

Scenes live in `scenes/characters/`. Walk up, aim at a character and press **E**
to select the next animation shown in the prompt. All 38 clips from these five packages are accessible.
One-shot gestures return to Idle; loops continue until the next selection.
Walk/run/flee are pose previews in place, not new navigation or reaction AI.
A room restart restores Idle and authored placement. Dead/knocked-out actors
cannot change animation. The interactions use the existing host-owned E route;
preview selection is not replicated as a multiplayer animation state.

`npc_animation_showcase.gd` extends the existing character controller;
`npc_animation_interaction.gd` exposes selection through its body collider.
Future gameplay can call `play_animation(clip)` on these actors. Imported clips
retain their loop flags, helper-bone prop scales and original textures.
Jewelry, loupe, necklace, cash, coffee and phone props are cosmetic. Handheld
prop meshes are excluded from humanoid damage surfaces, including while hidden.

The GLBs and asset READMEs were extracted from the four user-supplied character
ZIPs on 2026-11-18. Their READMEs are reference documentation, not agent rules.
No build scripts were executed or Blender dependency installed.

Verification with Godot 4.7.2:

```sh
godot --headless --editor --path . --import --quit
godot --headless --fixed-fps 60 --path . --script res://tests/cast_animations_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/cast_clearance_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/round_restart_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/npc_ragdoll_smoke.gd
```

The cast test samples every animation, checks track bindings and helper-bone
scales, one-shot completion, interaction, dead-state rejection and room reset.
A rendered lineup was inspected with ShowRing, CountCash, SipCoffee and PhoneCall.

Placement clearance is checked at five times in every clip against layer-1
room geometry/NPC bodies and layer-3 physical objects, with 1.5 cm margin.
The check includes the standing capsule, fitted body regions and visible
helper-bone props. Support floors and the actor’s own body are excluded.
Re-run it when moving these actors or adding nearby furniture. It checks the
authored layout; furniture deliberately moved into a character remains governed
by its existing collision and carry rules.


## Bouncer, Security Guard and Sales Assistant

These existing assets were compared byte-for-byte with the user-supplied ZIPs
on 2026-11-18. The GLBs already contained all 19 clips; their actor scenes now
expose them through the same E interaction:

| Scene | Animations |
| --- | --- |
| `bouncer.tscn` | Idle, GuardStance, StopGesture, Walk |
| `security_guard.tscn` | Idle, IdleRadio, RadioTalk, Walk, WalkRadio |
| `sales_assistant.tscn` | Idle, IdleElegant, Walk, CheckoutTyping, PresentRingBox, Welcome, Wave, HairTuck, Giggle, ClapDelighted |

The bouncer and security guard still patrol by default. A selected preview
holds them in place so patrol logic does not overwrite the clip. Their one-shot
gestures restore patrol afterward; after the last preview, E offers Resume patrol.
Restart restores the authored default behavior. The assistant returns to Idle
after one-shot gestures. The security radio is visible for IdleRadio, WalkRadio
and RadioTalk and hidden for empty-handed/armed poses. Her ring-box visibility
still follows the animation's helper-bone tracks. The security guard's existing
matte material import adjustment is preserved.

`existing_cast_animations_smoke.gd` verifies all 19 clips, prop visibility,
track binding, preview motion, one-shot recovery, restart and resumed patrol.
The other 38 clips are covered by `cast_animations_smoke.gd`; all eight
actors are checked by `cast_clearance_smoke.gd` at their authored positions.
A rendered lineup was inspected in StopGesture, RadioTalk and PresentRingBox.


Regular Citizen 2 was imported from the user-supplied ZIP on 2026-11-18. Her
phone appears in Selfie and her shopping bag in ShopWalk through the authored
helper-bone scales. Wave and Shocked return to Idle. All nine clips use the same
E preview control; Walk, ShopWalk and Flee preview in place. Her scene shares
hit detection, injuries, ragdoll death and round-reset behavior with the cast.
The asset README is reference documentation; no packaged build scripts ran.
The animation test checks all nine clips and props, in-room E interaction,
death rejection and restart; clearance checks include her animation poses and
visible props. A rendered Selfie pose was inspected in the actual room.

## Arms Dealer

`scenes/characters/arms_dealer.tscn` places the supplied Arms Dealer in Test
Room's southwest aisle at `(-7, 0, 8)`, facing into the room. Aim at him and
press **E** to cycle all 17 imported animations. The prompt names the next clip.
His explicit preview order is:

`Idle → Lookout → Beckon → Talk → CoatFlash → ShowPiece → Haggle → HandOver →
TakeCash → Handshake → NoDeal → HandsUp → SetUpShop → ShopIdle → PackUp → Walk → Run`

`arms_dealer_animation.gd` extends the existing showcase controller. Most
one-shots return to Idle. SetUpShop instead settles into ShopIdle so the open
case stays on the ground; PackUp closes it and returns it to his back before
Idle. Keep the SetUpShop → ShopIdle → PackUp sequence when using his prefab
elsewhere. In Auirel, E opens the Arms Dealer's menu. Grenade browsing uses
CoatFlash and ShowPiece, with the selected prop attached to the grenade bone.
The sale completes when HandOver releases the prop. Selecting a firearm opens
the case through SetUpShop and ShopIdle. Both display models sit within the
case lining. On purchase, the dealer crouches, lifts the selected model and
hands it forward while the case stays open. The sale charges and equips the
weapon at release. An interrupted handoff returns the model to the case.
PackUp returns the case to his back. See [Grenades](GRENADES.md).

The coat panels, inside stock, grenade, cash, case, lid and strap preserve the
imported helper-bone tracks, visibility and loop flags. Animation import uses
60 FPS. Existing world lighting applies normally. Walk and Run preview in place.
The prefab uses shared movement collision, mesh-fitted damage, injuries,
physical death and round reset. Case/lid/strap meshes are excluded from the
humanoid damage profile, like other handheld props, so the case does not
enlarge his torso's hit surface.

The GLB and [asset README](../assets/characters/arms_dealer/README.md) were
extracted unchanged from `ArmsDealer_Godot_Character.zip` on 2026-11-20. Textures
are embedded in the GLB. The README is asset reference, not agent instructions;
no packaged build scripts ran and no Blender dependency was added.

Verification:

```sh
godot --headless --editor --path . --import --quit
godot --headless --fixed-fps 60 --path . --script res://tests/arms_dealer_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/cast_clearance_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/cast_animations_smoke.gd
```

The dedicated test samples all 17 clips, loop flags, track bindings and helper
scales; checks case opening/closing continuity, actual player E interaction,
head hits, case exclusion, injuries, death and restart cleanup. The clearance
test includes his body, every clip and the animated case/lid/strap as well as
the handheld props. Preview selection uses the existing host-owned interaction
and remains unreplicated, like the other Test Room previews.

Godot 4.7.2 import, the dedicated 17-clip test, all-cast clearance and the
existing 38-clip cast regression passed on 2026-11-20. Rendered Idle, CoatFlash,
TakeCash and ShopIdle poses were inspected in the actual room. Headless runs
also emitted the existing macOS system-certificate diagnostic; assertions
completed with no failures.

## SWAT operator

`scenes/characters/swat_operator.tscn` places the operator in Test Room's
northeast aisle at `(10.4, 0, -8.35)`. Aim at him and press **E** to cycle
Idle, Walk, Run, Aim, Fire, Reload, HandSignal, KneelAim, and DoorKick.
Walk and Run play in place. Fire settles into Aim, and the other one-shots
return to Idle. The preview control uses the existing host-owned interaction.

The supplied carbine GLB attaches to the right hand. Its muzzle flash,
casing and magazine animate with the operator's Fire and Reload clips.
The operator uses the cast's fitted damage surfaces, ragdoll and round
restart.

The two GLBs under `assets/characters/swat/` come from the supplied
`SWAT_Godot_Character.zip`. The package README is an asset reference.
Both GLBs use 60 FPS animation sampling and embedded Basis Universal
textures. [Godot glTF texture import modes](https://docs.godotengine.org/en/4.7/classes/class_gltfstate.html#enum-gltfstate-handlebinaryimagemode)

Run `tests/swat_operator_smoke.gd` and `tests/cast_clearance_smoke.gd`
with Godot 4.7.2 in headless mode at a fixed 60 FPS.

## Bouncer 2

`scenes/characters/bouncer_2.tscn` places the second bouncer near the west
aisle in Test Room at `(-4.7, 0, 3.8)`. Aim at him and press **E** to preview
Idle, ArmsCrossed, Earpiece, GuardStance, StopGesture, and Walk. Walk previews
in place. Earpiece and StopGesture play once and return to Idle. A room restart
restores his spawn and GuardStance. He uses the shared collision, fitted hit
surfaces, injuries, and ragdoll.

At Auirel he guards the west side of the entrance. His routine uses both guard
poses, short walks, and the earpiece check. He greets the player in Idle and
uses StopGesture during a gunshot alarm.

The [GLB and asset reference](../assets/characters/bouncer_2/) came from the
user-supplied `Bouncer2_Godot_Character.zip`. The GLB retains its embedded PBR
textures, 55-bone rig, and authored loops. Godot imports the animations at
60 FPS. The export scripts and Blender file are outside the game project.

Run `tests/existing_cast_animations_smoke.gd`, `tests/cast_clearance_smoke.gd`,
and `tests/auirel_population_smoke.gd` with Godot 4.7.2 in headless mode at a
fixed 60 FPS.


## Undercover Detective

The supplied `Undercover_Detective_Godot.zip` provides the detective's GLB,
embedded textures, and all 17 character clips. The reusable prefab at
`scenes/characters/undercover_detective.tscn` uses the project's revolver,
fitted hit surfaces, and ragdoll. The revolver moves from the shoulder
holster to his hand at the authored draw cue. The shield moves between his
belt and hand during ShowBadge. Damage can trigger HitReact or a ragdoll
death. A knockout uses the authored fall, downed loop, and GetUp.

He stands by the back wall, west of the safe, in Test Room. Aim at him
and press E to cycle the 17 clips in order. In Auirel he starts on the east
pavement and follows a public patrol. Pressing E during patrol shows his badge.
See [Auirel population](AUIREL_POPULATION.md) for his response to disturbances.

Run `tests/undercover_detective_smoke.gd` and `tests/cast_clearance_smoke.gd`
with Godot 4.7.2 in headless mode at a fixed 60 FPS.


## Accountants

Harold, Nina, and Victor use the supplied `Accountants_Godot.zip` models with
their embedded textures, 21 animations each, and rigged work props. Press
**E** on any of them along Test Room's back wall to preview their clips
in place. The included handoff animation shows the cash stack leaving the
hands at the authored cue.

In Auirel, all three work in the computer office next to the manager's
room. Their routines use the supplied calculators, ledgers, bills, cash,
and stamp. Nina has the included desk and sliding chair for her authored
sitting, typing, stamping, and standing animations. Use **E** to talk to any
of them during office work. They share the cast's injuries and ragdolls.

Run `tests/accountants_smoke.gd` and `tests/cast_clearance_smoke.gd` with
Godot 4.7.2 in headless mode at a fixed 60 FPS.
