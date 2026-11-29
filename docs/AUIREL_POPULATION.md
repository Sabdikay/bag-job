# Auirel population

`scenes/levels/auirel.tscn` instances the reusable
`scenes/levels/auirel_population.tscn`. Enter Auirel from the lobby or Test Room's
travel button to see the full cast. The population belongs to this offline
walkthrough; Test Room retains its existing animation preview interactions.

## Roles

| Character | Routine |
| --- | --- |
| Mafia Boss | Usually sits in the desk chair counting cash or smoking. After several minutes, briefly visits the showroom near the office, speaks with the salesman and returns to his chair. His lit cigar stays at his mouth. |
| Security Guard | Watches the safe, walks around the office, and checks his radio. Reports player gunfire before drawing his pistol. |
| Bouncer | Stands outside on the east side of the front doors, checks the plaza, and welcomes visitors in a relaxed Idle pose. Tries to stop a reported shooter with punches. |
| Bouncer 2 | Guards the west side of the front doors from outside. Alternates between ArmsCrossed and GuardStance and checks his earpiece. E greets the player in Idle. Joins the other bouncer when dispatch identifies the shooter. |
| Officer | Patrols the west/east streets, north/south branches and both shopping pavements. He carries a Glock and joins the response to player gunfire. |
| Undercover Detective | Walks a public route between the east avenue, west district, and shopfront. E shows his badge. He checks nearby disturbances and draws only when he identifies the player as the shooter. |
| Harold | Sits at the second computer desk. Counts cash, checks bills, uses his calculator, and writes in his ledger. |
| Nina | Sits at the first computer desk. Types and reviews the ledger, then stands before reacting to an alarm. |
| Victor | Works on foot beside the two seated accountants. Checks figures, updates his ledger, and counts cash. |
| Jewelry Salesman | Shows rings and necklaces, inspects pieces with his loupe, checks cases, and walks over to greet an entering player. |
| Sales Assistant | Types behind the checkout, tidies her hair, visits the showroom and presents a ring box. Welcomes visitors who speak to her and chats with the salesman. |
| Regular Citizen | Walks across the public district, drinks coffee, browses windows and checks his phone. Avoids both alleys. |
| Regular Citizen 2 | Walks and shop-walks across the public district, takes selfies and pauses to browse. Avoids both alleys. |
| Elderly Man | Strolls with his cane, tips his cap, reads the newspaper and feeds pigeons at the west bench. |
| Jogger | Stretches, jogs across the east side of the shopping street, checks her watch and pauses for water. |
| Office Worker | Checks the time, takes calls, hails a taxi from the south pavement and takes a seated phone break on the original south bench. |
| Courier | Carries a parcel between the east pavement, side street and crossing. |
| Street Dealer | Starts behind the rear doors, spends most of his routine in the back and shady alleys, and visits the street for customers. Approaches citizens, gestures and sometimes performs HandOff. Uses Psst near a player; E answers with HandOff. Seeing a close officer interrupts even a conversation: he runs to an alley hideout behind buildings and waits there before resuming. |

All imported animation libraries remain on the original character prefabs.
Routine markers select contextual clips instead of cycling every clip on a
timer. One-shot gestures can settle back to Idle before the next duty.
Staff conversations use paired rendezvous points, facing, alternating gestures
and short overhead text. These lines have no voice audio. Dealer offers and
handoffs with other NPCs are ambient presentation. Player handoffs sell joints
and cigars for pocket cash and add them to Q. See [Quick bar](QUICK_BAR.md).

NPCs open and close their mouths while their dialogue is showing,
including greetings, staff conversations, dealer offers and security lines.
Movement follows the line's text/duration, with wider vowels, closed-lip
consonants and pauses at spaces/punctuation. It settles to the original face
after the line ends or is replaced. Fleeing, knockout and death cancel speech;
dead or unconscious actors cannot start another line. This is text-timed
animation, not audio-driven lip sync or new voice recordings.

Gunshots and frag explosions interrupt nearby routines. Citizens react with
shock, raised hands or cowering, then flee; the dealer runs. Actual player
gunfire also starts the coordinated response below.
When the player breaks a storefront pane by hand, nearby Street Citizens with
a clear view can watch, film, mime a call for help or shake a cane. Their next
routine resumes after the reaction. The elder's pigeons scatter during alarms.

The supplied Street Citizens pack provides the four GLBs, clips, skinned props
and pigeon visuals. Auirel runs them through its own navigation, combat
reactions and schedules. The pack's two Regular Citizen GLBs match those
already in the project. The officer's collar follows the neck, the tie moves
with the front of the shirt, and the belt radio moves as one piece so its
antenna stays outside the fabric.

