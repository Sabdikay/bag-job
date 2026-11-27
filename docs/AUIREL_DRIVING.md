# Auirel driving

The burgundy sedan is parked at the curb west of the jewelry-store entrance.
Walk around to the road side, look at the driver's door, and press E. Cool Guy
and the Heist Robber both sit in the sedan and steer. The green sedan is driven
by an office worker who follows a district loop and yields to obstacles in the
lane. The police sedan and SUV can be driven after their crews leave and the
cars stop. Their registrations are AU 901 and AU 902.

| Control | Action |
| --- | --- |
| E | Enter through the driver's door or get out once stopped |
| W / S | Accelerate or brake and reverse |
| A / D | Steer |
| Space | Handbrake |
| C | Cycle chase, driver's-eye, and bonnet cameras |
| Mouse | Look around in chase and driver's-eye views |
| H / L | Horn / headlights |
| Q / R / X | Left indicator / right indicator / hazards |
| F | Open or close the driver's door when stopped |
| P | Cycle the ten paint colors when stopped |

From outside the parked sedan, look at any passenger door and press E to swing
it open or shut. The car holds the brake while any door is open. On exit the
seat session checks the full standing footprint at several points beside
the door, then tries the passenger side if the driver's side is blocked.
The player remains seated if neither side has clear ground. A stopped car
cannot register its own driver's exit as a pedestrian impact.
Use E at an open rear door to stow a worn jewelry bag or take the bag from that
seat. The two seats hold one bag each. Entering the driver's seat with a bag
automatically uses a free spot. Stored bags remain visible, move with the car,
and retain their contents when taken out.

The user-supplied Street Car GLB contains the body, interior, wheels, steering
wheel, lamps, and four door pivots. Its moving parts animate through suspension,
wheel steering, door hinges, and light state at runtime. Each suspension uses
the fitted tire mesh's radius, including the police sedan and SUV. The rig poses both
player avatars and uses the office worker's authored seated pose for traffic.
Engine, ignition, tire, horn, and latch audio were created for the integration
and use the game's SFX volume setting.

The reusable car lives in `scenes/vehicles/street_car.tscn`. Auirel's lane and
paint assignments live in `scenes/levels/auirel_vehicles.tscn`. Set a car's
`registration` to label both plates. The side mirrors move with the front
doors, and both police cruisers have wide rectangular mirror faces. Look to
either side in the driver's-eye view to see the live view of the road behind
the car. The feature is available in the offline district.

Shots shatter the pane they cross and can reach an occupant behind it. Solid
body panels take hits and hide occupants behind them. Heavily damaged cars
emit engine smoke, and a disabled engine stops taking throttle. Pedestrians
and the player take damage from sufficiently fast impacts. They tumble with
bounded physics and can get back up on nearby clear ground if they survive.
Recovery checks the chassis footprint and the space it is moving into.
An NPC killed in a seat ragdolls against the cabin floor and panels.
A frag can wreck a car from inside its cabin or from up to 3 m from an
exposed body panel. Each wreck gets its own fireball and loses its remaining
glass, then stays charred and smoking for the round. NPCs still seated in a
wrecked car die in the blast, including drivers and passengers. Walls shield
nearby cars from the blast. The two police vehicles
approach a report in the same direction, follow at a safe gap, and stop apart
to leave space for their crews to exit.

Run the driving regression with the project Godot binary.

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/auirel_vehicle_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/auirel_vehicle_damage_smoke.gd
```

The driving test covers a full traffic lap, stopping for an obstacle, paint isolation,
door motion and sound resources, both player avatars, camera mounts, and the
drive, brake, reverse, and damage-free exits on clear road and beside a curb.
The damage test covers both bags, civilian and police windshield hits, player
entry into cleared cruisers, the wide mirror faces, tire contact, engine
failure, ground-level recovery from a collision, and live frags inside and
beside cars with civilian and police occupants.
