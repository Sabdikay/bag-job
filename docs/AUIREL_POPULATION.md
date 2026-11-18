# Auirel population

`scenes/levels/auirel.tscn` instances the reusable
`scenes/levels/auirel_population.tscn`. Enter Auirel from the lobby or Test Room's
travel button to see the full cast. The population belongs to this offline
walkthrough; Test Room retains its existing animation preview interactions.

## Roles

| Character | Routine |
| --- | --- |
| Mafia Boss | Counts cash and adjusts his tie in the safe office, visits the showroom, speaks with the salesman, then returns. His lit cigar stays attached to his mouth during work and gestures. |
| Security Guard | Watches the safe, walks around the office, and checks/reports on his radio. |
| Bouncer | Guards the main entrance, checks the door area, and welcomes nearby visitors. |
| Officer | Patrols the north pavement, pauses to check the entrance, and returns west. No cigar. |
| Jewelry Salesman | Shows rings and necklaces, inspects pieces with his loupe, checks cases, and walks over to greet an entering player. |
| Sales Assistant | Types behind the checkout, tidies her hair, visits the showroom and presents a ring box. Welcomes entering visitors and chats with the salesman. |
| Regular Citizen | Walks between pavement stops, drinks coffee, browses windows and checks his phone. |
| Regular Citizen 2 | Walks and shop-walks along the pavement, takes selfies and pauses to look around. |
| Street Dealer | Watches street corners and makes phone calls. Uses Psst near a player; E answers with HandOff. Runs away when an unobstructed nearby officer is within six metres. |

All imported animation libraries remain on the original character prefabs.
Routine markers select contextual clips instead of cycling every clip on a
timer. One-shot gestures can settle back to Idle before the next duty.
Staff conversations use paired rendezvous points, facing, alternating gestures
and short overhead text. These lines have no voice audio. Dealer offers and
handoffs are ambient presentation; they do not buy, sell or grant inventory.

Gunshots interrupt nearby routines: citizens react with shock, raised hands or
cowering, then flee; the dealer runs; security reports by radio and the bouncer
signals to stop. These are ambient reactions, not new armed combat AI.

## Composition and navigation

- `ambient_profile.gd` defines a cast prefab, role, walking speed and body size.
  Its ordered `ambient_stop.gd` children define destination, facing (+Z), action,
  travel clip, dwell time and optional line. Edit these markers in the population
  scene to tune routes without changing imported assets.
- `auirel_crowd_navigation.gd` samples real world, furniture and corpse collision
  into a 0.4 m AStar grid over this district's walking area. It reserves 0.49 m
  of horizontal clearance, rejects solid furniture and walls, and prefers
  pavement to the road. Sampling is spread over physics frames at scene entry.
  This grid is for Auirel's mostly level floors, pavements and curb ramps;
  additional floors or stairs need a separate navigation design.
- `auirel_ambient_actor.gd` wraps the existing character prefab in one physical
  `CharacterBody3D` capsule. Physical movement, swept path shortcuts and local
  separation keep actors out of walls and help them pass other actors and the
  player. Blockage triggers a local collision resample and another path attempt;
  an unreachable duty is skipped rather than teleporting through an obstacle.
- `auirel_population.gd` coordinates shop entry greetings, conversations, officer
  visibility and escape destinations. The dealer prefers routes that avoid
  passing the officer and resumes duties after reaching safety. If the officer
  follows him to his escape point, he attempts another escape.
- `npc_mouth_cigar.gd` attaches the existing cigar/smoke asset to the boss's Head
  bone, using a lip offset fitted to that model. It leaves his authored arm and
  finger animations intact. The existing officer cigar in Test Room is separate.

The wrapper forwards damage to the prefab; fitted skin hitboxes, injuries,
bleeding, eyes and physical corpses continue to use their shared implementations.
The shared `died` signal stops the wrapper immediately and releases its standing
capsule, so a corpse cannot keep following a patrol or join a conversation.
Knockout pauses movement and recovery restores exactly one standing capsule.
The boss's cigar stops emitting smoke while unconscious or dead.

Only an `OfflineMultiplayerPeer` creates this population. There is no new client
authority, multiplayer NPC replication or networked schedule state. Traveling
away and returning constructs a fresh population with the scene.

## Validation

Godot 4.7.2 headless import and these checks pass:

```sh
Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_population_smoke.gd
Godot --headless --path . --script res://tests/auirel_smoke.gd
Godot --headless --path . --script res://tests/auirel_weapon_travel_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/npc_ragdoll_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/corpse_shooting_smoke.gd
```

The population test checks all authored routes and clips, physical clearance
over 150 simulated seconds, the boss's office return, street patrol completion,
staff/boss conversations, entry greetings and their cooldown, dealer offers and
escape, real shot reactions, knockout recovery and death/corpse behavior.
The existing Auirel test covers travel, doors, glass, jewelry, duffels, moving
furniture and shooting. Its headless shutdown reports a glass MP3 playback
resource leak; its assertions pass. The weapon travel test also reports a
shutdown object warning. Neither warning appeared in the population test.

Office, cashier and entrance placements were also rendered with desktop
Forward+ and inspected, including the boss's lip attachment and the assistant's
checkout pose. Arbitrary furniture rearrangements or a player deliberately
blocking a narrow passage can delay a routine; actors wait, replan or skip a
blocked duty rather than clip through bodies.
