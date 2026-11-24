# Auirel driving

The burgundy sedan is parked at the curb west of the jewelry-store entrance.
Walk around to the road side, look at the driver's door, and press E. Cool Guy
and the Heist Robber both sit in the sedan and steer. The green sedan is driven
by an office worker who follows a district loop and yields to obstacles in the
lane.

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
it open or shut. The car holds the brake while any door is open. If the
driver's side is blocked on exit, the seat session checks the passenger side.

The user-supplied Street Car GLB contains the body, interior, wheels, steering
wheel, lamps, and four door pivots. Its moving parts animate through suspension,
wheel steering, door hinges, and light state at runtime. The rig poses both
player avatars and uses the office worker's authored seated pose for traffic.
Engine, ignition, tire, horn, and latch audio were created for the integration
and use the game's SFX volume setting.

The reusable car lives in `scenes/vehicles/street_car.tscn`. Auirel's lane and
paint assignments live in `scenes/levels/auirel_vehicles.tscn`. Set a car's
`registration` to label both plates. The side mirrors move with the front
doors. Look to either side in the driver's-eye view to see the live view of
the road behind the car. The feature is available in the offline district.

Run the driving regression with the project Godot binary.

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/auirel_vehicle_smoke.gd
```

The test covers a full traffic lap, stopping for an obstacle, paint isolation,
door motion and sound resources, both player avatars, camera mounts, and the
drive, brake, reverse, and exit sequence.