## Composition and navigation

- `ambient_profile.gd` defines a cast prefab, role, walking speed and body size.
  Pedestrian profiles may provide clip-specific speeds, a greeting, incident
  reactions and a map seat reference. The original bench meshes are part of
  the district GLB. Their existing collision bodies also provide anchors,
  with per-character offsets that fit the imported seated clips.
  Its ordered `ambient_stop.gd` children define destination, facing (+Z), action,
  travel clip, dwell time, seated flag and optional line. Edit these markers in the population
  scene to tune routes without changing imported assets.
- `auirel_crowd_navigation.gd` samples real world, furniture and corpse collision
  into 0.4 m AStar grids over the full district's accessible streets and alleys. It reserves 0.49 m
  of horizontal clearance, rejects solid furniture and walls, and prefers
  pavement to the road. One grid is restricted to public streets; civilians and
  police use it for normal movement and fleeing. The dealer uses the full grid.
  The salesman stays inside during routine duties. Both bouncers have short
  outdoor routes beside the front doors and can leave them to pursue a shooter.
  The courier's route is limited to public streets on the east side.
  Both path shortcuts and replans preserve these boundaries. Discontinuous
  curb edges are blocked so routes cross at the authored ramps. Sampling is
  spread over physics frames at scene entry.
  This grid is for Auirel's mostly level floors, pavements and curb ramps;
  additional floors or stairs need a separate navigation design.
- `auirel_ambient_actor.gd` wraps the existing character prefab in one physical
  `CharacterBody3D` capsule. Physical movement, swept path shortcuts and local
  separation keep actors out of walls and help them pass other actors and the
  player. Blockage triggers a local collision resample and another path attempt;
  nearby actors are temporarily reserved in the replanned route. An unreachable
  duty is skipped rather than teleporting through an obstacle. Fleeing keeps
  trying an escape rather than abandoning danger for a customer offer.
- `auirel_population.gd` coordinates shop entry greetings, conversations, officer
  visibility, citizen encounters and escape destinations. The dealer's hideouts
  are behind the store and in the eastern shady alley. Escape scoring strongly
  penalizes routes passing close to the officer and rewards cover. He waits
  20–30 seconds out of sight before returning to his alley routine. If the officer
  follows into sight, he attempts another escape. He remains physically present
  in cover rather than visibly despawning.
- `auirel_detective.gd` uses the same crowd pathing for patrol, investigation,
  and the last place the player was seen. Seeing the player shoot triggers a
  warning, draw, aim, and return fire with the shared revolver. Solid cover,
  smoke, and flash blindness prevent fire. He holsters and resumes patrol
  after losing the suspect. Gunfire he cannot see and nearby explosions
  prompt a public-street investigation.
- The three accountants reuse fitted hitboxes, dialogue, and ambient reactions.
  Nina and Harold use the two existing computer desks and office chairs.
  Nina uses the authored typing clip and Harold uses seated variants of his
  cash and ledger work. Victor works nearby on foot. The seated accountants
  play StandUp before reacting and resume work after the office is quiet.
- `npc_mouth_cigar.gd` attaches the existing cigar/smoke asset to the boss's Head
  bone, using a lip offset fitted to that model's `M_MouthLine`, below the
  moustache, with the unlit end inserted about 9 mm into his lips. It leaves his
  authored arm and finger animations intact. The existing officer cigar in Test
  Room is separate.
- `npc_speech_mouth.gd` fits a private `SpeechOpen` blend shape to the imported
  `M_MouthLine` / `M_Lips` surfaces. The cast has no jaw bones or facial morphs,
  so this adds a small opening while preserving all other geometry, skin
  weights, material references and animation tracks. Assets on disk and shared
  imported meshes are unchanged. The seated boss uses a smaller opening around
  his cigar. The actor's existing `say()` method starts both the bubble and
  mouth timer; no dialogue caller needs its own animation logic.
- `npc_seated_pose.gd` creates private animation variants with seated hips,
  thighs, shins and feet while preserving the imported upper-body, cash and
  face tracks. Imported clips remain intact. Seating blends toward the actual
  chair; standing returns to a clear point beside it before locomotion resumes.
  The boss's conversation markers are near his office, so a visit does not
  become a long walk across the showroom. The routine provides 120 seconds of
  cash counting, 75 seconds of seated smoking, a brief visit, then another
  120-second seated cash session. Travel, dialogue and small timing variation
  affect the interval between visits.

