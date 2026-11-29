# Physical furniture

In Godot 4.7.2 press F5 and choose **Play offline** in Test Room. The chair,
table and display case sit to the left of the spawn near the wide route.
Approach a side and aim at the object. Use **E** to grip or release and **WASD**
to move. **LMB** throws a liftable object. While holding the chair, look up
to raise it over a surface, then look down or press **E** to place it. **R**
keeps its existing reset or reload binding. Move sideways to turn a held prop.

The 7 kg chair lifts. The 26 kg table and 76 kg cabinet stay on the floor.
Try pulling each backward, pushing toward a wall, and then taking a side
step. The cabinet moves more slowly and stays upright. The camera can look
around independently. Hands remain on the prop, sprint and jump are
disabled, and the equipped weapon is stowed while the slot is occupied.
An unreachable grip releases both hands.

The Test Room desk and display case use separate collision shapes for their
visible parts. They settle through the physics solver after release. Bullet
marks are placed on the rendered surface and move with the furniture.

You can move furniture while wearing the jewelry duffel in Auirel. Press **E**
to release the furniture, then hold **G** to throw the duffel.

## Inspector

Attach `PhysicalFurniture` to a `RigidBody3D` with a `Collision` child and a
visual model. Use layer and mask 5 for world and loot contacts. The script
uses the existing physical carry slot and full-body arm IK.

| Property | Meaning |
| --- | --- |
| `mass` | Godot rigid-body mass in kilograms. It affects lift eligibility, responsiveness and drag speed. |
| `can_be_lifted` | Allow lifting when the player has sufficient strength and the collider diagonal is at most 1.55 m. |
| `can_be_dragged` | Allow a floor grip when the object cannot be lifted. |
| `grip_points` | Optional list of grip roots. Place each root on the edge with local +Z facing out and +Y facing above the gripping surface. Place `LeftGrip` and `RightGrip` at the wrist anchors. An empty list derives four sides from the collision bounds. |
| `movement_resistance` | Higher values reduce movement speed and acceleration. |
| `grip_strength_required` | Minimum effort needed to take either grip. |
| `keep_upright` | Lock pitch and roll while retaining yaw. |
| `throwable` and `throw_speed` | Enable a throw from lift or carry and tune the impulse. |
| `physics_material_override` | Set floor friction and bounce. |
| `furniture_grip_strength` on the player | Maximum effort and basis for the lift and speed limits. |

Lift transitions to carry as the prop reaches hand height. Drag keeps
gravity and drives only horizontal motion. Both use bounded forces on the
rigid body. Release keeps the current momentum. Throw adds an impulse.
The host validates the ray, range, weight and single ownership, then
replicates the prop pose and grip for the other players. Both wrists follow
the contact frame and the fingers curl over the furniture edge.

## Changed files

- `scripts/gameplay/physical_furniture.gd`, `carryable_loot.gd` and
  `loot_carrier.gd` implement the grip, movement and shared carry slot.
- `scripts/test_player.gd` and `scripts/networking/network_world.gd` connect
  player movement, hand IK and host replication.
- `scenes/levels/furniture_test_props.tscn` places the examples in
  `scenes/greybox_test_room.tscn`.
- `auirel_movable_furniture.gd`, `auirel_furniture_layout.gd` and
  `auirel_display_case.gd` apply the same mechanics in Auirel.
- The two furniture smoke scripts and `tests/auirel_smoke.gd` cover the new
  interactions and the shop regression.

## Verification

Run the furniture and Auirel smoke scripts in the pinned engine. The
furniture smoke checks lift, both hand targets, placement, throw, weight,
wall contact, uneven terrain and automatic release. The local two-process
ENet test checks guest lift and throw, cabinet drag, exclusive ownership and
pickup after the guest disconnects. Run the host and client commands in
separate terminals.

```powershell
godot --headless --path . --fixed-fps 60 --script res://tests/physical_furniture_smoke.gd
godot --headless --path . --script res://tests/auirel_smoke.gd
godot --headless --path . --script res://tests/physical_furniture_network_smoke.gd -- --furniture-host
godot --headless --path . --script res://tests/physical_furniture_network_smoke.gd -- --furniture-client
```

For a packaged multiplayer playtest, use matching builds on two machines.
Host a friends-only lobby, join it from the second account and enter Test
Room. Have the guest lift and throw the chair while the host watches their
hands, then swap roles and drag the cabinet against a wall. Try to claim a
prop held by the other player. Disconnect while holding it and verify the
remaining player can pick it up again. Steam and packaged multiplayer
still require this playtest.