Occupied-chair collision exceptions apply to both the physics solver and the
furniture's custom recovery/sweep queries. Extra query exclusions use weak
references, so disappearing peers do not leave invalid body lookups. Inactive
corpse bones have both collision layer and mask disabled; their world/prop
collision activates only at death. This prevents hidden bones pushing furniture
while the living boss sits in it.

The wrapper forwards damage to the prefab; fitted skin hitboxes, injuries,
bleeding, eyes and physical corpses continue to use their shared implementations.
The shared `died` signal stops the wrapper immediately and releases its standing
capsule, so a corpse cannot keep following a patrol or join a conversation.
Knockout pauses movement and recovery restores exactly one standing capsule.
The boss's cigar stops emitting smoke while unconscious or dead.

Only an `OfflineMultiplayerPeer` creates this population. There is no new client
authority, multiplayer NPC replication or networked schedule state. Traveling
away and returning constructs a fresh population with the scene.

## Police patrols

The patrol sedan carries Becker, Reyes, and Hale. The SUV carries Doyle,
Novak, and Vargas. Each crew uses the district road loop, parks for short
foot patrols, and uses the imported seating, walking, radio, and duty clips.

A confirmed player shot can prompt the store guard to radio dispatch.
Both cruisers answer with their lightbars and spatial sirens. They reserve
separate stops and check room for all available crew to disembark. Crews
follow the walking grid toward the report, can open the store's front doors,
and fire their revolvers when they have a clear line to the suspect. They
holster, board, and resume patrol after the scene clears.

The street officer and security guard join on foot with the shared Glock
model, sounds, reload, and hit tracing. Both bouncers converge on the shooter
near the store and punch within reach. Cover and smoke can break contact.
These responses run in Auirel's offline walkthrough.

Run `tests/auirel_police_smoke.gd` headless at 60 fixed FPS. Add
`-- --inside` to start the gunfire test inside the showroom.

## Validation

Run these checks after headless import with Godot 4.7.2:

```sh
Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_population_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_street_citizens_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/undercover_detective_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/accountants_smoke.gd
Godot --headless --path . --script res://tests/auirel_smoke.gd
Godot --headless --path . --script res://tests/auirel_weapon_travel_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/npc_ragdoll_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/corpse_shooting_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/physical_furniture_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/npc_speech_smoke.gd
Godot --headless --fixed-fps 60 --path . --script res://tests/npc_eye_motion_smoke.gd
```

The population test checks all authored routes and clips, physical clearance
over 360 simulated seconds, the seated pose and stationary chair, rare office
visits/return, all four public street directions, alley exclusion, staff/boss
conversations, entry greetings and their cooldown, dealer/citizen encounters,
player offers, hiding out of police sight, real shot reactions, knockout
recovery and death/corpse behavior.
The Street Citizens test checks the new stops, 160 simulated seconds of public
routes, the flock and the storefront witness event. It verifies that all 61
new clips play through the four routines and their reactions.
The 2026-11-22 run passed Bouncer 2's schedule, clearance, interaction and
alarm checks. The full run reproduced the same 15 navigation and staff
behavior failures as the run before his addition.
The speech test checks the cast's faces, private morph geometry, unchanged
non-mouth surfaces/materials/skin bindings, actual dialogue-driven movement,
silence, replacement lines, punctuation, knockout/recovery and death. The
existing eye-motion regression also passes. Silent/speaking close-ups were
rendered in the real Auriel scene for the salesman, assistant, bouncer and boss.
The existing Auirel test covers travel, doors, glass, jewelry, duffels, moving
furniture and shooting. The existing Auirel and weapon travel tests report
headless shutdown object warnings; the furniture test also reports resource
cleanup warnings. Their assertions pass. These warnings do not appear in the
population test.

Office, cashier and entrance placements were also rendered with desktop
Forward+ and inspected, including the boss's lip attachment and the assistant's
checkout pose, seated cash counting and the closer bouncer's neutral welcome.
Arbitrary furniture rearrangements or a player deliberately
blocking a narrow passage can delay a routine; actors wait, replan or skip a
blocked duty rather than clip through bodies.

Shared collision changes also have local two-process ENet regression checks:
`npc_ragdoll_network_smoke.gd` with `-- --npc-host` / `-- --npc-client`, and
`physical_furniture_network_smoke.gd` with `-- --furniture-host` /
`-- --furniture-client`. These cover host/client corpse dragging, restart,
furniture carrying/throwing and disconnect. Both paired scenarios passed.
Start each client promptly after its host is listening: the furniture harness
has a short frame deadline, and a delayed client startup can time out.
Packaged two-machine verification
remains a separate check: host/join Test Room, carry and release furniture,
kill and drag an NPC from the guest, then restart and disconnect/rejoin.
Auirel's ambient population itself remains offline.
